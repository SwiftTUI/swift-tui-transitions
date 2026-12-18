import SwiftTUIRuntime
import SwiftTUITransitions
import Testing

private enum Sample: CaseIterable {
  case crtPower, clockWipe, pagePeel, zipper, checker, serpentineWipe, inkSpill, marqueeTrace,
    paperFeed, cornerDock, genie, suck

  @MainActor var transition: AnyTransition {
    switch self {
    case .crtPower: AnyTransition(.crtPower)
    case .clockWipe: AnyTransition(.clockWipe)
    case .pagePeel: AnyTransition(.pagePeel)
    case .zipper: AnyTransition(.zipper)
    case .checker: AnyTransition(.checker)
    case .serpentineWipe: AnyTransition(.serpentineWipe)
    case .inkSpill: AnyTransition(.inkSpill)
    case .marqueeTrace: AnyTransition(.marqueeTrace)
    case .paperFeed: AnyTransition(.paperFeed)
    case .cornerDock: AnyTransition(.cornerDock)
    case .genie: AnyTransition(.genie)
    case .suck: AnyTransition(.suck)
    }
  }
}

private struct TestPanel: View {
  static let width = 30, height = 8

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<Self.height, id: \.self) { row in
        Text("[" + String(repeating: String(UnicodeScalar(65 + row)!), count: Self.width - 2) + "]")
          .foregroundStyle(row.isMultiple(of: 2) ? Color.green : Color.yellow)
      }
    }
  }
}

private struct Host: View {
  let shown: Bool
  let transition: AnyTransition

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Header")
      if shown { TestPanel().transition(transition) }
    }
    .frame(width: TestPanel.width + 2, height: TestPanel.height + 2, alignment: .topLeading)
  }
}

@MainActor
private final class Stage {
  let renderer = DefaultRenderer()
  let start = MonotonicInstant(offset: .seconds(10))
  let transition: AnyTransition

  init(_ transition: AnyTransition) {
    self.transition = transition.animation(.linear(duration: .milliseconds(800)))
  }

  func render(_ shown: Bool, _ ms: Int) -> RenderResult {
    renderer.render(
      Host(shown: shown, transition: transition),
      context: ResolveContext(identity: Identity(components: ["test"])),
      proposal: ProposedSize(width: TestPanel.width + 2, height: TestPanel.height + 2),
      frameInstant: start.advanced(by: .milliseconds(ms)))
  }

  func draw(_ shown: Bool, _ ms: Int) -> [[Character]] {
    let frame = render(shown, ms)
    #expect(frame.diagnostics.runtime.issues.isEmpty)
    let lines = frame.rasterSurface.cells.map { $0.map(\.character) }
    #expect(String(lines[0]).hasPrefix("Header"))
    #expect(lines.last!.allSatisfy { $0 == " " })
    #expect(lines.dropFirst().allSatisfy { $0.suffix(2).allSatisfy { $0 == " " } })
    return lines.dropFirst().prefix(TestPanel.height).map { Array($0.prefix(TestPanel.width)) }
  }

  func insertion(at ms: Int) -> [[Character]] {
    _ = draw(false, -40)
    _ = draw(true, 0)
    return draw(true, ms)
  }
}

@Suite("Shape and motion transitions applied to a conditional panel")
@MainActor
struct ShapeTransitionTests {
  @Test("Insertion and removal retrace the same frames", arguments: Sample.allCases)
  fileprivate func roundTrip(_ sample: Sample) {
    let stage = Stage(sample.transition)
    let empty = stage.draw(false, -40)
    #expect(stage.draw(true, 0) == empty)
    let quarter = stage.draw(true, 200)
    let half = stage.draw(true, 400)
    let whole = stage.draw(true, 900)
    let plain = Stage(.identity)
    #expect(whole == plain.insertion(at: 900))
    // At rest, the original glyphs, attributes, and independently colored rows survive.
    #expect(
      stage.render(true, 950).rasterSurface.cells == plain.render(true, 950).rasterSurface.cells)
    #expect(quarter != empty)
    #expect(quarter != half)
    #expect(half != whole)
    #expect(stage.draw(false, 1200) == whole)
    #expect(stage.draw(false, 1600) == half)
    #expect(stage.draw(false, 1800) == quarter)
    #expect(stage.draw(false, 2000) == empty)
  }

  @Test("The scanline, clock hand, fold and marquee start at different edges")
  func leadingEdges() {
    let scan = Stage(AnyTransition(.crtPower)).insertion(at: 160)
    let litRows = scan.filter { $0.contains { $0 != " " } }
    #expect(litRows.count == 1)
    #expect(litRows.first?[15] != " ")
    #expect(litRows.first?[0] == " ")

    let clock = Stage(AnyTransition(.clockWipe)).insertion(at: 200)
    #expect(clock[0][28] == "A")
    #expect(clock[0][1] == " ")
    #expect(clock[6][28] == " ")

    let page = Stage(AnyTransition(.pagePeel)).insertion(at: 200)
    #expect(page[0][29] == "]")
    #expect(page[0][1] == " ")
    #expect(page[7][28] == " ")
    #expect(page.joined().contains { !" ABCDEFGH[]".contains($0) })

    let marquee = Stage(AnyTransition(.marqueeTrace)).insertion(at: 200)
    #expect(marquee.first!.contains { $0 != " " })
    #expect(marquee[4][15] == " ")
  }

  @Test("The zipper opens bottom first, tiles checker in two sets and bands alternate")
  func maskedRegions() {
    let zipper = Stage(AnyTransition(.zipper)).insertion(at: 240)
    #expect(zipper[7][15] == "H")
    #expect(zipper[0][15] == " ")
    #expect(zipper[7][28] == " ")

    let checker = Stage(AnyTransition(.checker)).insertion(at: 200)
    #expect(checker[1][3] == "B")
    #expect(checker[1][9] == " ")
    #expect(checker[1][15] == "B")

    let bands = Stage(AnyTransition(.serpentineWipe)).insertion(at: 300)
    #expect(bands[0][1] == "A")
    #expect(bands[2][28] == "C")
    #expect(bands[2][1] == " ")
    #expect(bands[7][28] == " ")
  }

  @Test("The ink contour is stable for one seed and changes for another")
  func seeds() {
    func ink(_ seed: UInt32) -> [[Character]] {
      Stage(AnyTransition(.inkSpill(seed: seed))).insertion(at: 320)
    }
    let first = ink(7)
    #expect(first == ink(7))
    #expect(first != ink(8))
    #expect(first[4][15] == "E")
    #expect(first[0][0] == " ")
  }

  @Test("Paper feed holds between advances and corner dock overshoots on one axis")
  func travel() {
    let stage = Stage(AnyTransition(.paperFeed))
    let pause = stage.insertion(at: 140)
    #expect(stage.draw(true, 190) == pause)
    #expect(pause[6][1] == "A")
    #expect(stage.draw(true, 310) != pause)

    let dock = Stage(AnyTransition(.cornerDock)).insertion(at: 600)
    #expect(dock[0][0] == "A")
    #expect(dock[0][28] == "]")
    #expect(dock[0][29] == " ")
  }
}
