import SwiftTUIRuntime
import Testing

// Scaffolding for the tests of transitions that draw beyond the frame of a view, or that move
// the paint beneath it. A test draws a panel in the middle of lower paint. Every cell of the
// panel and of the lower paint names itself, so the frame says what each cell of the screen
// shows and where it came from.

/// The colors of the lower paint of a field.
let fieldInk = Color(hexRGB: 0x8090a0)
let fieldPaper = Color(hexRGB: 0x2c1528)
private let gold = Color(hexRGB: 0xffcc80)

private struct FieldSurface: ForeignSurfacePayload {
  let grid: ForeignGrid

  init(_ cells: [[RasterCell]]) {
    grid = ForeignGrid(size: .init(width: cells[0].count, height: cells.count), cells: cells)
  }
}

/// What one cell of a drawn field shows.
enum Shown: Equatable {
  /// A cell of the panel, in the coordinates of the panel.
  case panel(CellPoint)
  /// A cell of the lower paint, in the coordinates of the field.
  case lower(CellPoint)
  /// Anything else that a transition draws, and a cell that it has cleared.
  case other(Character)

  var panel: CellPoint? {
    if case .panel(let point) = self { return point }
    return nil
  }
}

/// A panel in the middle of lower paint that extends beyond it by a margin on every side.
@MainActor
struct Field {
  private static let panelBase = 0xE100
  private static let lowerBase = 0xEA00

  let panelSize: CellSize
  /// The upper-left corner of the panel in the field.
  let inset: CellPoint
  let size: CellSize

  init(panel: CellSize, margin: CellSize) {
    panelSize = panel
    inset = CellPoint(x: margin.width, y: margin.height)
    size = CellSize(
      width: panel.width + 2 * margin.width, height: panel.height + 2 * margin.height)
  }

  /// The frame of the panel in the field.
  var frame: CellRect { CellRect(origin: inset, size: panelSize) }

  /// The points of the field in reading order.
  var points: [CellPoint] {
    (0..<size.height).flatMap { y in (0..<size.width).map { x in CellPoint(x: x, y: y) } }
  }

  private static func named(
    _ size: CellSize, from base: Int, ink: (Int, Int) -> Color, paper: Color
  )
    -> [[RasterCell]]
  {
    (0..<size.height).map { y in
      (0..<size.width).map { x in
        RasterCell(
          character: Character(UnicodeScalar(UInt32(base + y * size.width + x))!),
          style: .init(foregroundColor: ink(x, y), backgroundColor: paper))
      }
    }
  }

  var panel: some View {
    ForeignSurface(
      payload: FieldSurface(
        Self.named(
          panelSize, from: Self.panelBase,
          ink: { x, y in (x + y).isMultiple(of: 2) ? gold : Color.green }, paper: boardBlue))
    )
    .frame(width: panelSize.width, height: panelSize.height)
  }

  var lower: some View {
    ForeignSurface(
      payload: FieldSurface(
        Self.named(size, from: Self.lowerBase, ink: { _, _ in fieldInk }, paper: fieldPaper))
    )
    .frame(width: size.width, height: size.height)
  }

  /// Draws a view of the size of the panel in the place of the panel.
  func draw(_ subject: some View) -> [[RasterCell]] {
    let scene = ZStack(alignment: .topLeading) {
      lower
      subject.padding(.leading, inset.x).padding(.top, inset.y)
    }
    let frame = DefaultRenderer().render(
      scene, proposal: .init(width: size.width, height: size.height))
    #expect(frame.diagnostics.runtime.issues.isEmpty)
    return frame.rasterSurface.cells
  }

  /// What each cell of a drawn field shows.
  func shown(in drawn: [[RasterCell]]) -> [[Shown]] {
    drawn.map { row in
      row.map { cell in
        let code = Int(cell.character.unicodeScalars.first!.value)
        let panelCount = panelSize.width * panelSize.height
        if (Self.panelBase..<Self.panelBase + panelCount).contains(code) {
          let index = code - Self.panelBase
          return .panel(CellPoint(x: index % panelSize.width, y: index / panelSize.width))
        }
        if (Self.lowerBase..<Self.lowerBase + size.width * size.height).contains(code) {
          let index = code - Self.lowerBase
          return .lower(CellPoint(x: index % size.width, y: index / size.width))
        }
        return .other(cell.character)
      }
    }
  }

  /// The distance of the center of a cell of the field from the center of the panel, in
  /// columns. A row counts as two columns.
  func distanceFromCenter(_ point: CellPoint) -> Double {
    let x = Double(point.x) + 0.5 - Double(inset.x) - Double(panelSize.width) / 2
    let y = 2 * (Double(point.y) + 0.5 - Double(inset.y) - Double(panelSize.height) / 2)
    return (x * x + y * y).squareRoot()
  }
}

/// Checks that every wide glyph of a frame has its tail, and every tail its glyph.
func expectWholeGlyphs(in drawn: [[RasterCell]], _ label: String) {
  for (y, row) in drawn.enumerated() {
    for (x, cell) in row.enumerated() {
      if cell.spanWidth == 2 {
        #expect(
          x + 1 < row.count && row[x + 1].continuationLeadX == x, "\(label): tail at \(x + 1), \(y)"
        )
      }
      if let lead = cell.continuationLeadX {
        #expect(row[lead].spanWidth == x - lead + 1, "\(label): lead of \(x), \(y)")
      }
    }
  }
}
