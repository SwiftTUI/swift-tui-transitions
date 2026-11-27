import SwiftTUI
@_spi(Testing) import SwiftTUITestSupport
import Testing

@testable import TransitionGallery

@MainActor
@Suite("The transition gallery")
struct GalleryTests {
  private typealias Terminal = RunLoopTestHarness<GalleryScreen>

  private func gallery(
    _ initial: GalleryTransition, size: CellSize = .init(width: 90, height: 38),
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

  /// Whether every cell of `text`, on the first line that contains it, has a background.
  /// The picker draws its selected option that way.
  private func isHighlighted(_ text: String, in terminal: Terminal) throws -> Bool {
    let row = try #require(terminal.lines.firstIndex { $0.contains(text) })
    let line = terminal.lines[row]
    let column = line.distance(
      from: line.startIndex, to: try #require(line.range(of: text)).lowerBound)
    return terminal.frame.cells[row][column..<column + text.count].allSatisfy {
      $0.style?.backgroundColor != nil
    }
  }

  private func press(_ key: KeyPress, _ count: Int, in terminal: Terminal) throws {
    for _ in 0..<count { try terminal.press(key) }
  }

  @Test("One screen lists every transition and names the selected one with its source")
  func layout() throws {
    let terminal = try gallery(.clockWipe)
    defer { terminal.shutdown() }
    for entry in GalleryTransition.allCases {
      #expect(terminal.lines.contains { $0.contains(entry.title) }, "\(entry.title) is listed")
    }
    #expect(terminal.lines.contains { $0.contains("▸ Clock wipe") })
    #expect(terminal.lines.contains { $0.contains("3 of 32") })
    #expect(terminal.lines.contains { $0.contains(GalleryTransition.clockWipe.summary) })
    #expect(terminal.lines.contains { $0.contains(".transition(.clockWipe)") })
    // The controls open on the duration and the curve that the screen was given.
    #expect(terminal.lines.contains { $0.contains("▸ Duration") && $0.contains("1.1 s") })
    let curves = try #require(terminal.lines.first { $0.contains("Curve") })
    for curve in GalleryCurve.allCases {
      #expect(curves.contains(curve.rawValue), "\(curve) is offered")
    }
    #expect(try isHighlighted("linear", in: terminal))
    #expect(try !isHighlighted("easeInOut", in: terminal))
  }

  @Test("The left and right arrows adjust the focused control, and Tab moves to the other")
  func controls() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    try terminal.advance(by: .milliseconds(1100))
    #expect(terminal.lines.contains { $0.contains("▸ Duration") && $0.contains("1.0 s") })

    // The slider moves a tenth of a second at a time and stops at its ends. The arrows no
    // longer browse.
    try press(KeyPress(.arrowRight), 2, in: terminal)
    #expect(terminal.lines.contains { $0.contains("1.2 s") })
    try press(KeyPress(.arrowLeft), 40, in: terminal)
    #expect(terminal.lines.contains { $0.contains("0.2 s") })
    try press(KeyPress(.arrowRight), 40, in: terminal)
    #expect(terminal.lines.contains { $0.contains("3.0 s") })
    #expect(terminal.lines.contains { $0.contains("▸ Wipe") })
    #expect(showsBoard(terminal))

    try terminal.press(KeyPress(.tab))
    #expect(terminal.lines.contains { $0.contains("▸ Curve") })
    #expect(!terminal.lines.contains { $0.contains("▸ Duration") })
    try press(KeyPress(.arrowRight), 3, in: terminal)
    #expect(try isHighlighted("easeInOut", in: terminal))
    #expect(try !isHighlighted("linear", in: terminal))
    #expect(terminal.lines.contains { $0.contains("3.0 s") })
    try press(KeyPress(.arrowRight), 9, in: terminal)
    #expect(try isHighlighted("spring", in: terminal))

    // A click selects a curve, and a click on the track sets the duration.
    try click("easeOut", in: terminal)
    #expect(try isHighlighted("easeOut", in: terminal))
    #expect(try !isHighlighted("spring", in: terminal))
    try click("━", in: terminal)
    #expect(terminal.lines.contains { $0.contains("0.2 s") })

    // Up and down browse, and Space plays, whichever control has the focus.
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    #expect(try isHighlighted("easeOut", in: terminal))
    try terminal.advance(by: .milliseconds(400))
    #expect(showsBoard(terminal))
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(400))
    #expect(!showsBoard(terminal))
  }

  /// The transitions whose rows of the list show, from top to bottom.
  private func listed(in terminal: Terminal) -> [GalleryTransition] {
    terminal.lines.compactMap { line in
      GalleryTransition.allCases.first { entry in
        // A row ends at its name where nothing is drawn to the right of it.
        ["   " + entry.title, " ▸ " + entry.title].contains {
          $0 == line || line.hasPrefix($0 + " ")
        }
      }
    }
  }

  /// The column and the row of the first cell of `text`.
  private func place(of text: String, in terminal: Terminal) throws -> CellPoint {
    let row = try #require(terminal.lines.firstIndex { $0.contains(text) })
    let line = terminal.lines[row]
    return CellPoint(
      x: line.distance(from: line.startIndex, to: try #require(line.range(of: text)).lowerBound),
      y: row)
  }

  @Test(
    "The screen fills the terminal, with the board in the middle of the stage and the controls below",
    arguments: [
      CellSize(width: 80, height: 24), CellSize(width: 100, height: 30),
      CellSize(width: 131, height: 43), CellSize(width: 50, height: 24),
    ])
  func fitsTerminal(_ size: CellSize) throws {
    let terminal = try gallery(.wipe, size: size, duration: .milliseconds(96))
    defer { terminal.shutdown() }
    try terminal.advance(by: .milliseconds(160))
    #expect(terminal.lines.count == size.height)
    // The heading is the first row and the keys are the last one.
    #expect(terminal.lines[0].contains("Transition gallery"))
    #expect(terminal.lines[size.height - 1].contains("q  Quit"))
    #expect(terminal.lines[0].hasSuffix("of 32"))
    #expect(terminal.lines[0].count == size.width - 1)

    // The stage lies between the lines that describe the selection and the controls. It
    // reaches the right edge of the terminal.
    let hasList = size.width >= 64
    let stage = CellRect(
      origin: .init(x: hasList ? 22 : 1, y: 6),
      size: .init(width: size.width - (hasList ? 23 : 2), height: size.height - 11))
    #expect(try place(of: ".transition(.wipe)", in: terminal) == CellPoint(x: stage.origin.x, y: 4))
    #expect(try place(of: "Duration", in: terminal).y == stage.maxY + 1)
    #expect(terminal.lines[stage.maxY + 2].contains("linear"))

    // The board keeps its size, or the width that the stage has for it, and is centered.
    let top = try place(of: "╭", in: terminal)
    let bottom = try place(of: "╯", in: terminal)
    let board = CellSize(width: bottom.x - top.x + 1, height: bottom.y - top.y + 1)
    #expect(board == CellSize(width: min(54, stage.size.width - 8), height: 9))
    #expect(abs((top.x - stage.origin.x) - (stage.maxX - 1 - bottom.x)) <= 1)
    #expect(abs((top.y - stage.origin.y) - (stage.maxY - 1 - bottom.y)) <= 1)
    #expect(!showsNotice(terminal))

    // The list is as tall as the column beside it, and never taller.
    let rows = listed(in: terminal)
    #expect(rows.count == (hasList ? min(32, size.height - 4) : 0))
    if hasList {
      #expect(try place(of: " " + rows[0].title, in: terminal).y == 2)
    }
  }

  @Test("The list scrolls inside its height, follows the selection, and takes the wheel")
  func scrollingList() throws {
    let all = GalleryTransition.allCases
    let terminal = try gallery(
      .blinds, size: .init(width: 80, height: 24), duration: .milliseconds(96))
    defer { terminal.shutdown() }
    #expect(listed(in: terminal) == Array(all[0..<20]))

    // The selection moves down the rows that show before the list scrolls.
    try press(KeyPress(.arrowDown), 19, in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ " + all[19].title) })
    #expect(listed(in: terminal) == Array(all[0..<20]))
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ " + all[20].title) })
    #expect(listed(in: terminal) == Array(all[1..<21]))
    try press(KeyPress(.arrowUp), 3, in: terminal)
    #expect(listed(in: terminal) == Array(all[1..<21]))

    // Past either end the selection wraps round, and the list goes with it.
    try press(KeyPress(.arrowDown), 14, in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    #expect(listed(in: terminal) == Array(all[12..<32]))
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Blinds") })
    #expect(listed(in: terminal) == Array(all[0..<20]))

    // The wheel scrolls the list without changing the selection, even out of view.
    let point = Point(x: 5, y: 10)
    try terminal.send(MouseEvent(kind: .scrolled(deltaX: 0, deltaY: 6), location: point))
    #expect(listed(in: terminal) == Array(all[6..<26]))
    #expect(terminal.lines.contains { $0.contains(".transition(.blinds)") })
    #expect(!terminal.lines.contains { $0.contains("▸ Blinds") })
    try terminal.send(MouseEvent(kind: .scrolled(deltaX: 0, deltaY: 60), location: point))
    #expect(listed(in: terminal) == Array(all[12..<32]))

    // A click selects the row under it, and the arrows still adjust the focused control.
    try click("Wave", in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ Wave") })
    #expect(terminal.lines.contains { $0.contains(".transition(.wave)") })
    #expect(listed(in: terminal) == Array(all[12..<32]))
    #expect(terminal.lines.contains { $0.contains("▸ Duration") && $0.contains("0.1 s") })
    try terminal.press(KeyPress(.arrowRight))
    #expect(terminal.lines.contains { $0.contains("▸ Duration") && $0.contains("0.2 s") })

    // Tab moves between the two controls and never rests on the list.
    for expected in ["▸ Curve", "▸ Duration", "▸ Curve"] {
      try terminal.press(KeyPress(.tab))
      #expect(terminal.lines.contains { $0.contains(expected) })
      #expect(terminal.lines.count { $0.contains("▸ Duration") || $0.contains("▸ Curve") } == 1)
    }
  }

  @Test("The duration on the slider is the length of the next removal and insertion")
  func duration() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    try terminal.advance(by: .milliseconds(1100))
    #expect(terminal.nextWake == nil)

    try press(KeyPress(.arrowRight), 10, in: terminal)
    #expect(terminal.lines.contains { $0.contains("2.0 s") })
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(1500))
    #expect(terminal.nextWake != nil)
    try terminal.advance(by: .milliseconds(700))
    #expect(terminal.nextWake == nil)
    #expect(!showsBoard(terminal))

    try press(KeyPress(.arrowLeft), 18, in: terminal)
    #expect(terminal.lines.contains { $0.contains("0.2 s") })
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(100))
    #expect(terminal.nextWake != nil)
    try terminal.advance(by: .milliseconds(200))
    #expect(terminal.nextWake == nil)
    #expect(showsBoard(terminal))
  }

  @Test("The curve on the picker shapes the next insertion")
  func curve() throws {
    /// The rows of the board that show halfway through an insertion, with the curve that
    /// lies a number of options after the first.
    func rows(after presses: Int) throws -> Int {
      let terminal = try gallery(.wipe, duration: .seconds(1))
      defer { terminal.shutdown() }
      try terminal.advance(by: .milliseconds(1100))
      try terminal.press(KeyPress(.space))
      try terminal.advance(by: .milliseconds(1100))
      #expect(!showsBoard(terminal))
      try terminal.press(KeyPress(.tab))
      try press(KeyPress(.arrowRight), presses, in: terminal)
      try terminal.press(KeyPress(.space))
      try terminal.advance(by: .milliseconds(500))
      return terminal.lines.count { $0.contains("│") || $0.contains("╭") || $0.contains("╰") }
    }
    let linear = try rows(after: 0)
    let easeIn = try rows(after: 1)
    let easeOut = try rows(after: 2)
    #expect(easeIn < linear && linear < easeOut, "\(easeIn), \(linear), \(easeOut)")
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
    #expect(terminal.lines.contains { $0.contains("▸ Checker") })
    #expect(terminal.lines.contains { $0.contains(".transition(.checker)") })
    #expect(!showsBoard(terminal))
    try terminal.advance(by: .milliseconds(1200))
    #expect(showsBoard(terminal))

    try terminal.press(KeyPress(.arrowUp))
    try terminal.press(KeyPress(.arrowUp))
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    #expect(terminal.lines.contains { $0.contains("32 of 32") })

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
    #expect(short.lines.contains { $0.contains("▸ Duration") })
    #expect(short.lines.contains { $0.contains("Tab  Switch") && $0.contains("q  Quit") })
    try short.advance(by: .milliseconds(1200))
    #expect(showsBoard(short))

    let narrow = try gallery(.zipper, size: .init(width: 50, height: 24))
    defer { narrow.shutdown() }
    // The only mark is the one on the focused control.
    #expect(narrow.lines.count { $0.contains("▸") } == 1)
    #expect(narrow.lines.contains { $0.contains("▸ Duration") })
    #expect(narrow.lines.contains { $0.contains("Zipper") })
    #expect(narrow.lines.contains { $0.contains("linear easeIn easeOut easeInOut spring") })
    #expect(narrow.lines.contains { $0.contains("q  Quit") })
    try narrow.advance(by: .milliseconds(1200))
    #expect(showsBoard(narrow))
  }
}
