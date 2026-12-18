import SwiftTUIRuntime
import Testing

// Scaffolding for the tests of transitions that move the cells of a view. A test draws a panel
// in which every cell names itself, and reads from the frame which cell of the panel each cell
// of the screen shows.

/// The cell of the lower paint. It shows wherever the transition leaves a hole.
let lower = RasterCell(character: "·")
/// The width of the lower paint that surrounds the panel on every side.
let margin = 2
/// The background of the panels.
let boardBlue = Color(hexRGB: 0x21456e)
private let gold = Color(hexRGB: 0xffcc80)

private struct Surface: ForeignSurfacePayload {
  let grid: ForeignGrid

  init(_ cells: [[RasterCell]]) {
    grid = ForeignGrid(size: .init(width: cells[0].count, height: cells.count), cells: cells)
  }
}

/// A panel in which every cell holds its own character, in front of lower paint that extends
/// beyond it on every side. The character of a drawn cell names the cell of the panel that it
/// came from.
@MainActor
struct Board {
  let width: Int
  let height: Int
  let cells: [[RasterCell]]

  init(_ width: Int, _ height: Int) {
    self.width = width
    self.height = height
    cells = (0..<height).map { y in
      (0..<width).map { x in
        RasterCell(
          character: Character(UnicodeScalar(UInt32(0xE100 + y * width + x))!),
          style: .init(
            foregroundColor: (x + y).isMultiple(of: 2) ? gold : Color.green,
            backgroundColor: boardBlue))
      }
    }
  }

  var size: CellSize { .init(width: width + 2 * margin, height: height + 2 * margin) }

  var panel: some View {
    ForeignSurface(payload: Surface(cells)).frame(width: width, height: height)
  }

  var backdrop: some View {
    ForeignSurface(
      payload: Surface(
        Array(repeating: Array(repeating: lower, count: size.width), count: size.height))
    )
    .frame(width: size.width, height: size.height)
  }

  /// Draws a view of the size of the panel in the place of the panel.
  func draw(_ subject: some View) -> [[RasterCell]] {
    let scene = ZStack(alignment: .topLeading) {
      backdrop
      subject.offset(x: margin, y: margin)
    }
    let frame = DefaultRenderer().render(
      scene, proposal: .init(width: size.width, height: size.height))
    #expect(frame.diagnostics.runtime.issues.isEmpty)
    return frame.rasterSurface.cells
  }

  /// The cell of the panel that each cell of its frame shows, or `nil` for a hole.
  ///
  /// This also checks that every cell outside the frame of the panel shows the lower paint.
  func sources(in drawn: [[RasterCell]]) -> [[CellPoint?]] {
    var result = Array(repeating: [CellPoint?](repeating: nil, count: width), count: height)
    for (y, row) in drawn.enumerated() {
      for (x, cell) in row.enumerated() {
        guard (margin..<margin + width).contains(x), (margin..<margin + height).contains(y) else {
          #expect(cell == lower, "column \(x), row \(y) lies outside the panel")
          continue
        }
        if cell == lower { continue }
        let index = Int(cell.character.unicodeScalars.first!.value) - 0xE100
        #expect((0..<width * height).contains(index), "column \(x), row \(y)")
        result[y - margin][x - margin] = CellPoint(x: index % width, y: index / width)
      }
    }
    return result
  }
}

/// A row or column of a frame, with `#` for a cell of the panel and `.` for a hole.
func mask(_ cells: [CellPoint?]) -> String {
  String(cells.map { $0 == nil ? "." : "#" })
}

/// Rows of wide characters on a background. The odd rows start and end with a narrow letter,
/// so their wide characters lie on the odd columns.
struct WidePanel: View {
  static let width = 24
  static let height = 6

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<Self.height, id: \.self) { row in
        Text(
          row.isMultiple(of: 2)
            ? String(repeating: "界", count: 12) : "a" + String(repeating: "列", count: 11) + "b")
      }
    }
    .background(boardBlue)
  }

  /// The column of the lead of the wide character at a cell, or `nil` for a narrow letter.
  static func lead(at point: CellPoint) -> Int? {
    if point.y.isMultiple(of: 2) { return point.x - point.x % 2 }
    if point.x == 0 || point.x == width - 1 { return nil }
    return point.x - (point.x + 1) % 2
  }
}

/// The lower paint with a panel that is inserted and removed in its upper-left corner.
struct Toggled: View {
  let board: Board
  let shown: Bool
  let transition: AnyTransition

  var body: some View {
    ZStack(alignment: .topLeading) {
      board.backdrop
      if shown { board.panel.transition(transition) }
    }
  }
}
