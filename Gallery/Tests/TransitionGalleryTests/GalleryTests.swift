import SwiftTUI
@_spi(Testing) import SwiftTUITestSupport
import Testing

@testable import TransitionGallery

/// A scene that still had a frame armed when a test stopped stepping it.
private struct SceneDidNotSettle: Error {}

// These tests don't wait for lengths of time. The harness has a virtual clock, and a test
// steps the scene from one armed frame to the next until the scene comes to rest. `settle`
// bounds that loop, so a scene that never rests fails its test and doesn't hold the run.
// `advance(by:)` is used only to look at one instant in the middle of a transition.
@MainActor
@Suite("The transition gallery")
struct GalleryTests {
  private typealias Terminal = RunLoopTestHarness<GalleryScreen>

  /// The most frames that a test steps before it gives up on a scene. The longest sequence
  /// here, a removal and an insertion of three seconds each, takes a few hundred.
  private static let frameLimit = 2000

  /// A gallery with the default duration of the screen, or with a given one.
  private func gallery(
    _ initial: GalleryTransition, size: CellSize = .init(width: 90, height: 38),
    duration: Duration? = nil
  ) throws -> Terminal {
    let screen =
      duration.map { GalleryScreen(initial: initial, duration: $0) }
      ?? GalleryScreen(initial: initial)
    return try RunLoopTestHarness(size: size) { screen }
  }

  // MARK: Stepping

  /// Renders the frames that the scene has armed, one at a time, until it comes to rest.
  /// Returns the time that this took on the virtual clock.
  ///
  /// `frame` runs after each frame is rendered. It returns `true` to stop there, before the
  /// scene has come to rest.
  @discardableResult
  private func settle(_ terminal: Terminal, frame: () -> Bool = { false }) throws -> Duration {
    let start = terminal.now
    for _ in 0..<Self.frameLimit {
      if try !terminal.advanceToNextWake() || frame() { return start.duration(to: terminal.now) }
    }
    Issue.record("The scene has not come to rest after \(Self.frameLimit) frames")
    throw SceneDidNotSettle()
  }

  /// Steps the scene until a condition holds. The condition must come to hold before the
  /// scene comes to rest.
  private func step(_ terminal: Terminal, until isDone: () -> Bool) throws {
    try settle(terminal, frame: isDone)
    #expect(isDone(), "The scene came to rest before the condition held")
  }

  // MARK: Reading the screen

  private func showsBoard(_ terminal: Terminal) -> Bool {
    terminal.lines.contains { $0.contains("NIGHT SERVICE") }
  }

  private func showsNotice(_ terminal: Terminal) -> Bool {
    terminal.lines.contains { $0.contains("STATION NOTICE") }
  }

  /// The number of rows of the board that show.
  private func boardRows(in terminal: Terminal) -> Int {
    terminal.lines.count { $0.contains("│") || $0.contains("╭") || $0.contains("╰") }
  }

  /// The entry that the lines above the stage describe, by the name in its source line, and
  /// the brightness of the ink of that line. `nil` when the lines don't show.
  private func described(in terminal: Terminal) -> (entry: String, ink: Double)? {
    let marker = ".transition(."
    guard let row = terminal.lines.firstIndex(where: { $0.contains(marker) }),
      let range = terminal.lines[row].range(of: marker)
    else { return nil }
    let line = terminal.lines[row]
    let column = line.distance(from: line.startIndex, to: range.lowerBound)
    let color = terminal.frame.cells[row][column].style?.foregroundColor
    return (
      String(line[range.upperBound...].prefix { $0 != ")" }),
      color.map { $0.red + $0.green + $0.blue } ?? 0
    )
  }

  /// The column and the row of the first cell of `text`.
  private func place(of text: String, in terminal: Terminal) throws -> CellPoint {
    let row = try #require(terminal.lines.firstIndex { $0.contains(text) })
    let line = terminal.lines[row]
    return CellPoint(
      x: line.distance(from: line.startIndex, to: try #require(line.range(of: text)).lowerBound),
      y: row)
  }

  /// Whether every cell of `text`, on the first line that contains it, has a background.
  /// The picker draws its selected option that way.
  private func isHighlighted(_ text: String, in terminal: Terminal) throws -> Bool {
    let place = try place(of: text, in: terminal)
    return terminal.frame.cells[place.y][place.x..<place.x + text.count].allSatisfy {
      $0.style?.backgroundColor != nil
    }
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

  // MARK: Input

  /// Presses and releases the primary button on the first cell of `text`.
  private func click(_ text: String, in terminal: Terminal) throws {
    let place = try place(of: text, in: terminal)
    let point = Point(x: Double(place.x), y: Double(place.y))
    try terminal.send(MouseEvent(kind: .down(.primary), location: point))
    try terminal.send(MouseEvent(kind: .up(.primary), location: point))
  }

  private func press(_ key: KeyPress, _ count: Int, in terminal: Terminal) throws {
    for _ in 0..<count { try terminal.press(key) }
  }

  // MARK: Layout

  @Test("One screen lists every transition and names the selected one with its source")
  func layout() throws {
    let terminal = try gallery(.clockWipe)
    defer { terminal.shutdown() }
    // The first insertion takes the default half second.
    let insertion = try settle(terminal)
    #expect(insertion >= .milliseconds(500) && insertion < .milliseconds(700))
    for entry in GalleryTransition.allCases {
      #expect(terminal.lines.contains { $0.contains(entry.title) }, "\(entry.title) is listed")
    }
    #expect(terminal.lines.contains { $0.contains("▸ Clock wipe") })
    #expect(terminal.lines.contains { $0.contains("3 of 32") })
    #expect(terminal.lines.contains { $0.contains(GalleryTransition.clockWipe.summary) })
    #expect(terminal.lines.contains { $0.contains(".transition(.clockWipe)") })
    // The controls open on the duration and the curve that the screen has at first.
    #expect(terminal.lines.contains { $0.contains("▸ Duration") && $0.contains("0.5 s") })
    let curves = try #require(terminal.lines.first { $0.contains("Curve") })
    for curve in GalleryCurve.allCases {
      #expect(curves.contains(curve.rawValue), "\(curve) is offered")
    }
    #expect(try isHighlighted("linear", in: terminal))
    #expect(try !isHighlighted("easeInOut", in: terminal))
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
    try settle(terminal)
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

  @Test("A short terminal scrolls the list to the selection and a narrow one leaves it out")
  func smallTerminals() throws {
    let short = try gallery(.zipper, size: .init(width: 80, height: 24))
    defer { short.shutdown() }
    #expect(short.lines.contains { $0.contains("▸ Zipper") })
    #expect(!short.lines.contains { $0.contains("Blinds") })
    #expect(short.lines.contains { $0.contains("▸ Duration") })
    #expect(short.lines.contains { $0.contains("Tab  Switch") && $0.contains("q  Quit") })
    try settle(short)
    #expect(showsBoard(short))

    let narrow = try gallery(.zipper, size: .init(width: 50, height: 24))
    defer { narrow.shutdown() }
    // The only mark is the one on the focused control.
    #expect(narrow.lines.count { $0.contains("▸") } == 1)
    #expect(narrow.lines.contains { $0.contains("▸ Duration") })
    #expect(narrow.lines.contains { $0.contains("linear easeIn easeOut easeInOut spring") })
    #expect(narrow.lines.contains { $0.contains("q  Quit") })
    try settle(narrow)
    #expect(narrow.lines.contains { $0.contains("Zipper") })
    #expect(showsBoard(narrow))
  }

  // MARK: The list

  @Test("The list scrolls inside its height, follows the selection, and takes the wheel")
  func scrollingList() throws {
    let all = GalleryTransition.allCases
    let terminal = try gallery(
      .blinds, size: .init(width: 80, height: 24), duration: .milliseconds(96))
    defer { terminal.shutdown() }
    try settle(terminal)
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
    try settle(terminal)

    // The wheel scrolls the list without changing the selection, even out of view.
    let point = Point(x: 5, y: 10)
    try terminal.send(MouseEvent(kind: .scrolled(deltaX: 0, deltaY: 6), location: point))
    #expect(listed(in: terminal) == Array(all[6..<26]))
    #expect(described(in: terminal)?.entry == "blinds")
    #expect(!terminal.lines.contains { $0.contains("▸ Blinds") })
    try terminal.send(MouseEvent(kind: .scrolled(deltaX: 0, deltaY: 60), location: point))
    #expect(listed(in: terminal) == Array(all[12..<32]))

    // A click selects the row under it, and the arrows still adjust the focused control.
    try click("Wave", in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ Wave") })
    #expect(listed(in: terminal) == Array(all[12..<32]))
    try settle(terminal)
    #expect(described(in: terminal)?.entry == "wave")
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

  // MARK: The controls

  @Test("The left and right arrows adjust the focused control, and Tab moves to the other")
  func controls() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    try settle(terminal)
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
    try settle(terminal)
    #expect(described(in: terminal)?.entry == "zipper")
    #expect(showsBoard(terminal))
    try terminal.press(KeyPress(.space))
    try settle(terminal)
    #expect(!showsBoard(terminal))
  }

  @Test("The duration on the slider is the length of the next removal and insertion")
  func duration() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    let first = try settle(terminal)
    #expect(first >= .seconds(1) && first < .milliseconds(1200))
    #expect(terminal.nextWake == nil)

    try press(KeyPress(.arrowRight), 10, in: terminal)
    #expect(terminal.lines.contains { $0.contains("2.0 s") })
    try terminal.press(KeyPress(.space))
    let removal = try settle(terminal)
    #expect(removal >= .seconds(2) && removal < .milliseconds(2200))
    #expect(!showsBoard(terminal))

    try press(KeyPress(.arrowLeft), 18, in: terminal)
    #expect(terminal.lines.contains { $0.contains("0.2 s") })
    try terminal.press(KeyPress(.space))
    let insertion = try settle(terminal)
    #expect(insertion >= .milliseconds(200) && insertion < .milliseconds(400))
    #expect(showsBoard(terminal))
  }

  @Test("The curve on the picker shapes the next insertion")
  func curve() throws {
    /// The rows of the board that show halfway through an insertion, with the curve that
    /// lies a number of options after the first.
    func rows(after presses: Int) throws -> Int {
      let terminal = try gallery(.wipe, duration: .seconds(1))
      defer { terminal.shutdown() }
      try settle(terminal)
      try terminal.press(KeyPress(.space))
      try settle(terminal)
      #expect(!showsBoard(terminal))
      try terminal.press(KeyPress(.tab))
      try press(KeyPress(.arrowRight), presses, in: terminal)
      try terminal.press(KeyPress(.space))
      // Look at the instant in the middle of the insertion.
      try terminal.advance(by: .milliseconds(500))
      return boardRows(in: terminal)
    }
    let linear = try rows(after: 0)
    let easeIn = try rows(after: 1)
    let easeOut = try rows(after: 2)
    #expect(easeIn < linear && linear < easeOut, "\(easeIn), \(linear), \(easeOut)")
  }

  // MARK: Playing

  @Test(
    "Each transition inserts the board in front of the notice, and Space removes and inserts it",
    arguments: GalleryTransition.allCases)
  func space(_ entry: GalleryTransition) throws {
    // A short animation keeps the number of rendered frames small.
    let terminal = try gallery(entry, duration: .milliseconds(96))
    defer { terminal.shutdown() }
    #expect(!showsBoard(terminal) || terminal.nextWake != nil)
    try settle(terminal)
    #expect(showsBoard(terminal))
    #expect(!showsNotice(terminal))
    #expect(terminal.lines.contains { $0.contains("Space or click  Remove") })
    let settled = terminal.frame.cells

    try terminal.press(KeyPress(.space))
    try settle(terminal)
    #expect(!showsBoard(terminal))
    #expect(showsNotice(terminal))
    #expect(terminal.lines.contains { $0.contains("Space or click  Insert") })
    // The lines that describe the entry stay while its board is away.
    #expect(described(in: terminal)?.entry == "\(entry)")

    try terminal.press(KeyPress(.space))
    // Look at the instant in the middle of the insertion.
    try terminal.advance(by: .milliseconds(48))
    #expect(terminal.frame.cells != settled)
    try settle(terminal)
    #expect(terminal.frame.cells == settled)
  }

  @Test("A click on the stage removes the board and a second click inserts it")
  func click() throws {
    let terminal = try gallery(.wipe)
    defer { terminal.shutdown() }
    try settle(terminal)
    #expect(showsBoard(terminal))
    try click("NIGHT SERVICE", in: terminal)
    try settle(terminal)
    #expect(!showsBoard(terminal))
    try click("STATION NOTICE", in: terminal)
    try settle(terminal)
    #expect(showsBoard(terminal))
  }

  @Test("The arrow keys and a click on a name select a transition and play its insertion")
  func browse() throws {
    let terminal = try gallery(.blinds, duration: .milliseconds(1050))
    defer { terminal.shutdown() }
    try settle(terminal)
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Checker") })
    try settle(terminal)
    #expect(described(in: terminal)?.entry == "checker")
    #expect(showsBoard(terminal))

    try terminal.press(KeyPress(.arrowUp))
    try terminal.press(KeyPress(.arrowUp))
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    #expect(terminal.lines.contains { $0.contains("32 of 32") })

    try click("Marquee trace", in: terminal)
    #expect(terminal.lines.contains { $0.contains("▸ Marquee trace") })
    // The board of Checker leaves first. Then the outline of the marquee is drawn before its
    // board fades in.
    try step(terminal) { described(in: terminal)?.entry == "marqueeTrace" }
    try terminal.advance(by: .milliseconds(264))
    #expect(terminal.lines.contains { $0.contains("╶") })
    #expect(!showsBoard(terminal))
    try settle(terminal)
    #expect(showsBoard(terminal))
  }

  // MARK: Switching

  @Test(
    "A new selection plays the old board out with its transition and then the new one in, and their lines fade with them"
  )
  func switching() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    // The lines that describe the first entry fade in with its board.
    #expect(described(in: terminal) == nil)
    try terminal.advance(by: .milliseconds(500))
    let faint = try #require(described(in: terminal))
    #expect(faint.entry == "wipe")
    #expect((1..<9).contains(boardRows(in: terminal)))
    try settle(terminal)
    let full = try #require(described(in: terminal))
    #expect(full.entry == "wipe" && full.ink > faint.ink)
    #expect(boardRows(in: terminal) == 9)

    // The list and the count follow the key at once. The stage keeps the old entry.
    let pressed = terminal.now
    try terminal.press(KeyPress(.arrowUp))
    #expect(terminal.lines.contains { $0.contains("▸ Wave") })
    #expect(terminal.lines.contains { $0.contains("30 of 32") })
    #expect(described(in: terminal)?.entry == "wipe")
    #expect(boardRows(in: terminal) == 9)

    // Halfway out, Wipe has taken some of the rows away, and the lines are faint.
    try terminal.advance(by: .milliseconds(500))
    let leaving = try #require(described(in: terminal))
    #expect(leaving.entry == "wipe" && leaving.ink < full.ink)
    #expect((1..<9).contains(boardRows(in: terminal)))

    // The old board has gone. Wave brings its own board in, and its lines are faint.
    try terminal.advance(by: .seconds(1))
    let entering = try #require(described(in: terminal))
    #expect(entering.entry == "wave" && entering.ink < full.ink)
    #expect((1..<9).contains(boardRows(in: terminal)))

    try settle(terminal)
    let arrived = try #require(described(in: terminal))
    #expect(arrived.entry == "wave" && arrived.ink == full.ink)
    #expect(boardRows(in: terminal) == 9)
    #expect(terminal.lines.contains { $0.contains("Space or click  Remove") })
    // The switch took one duration for the way out and one for the way in.
    let length = pressed.duration(to: terminal.now)
    #expect(length >= .seconds(2) && length < .milliseconds(2300))
  }

  @Test("A board that the user has removed is not played out, and its lines don't fade")
  func switchingWhileRemoved() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    try settle(terminal)
    let full = try #require(described(in: terminal))
    try terminal.press(KeyPress(.space))
    try settle(terminal)
    #expect(boardRows(in: terminal) == 0)
    #expect(described(in: terminal)?.ink == full.ink)

    // The lines of Wipe leave on the frame of the key, and Wave starts to enter.
    let pressed = terminal.now
    try terminal.press(KeyPress(.arrowUp))
    #expect(described(in: terminal)?.entry != "wipe")
    try terminal.advance(by: .milliseconds(500))
    let entering = try #require(described(in: terminal))
    #expect(entering.entry == "wave" && entering.ink < full.ink)
    #expect((1..<9).contains(boardRows(in: terminal)))

    try settle(terminal)
    #expect(described(in: terminal)?.entry == "wave")
    #expect(described(in: terminal)?.ink == full.ink)
    #expect(boardRows(in: terminal) == 9)
    // Only the way in was played.
    let length = pressed.duration(to: terminal.now)
    #expect(length >= .seconds(1) && length < .milliseconds(1200))
  }

  @Test("Keys during a switch move the selection only, and the stage goes to the last one")
  func switchingQuickly() throws {
    let terminal = try gallery(.wipe, duration: .milliseconds(300))
    defer { terminal.shutdown() }
    try settle(terminal)

    /// The entries that the lines describe on the frames from here until the scene rests.
    func entries() throws -> [String] {
      var seen = [described(in: terminal)?.entry].compactMap { $0 }
      try settle(terminal) {
        if let entry = described(in: terminal)?.entry, entry != seen.last { seen.append(entry) }
        return false
      }
      return seen
    }

    // Three steps up the list, and Space, which has no board to bring back.
    try press(KeyPress(.arrowUp), 3, in: terminal)
    try terminal.press(KeyPress(.space))
    #expect(terminal.lines.contains { $0.contains("▸ Unfold") })
    #expect(try entries() == ["wipe", "unfold"])
    #expect(boardRows(in: terminal) == 9)

    // A selection that comes back to the entry on the stage plays that entry out and in.
    try terminal.press(KeyPress(.arrowUp))
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Unfold") })
    var fewest = 9
    try settle(terminal) {
      fewest = min(fewest, boardRows(in: terminal))
      return false
    }
    #expect(fewest == 0)
    #expect(described(in: terminal)?.entry == "unfold")
    #expect(boardRows(in: terminal) == 9)
  }

  @Test("A selection made while the user's removal runs lets it finish, and fades the lines")
  func switchingDuringRemoval() throws {
    let terminal = try gallery(.wipe, duration: .seconds(1))
    defer { terminal.shutdown() }
    try settle(terminal)
    let full = try #require(described(in: terminal))
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(300))
    let remaining = boardRows(in: terminal)
    #expect((1..<9).contains(remaining))

    // The board goes on leaving, and the lines start to fade.
    let pressed = terminal.now
    try terminal.press(KeyPress(.arrowDown))
    #expect(terminal.lines.contains { $0.contains("▸ Zipper") })
    try terminal.advance(by: .milliseconds(400))
    let leaving = try #require(described(in: terminal))
    #expect(leaving.entry == "wipe" && leaving.ink < full.ink)
    #expect(boardRows(in: terminal) < remaining)

    try settle(terminal)
    #expect(described(in: terminal)?.entry == "zipper")
    #expect(boardRows(in: terminal) == 9)
    // The lines took one duration to fade out, and the new entry one to come in.
    let length = pressed.duration(to: terminal.now)
    #expect(length >= .seconds(2) && length < .milliseconds(2300))
  }
}
