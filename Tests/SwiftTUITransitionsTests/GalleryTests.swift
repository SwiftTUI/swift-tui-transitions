import SwiftTUI
@_spi(Testing) import SwiftTUITestSupport
import Testing

@testable import TransitionGallery

@MainActor
@Suite("The transition gallery")
struct GalleryTests {
  private typealias Terminal = RunLoopTestHarness<GalleryScreen>

  private func gallery(
    _ initial: GalleryTransition, size: CellSize = .init(width: 90, height: 32),
    duration: Duration = .milliseconds(1050)
  ) throws -> Terminal {
    try RunLoopTestHarness(size: size) { GalleryScreen(initial: initial, duration: duration) }
  }

  private func showsBoard(_ terminal: Terminal) -> Bool {
    terminal.lines.contains { $0.contains("NIGHT SERVICE") }
  }

  private func showsNotice(_ terminal: Terminal) -> Bool {
    terminal.lines.contains { $0.contains("STATION NOTICE") }
  }

  /// Presses and releases the primary button on the first cell of `text`.
  private func click(_ text: String, in terminal: Terminal) throws {
    let row = try #require(terminal.lines.firstIndex { $0.contains(text) })
    let line = terminal.lines[row]
    let column = line.distance(
      from: line.startIndex, to: try #require(line.range(of: text)).lowerBound)
    let point = Point(x: Double(column), y: Double(row))
    try terminal.send(MouseEvent(kind: .down(.primary), location: point))
    try terminal.send(MouseEvent(kind: .up(.primary), location: point))
  }

  @Test("One screen lists every transition and names the selected one with its source")
  func layout() throws {
    let terminal = try gallery(.clockWipe)
    defer { terminal.shutdown() }
    for entry in GalleryTransition.allCases {
      #expect(terminal.lines.contains { $0.contains(entry.title) }, "\(entry.title) is listed")
    }
    #expect(terminal.lines.contains { $0.contains("▸ Clock wipe") })
    #expect(terminal.lines.contains { $0.contains("3 of 27") })
    #expect(terminal.lines.contains { $0.contains(GalleryTransition.clockWipe.summary) })
    #expect(terminal.lines.contains { $0.contains(".transition(.clockWipe)") })
  }

  @Test(
    "Each transition inserts the board in front of the notice, and Space removes and inserts it",
    arguments: GalleryTransition.allCases)
  func space(_ entry: GalleryTransition) throws {
    // A short animation keeps the number of rendered frames small.
    let terminal = try gallery(entry, duration: .milliseconds(96))
    defer { terminal.shutdown() }
    #expect(!showsBoard(terminal) || terminal.nextWake != nil)
    try terminal.advance(by: .milliseconds(160))
    #expect(showsBoard(terminal))
    #expect(!showsNotice(terminal))
    #expect(terminal.lines.contains { $0.contains("Space or click  Remove") })
    #expect(terminal.nextWake == nil)
    let settled = terminal.frame.cells

    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(160))
    #expect(!showsBoard(terminal))
    #expect(showsNotice(terminal))
    #expect(terminal.lines.contains { $0.contains("Space or click  Insert") })
    #expect(terminal.nextWake == nil)

    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(48))
    #expect(terminal.frame.cells != settled)
    try terminal.advance(by: .milliseconds(112))
    #expect(terminal.frame.cells == settled)
    #expect(terminal.nextWake == nil)
  }

  @Test("A click on the stage removes the board and a second click inserts it")
  func click() throws {
    let terminal = try gallery(.wipe)
    defer { terminal.shutdown() }
    try terminal.advance(by: .milliseconds(1200))
    #expect(showsBoard(terminal))
    try click("NIGHT SERVICE", in: terminal)
    try terminal.advance(by: .milliseconds(1200))
    #expect(!showsBoard(terminal))
    try click("STATION NOTICE", in: terminal)
    try terminal.advance(by: .milliseconds(1200))
    #expect(showsBoard(terminal))
  }

  @Test("The arrow keys and a click on a name select a transition and play its insertion")
  func browse() throws {
    let terminal = try gallery(.blinds)
    defer { terminal.shutdown() }
    try terminal.advance(by: .milliseconds(1200))
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Checker checker") })
    #expect(terminal.lines.contains { $0.contains(".transition(.checker)") })
    #expect(!showsBoard(terminal))
    try terminal.advance(by: .milliseconds(1200))
    #expect(showsBoard(terminal))

    try terminal.press(KeyPress(.arrowUp))
    try terminal.press(KeyPress(.arrowUp))
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    #expect(terminal.lines.contains { $0.contains("27 of 27") })

    try click("Marquee trace", in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ Marquee trace") })
    // The outline is drawn before the board fades in.
    try terminal.advance(by: .milliseconds(264))
    #expect(terminal.lines.contains { $0.contains("╶") })
    #expect(!showsBoard(terminal))
    try terminal.advance(by: .seconds(1))
    #expect(showsBoard(terminal))
  }

  @Test("A short terminal scrolls the list to the selection and a narrow one leaves it out")
  func smallTerminals() throws {
    let short = try gallery(.zipper, size: .init(width: 80, height: 24))
    defer { short.shutdown() }
    #expect(short.lines.contains { $0.contains("▸ Zipper") })
    #expect(!short.lines.contains { $0.contains("Blinds") })
    try short.advance(by: .milliseconds(1200))
    #expect(showsBoard(short))

    let narrow = try gallery(.zipper, size: .init(width: 50, height: 24))
    defer { narrow.shutdown() }
    #expect(!narrow.lines.contains { $0.contains("▸") })
    #expect(narrow.lines.contains { $0.contains("Zipper") })
    try narrow.advance(by: .milliseconds(1200))
    #expect(showsBoard(narrow))
  }
}
