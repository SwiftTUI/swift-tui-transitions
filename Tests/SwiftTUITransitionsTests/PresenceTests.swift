import SwiftTUIRuntime
@_spi(Testing) import SwiftTUITestSupport
import Testing

@testable import SwiftTUITransitions

private let destination = "https://example.org/board"
private let gold = Color(hexRGB: 0xffcc80)
private let blue = Color(hexRGB: 0x21456e)

@MainActor
private final class BoardLog {
  var appearances = 0
  var removals = 0
  var taps = 0
}

/// A board of live controls over rows of lower paint. The "t" key inserts and removes it.
private struct ToggledBoard: View {
  @State private var presented = false
  let log: BoardLog
  let reduceMotion: Bool
  let transition: AnyTransition

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Toggle").focusable().onKeyPress(.character("t")) { _ in toggle() }
      ZStack(alignment: .topLeading) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<5, id: \.self) { _ in Text(String(repeating: "#", count: 24)) }
        }
        if presented {
          VStack(alignment: .leading, spacing: 0) {
            Button("Board") { log.taps += 1 }
              .onKeyPress(.character("t")) { _ in toggle() }
            HStack(spacing: 0) {
              Link(Text("Route界").bold().underline(), destination: LinkDestination(destination))
              Text(" ").background(blue)
              Text("列").italic().foregroundStyle(gold)
            }
          }
          .padding(.horizontal, 1)
          .border(style: .rounded, placement: .outset)
          .overlay(alignment: .topLeading) { Text(" ROUTE ").offset(x: 2) }
          .onAppear { log.appearances += 1 }
          .onDisappear { log.removals += 1 }
          .transition(transition)
        }
      }
    }
    .frame(width: 26, height: 8, alignment: .topLeading)
    .environment(\.accessibilityPreferences.reduceMotion, reduceMotion)
  }

  private func toggle() -> KeyPressResult {
    withAnimation(.linear(duration: .milliseconds(800))) { presented.toggle() }
    return .handled
  }
}

/// The transitions that rewrite cells, which must keep spans, decorations and links intact.
private enum CellTransition: CaseIterable {
  case scramble, dissolve, coalesce, crossfade, shade

  @MainActor var transition: AnyTransition {
    switch self {
    case .scramble: AnyTransition(.scramble(seed: 7))
    case .dissolve: AnyTransition(.dissolve(seed: 7))
    case .coalesce: AnyTransition(.coalesce(seed: 7, paper: blue))
    case .crossfade: AnyTransition(.crossfade)
    case .shade: AnyTransition(.shade(seed: 7))
    }
  }
}

@MainActor
@Suite("Transitions on mounted controls")
struct PresenceTests {
  @Test(
    "An interrupted insertion keeps one live control and a removal retires its hyperlink",
    arguments: CellTransition.allCases)
  fileprivate func interruptedControl(_ sample: CellTransition) throws {
    let log = BoardLog()
    let terminal = try RunLoopTestHarness(size: .init(width: 26, height: 8)) {
      ToggledBoard(log: log, reduceMotion: false, transition: sample.transition)
    }
    defer { terminal.shutdown() }
    let lower = terminal.frame.cells
    try terminal.press(KeyPress(.character("t")))
    try terminal.advance(by: .milliseconds(260))
    let middle = terminal.frame.cells
    #expect(log.appearances == 1)
    #expect(middle != lower)

    // A wide glyph that is drawn keeps its tail, and both columns carry the same link.
    for row in middle {
      for (x, cell) in row.enumerated() where cell.spanWidth == 2 {
        #expect(row[x + 1].continuationLeadX == x)
        #expect(row[x + 1].hyperlink == cell.hyperlink)
      }
    }
    let linked = middle.joined().filter { $0.hyperlink == destination }
    switch sample {
    case .scramble:
      // Every linked cell is present. The single-column letters show other glyphs.
      #expect(linked.count == 7)
      #expect(String(linked.map(\.character)) != "Route界 ")
      #expect(linked.allSatisfy { $0.style?.underlineStyle != nil })
      #expect(linked.contains { $0.character == "界" && $0.spanWidth == 2 })
    case .dissolve:
      #expect(!linked.isEmpty && linked.count < 7)
    case .coalesce:
      #expect(linked.count == 7)
      #expect(linked.contains { $0.character == " " && $0.style?.backgroundColor == blue })
      #expect(linked.allSatisfy { $0.style?.underlineStyle != nil })
    case .crossfade, .shade:
      break
    }

    // The control is mounted from the first frame of the insertion.
    try terminal.press(KeyPress(.tab))
    try terminal.press(KeyPress(.return))
    #expect(log.taps == 1)

    // A removal ends the life of the view at once and retraces to the lower paint.
    try terminal.press(KeyPress(.character("t")))
    try terminal.advance(by: .milliseconds(64))
    #expect(log.removals == 1)
    #expect(terminal.frame.cells.joined().allSatisfy { $0.hyperlink == nil })
    try terminal.press(KeyPress(.return))
    #expect(log.taps == 1)
    try terminal.advance(by: .seconds(1))
    #expect(terminal.frame.cells == lower)
    #expect(terminal.nextWake == nil)
    #expect(log.appearances == 1)
  }

  @Test(
    "Reduced motion mounts the complete board at once and leaves no animation deadline",
    arguments: CellTransition.allCases)
  fileprivate func reducedMotion(_ sample: CellTransition) throws {
    let log = BoardLog()
    let terminal = try RunLoopTestHarness(size: .init(width: 26, height: 8)) {
      ToggledBoard(log: log, reduceMotion: true, transition: sample.transition)
    }
    defer { terminal.shutdown() }
    try terminal.press(KeyPress(.character("t")))
    #expect(terminal.nextWake == nil)
    #expect(terminal.lines.contains { $0.contains(" ROUTE ") })
    let cells = terminal.frame.cells.joined()
    #expect(
      cells.contains { $0.character == "界" && $0.spanWidth == 2 && $0.hyperlink == destination })
    #expect(
      cells.contains { $0.character == "列" && $0.style?.emphasis.contains(.italic) == true })
    #expect(cells.contains { $0.character == " " && $0.style?.backgroundColor == blue })
    let count = terminal.frameCount
    try terminal.advance(by: .seconds(1))
    #expect(terminal.frameCount == count)
  }

  @Test("Crossfade shows the lower character first and takes the link with the new one")
  func crossfadeOrder() throws {
    struct Subject: View {
      @State private var showing = false

      var body: some View {
        VStack(alignment: .leading, spacing: 0) {
          Text("Toggle").focusable().onKeyPress(.character("t")) { _ in
            withAnimation(.linear(duration: .milliseconds(800))) { showing.toggle() }
            return .handled
          }
          ZStack(alignment: .topLeading) {
            Text("aaa").foregroundStyle(Color.green).background(Color.blue)
            if showing {
              Link("BBB", destination: LinkDestination(destination))
                .foregroundStyle(Color.yellow).background(Color.red)
                .transition(.crossfade)
            }
          }
        }
        .frame(width: 8, height: 2, alignment: .topLeading)
      }
    }
    let terminal = try RunLoopTestHarness(size: .init(width: 8, height: 2)) { Subject() }
    defer { terminal.shutdown() }
    let initial = terminal.frame.cells
    try terminal.press(KeyPress(.character("t")))
    try terminal.advance(by: .milliseconds(200))
    #expect(terminal.frame.cells[1][0].character == "a")
    #expect(terminal.frame.cells[1][0].hyperlink == nil)
    #expect(terminal.frame.cells[1][0].style != initial[1][0].style)
    try terminal.advance(by: .milliseconds(400))
    #expect(terminal.frame.cells[1][0].character == "B")
    #expect(terminal.frame.cells[1][0].hyperlink == destination)
    try terminal.press(KeyPress(.character("t")))
    try terminal.advance(by: .milliseconds(60))
    #expect(terminal.frame.cells.joined().allSatisfy { $0.hyperlink == nil })
    try terminal.advance(by: .seconds(1))
    #expect(terminal.frame.cells == initial)
    #expect(terminal.nextWake == nil)
  }

  @Test("A blank wide link becomes two linked spaces while a neighboring hole shows the lower row")
  func coalesceWideGlyph() {
    let sample = ZStack(alignment: .topLeading) {
      Text("####")
      HStack(spacing: 0) {
        Text("A")
        Spacer(minLength: 0).frame(width: 1, height: 1)
        Link(Text("界").italic().underline(), destination: LinkDestination(destination))
      }
      .modifier(CoalesceFrame(seed: 7, paper: blue, blankFraction: 1))
    }
    let frame = DefaultRenderer().render(sample, proposal: .init(width: 4, height: 1))
    let row = frame.rasterSurface.cells[0]
    #expect(String(row.map(\.character)) == " #  ")
    #expect(row[0].style?.backgroundColor == blue)
    for cell in row[2...3] {
      #expect(cell.spanWidth == 1 && cell.continuationLeadX == nil)
      #expect(cell.hyperlink == destination && cell.style?.backgroundColor == blue)
      #expect(cell.style?.emphasis.contains(.italic) == true && cell.style?.underlineStyle != nil)
    }
  }

  @Test("Explode assembles the text, scatters it on removal, and releases its drawing")
  func explode() throws {
    struct Subject: View {
      @State private var shown = false

      var body: some View {
        VStack(alignment: .leading, spacing: 0) {
          Text("Toggle").focusable().onKeyPress(.space) { _ in
            withAnimation(.linear(duration: .milliseconds(800))) { shown.toggle() }
            return .handled
          }
          if shown { Text("DEPARTURES").transition(.explode(force: 4, seed: 7)) }
        }
        .frame(width: 20, height: 6, alignment: .topLeading)
      }
    }
    let stage = try RunLoopTestHarness(size: .init(width: 20, height: 6)) { Subject() }
    defer { stage.shutdown() }
    let initial = stage.frame.cells
    try stage.press(KeyPress(.space))
    try stage.advance(by: .seconds(1))
    #expect(stage.lines.contains { $0.contains("DEPARTURES") })
    let settled = stage.lines
    try stage.press(KeyPress(.space))
    try stage.advance(by: .milliseconds(260))
    #expect(stage.frame.cells != initial)
    #expect(!stage.lines.contains { $0.contains("DEPARTURES") })
    // Fragments are drawn outside the row of the text, beyond its frame.
    #expect(stage.lines.indices.contains { $0 != 1 && stage.lines[$0] != settled[$0] })
    try stage.advance(by: .seconds(1))
    #expect(stage.frame.cells == initial)
    #expect(stage.nextWake == nil)
  }
}

// MARK: - Unfold inside a scroll view

private struct UnfoldBoard: View {
  let changed: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("first row")
      HStack(spacing: 0) {
        Text("AB")
        Text("界").foregroundStyle(Color.yellow).italic()
        Text(changed ? "Z" : "Q").foregroundStyle(Color.green).underline()
        Text("mark")
      }
      Text("last row")
    }
    .frame(width: 12, height: 5, alignment: .center)
    .border(style: .rounded)
    .overlay(alignment: .topLeading) {
      Text("Rail").bold().foregroundStyle(Color.cyan).offset(x: 1, y: 0)
    }
  }
}

@MainActor private final class UnfoldInputs {
  var changed = false
  var offset = ScrollCellOffset.zero
}

extension PresenceTests {
  @Test("Unfold carries the titled border rows inside a moving horizontal scroll clip")
  func unfoldInScrollView() throws {
    let model = UnfoldInputs()
    let harness = try RunLoopTestHarness(size: .init(width: 8, height: 5)) {
      ScrollView(.horizontal, position: Binding(get: { model.offset }, set: { model.offset = $0 }))
      {
        UnfoldBoard(changed: model.changed).modifier(UnfoldFrame(progress: 0.5))
      }
      .scrollIndicators(.hidden)
    }
    defer { harness.shutdown() }

    // Render the unmodified board independently. At half progress its first and last rows
    // occupy rows 1 and 3, and its middle row stays on row 2.
    func check() throws -> Int {
      let full = try RunLoopTestHarness(size: .init(width: 12, height: 5)) {
        UnfoldBoard(changed: model.changed)
      }
      defer { full.shutdown() }
      let source = full.frame.cells
      let lead = try #require(source[2].firstIndex { $0.character == "界" && $0.spanWidth == 2 })
      #expect(String(source[0].map(\.character)).contains("Rail"))
      #expect(
        source[2].contains {
          $0.character == (model.changed ? "Z" : "Q") && $0.style?.underlineStyle != nil
        })
      let blank = RasterCell(character: " ")
      var expected = Array(repeating: Array(repeating: blank, count: 8), count: 5)
      let left = model.offset.x
      for (y, row) in [(1, 0), (2, 2), (3, 4)] {
        for x in 0..<8 {
          var cell = source[row][left + x]
          if let owner = cell.continuationLeadX {
            guard owner >= left else { continue }
            cell.continuationLeadX = owner - left
          } else if x + cell.spanWidth > 8 {
            continue
          }
          expected[y][x] = cell
        }
      }
      #expect(harness.frame.cells == expected)
      return lead
    }
    let lead = try check()
    model.changed = true
    try harness.render()
    _ = try check()
    // Start the viewport on the continuation of the wide glyph, then scroll back.
    model.offset = .init(x: lead + 1, y: 0)
    try harness.render()
    _ = try check()
    model.offset = .init(x: 0, y: 0)
    try harness.render()
    _ = try check()
  }
}
