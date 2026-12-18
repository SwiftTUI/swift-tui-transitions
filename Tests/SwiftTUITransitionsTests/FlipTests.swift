import Foundation
import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

@MainActor
@Suite("The flip transition")
struct FlipTests {
  private let field = Field(
    panel: .init(width: 24, height: 8), margin: .init(width: 6, height: 4))

  private func draw(_ origin: TransitionOrigin, at progress: Double) -> [[RasterCell]] {
    field.draw(field.panel.modifier(FlipFrame(origin: origin, progress: progress)))
  }

  private func shown(_ origin: TransitionOrigin, at progress: Double) -> [[Shown]] {
    field.shown(in: draw(origin, at: progress))
  }

  /// The cells of the panel that each column of the field shows, from top to bottom.
  private func columns(_ frame: [[Shown]]) -> [[CellPoint]] {
    (0..<field.size.width).map { x in frame.compactMap { $0[x].panel } }
  }

  /// The cells of the panel that each row of the field shows, from left to right.
  private func rows(_ frame: [[Shown]]) -> [[CellPoint]] {
    frame.map { row in row.compactMap(\.panel) }
  }

  /// Checks one frame of a card whose lines are the given runs of cells. `line` and `place`
  /// read the index of the line of a cell and its place in the line.
  private func expectCard(
    _ runs: [[CellPoint]], lines: Int, span: Int, line: (CellPoint) -> Int,
    place: (CellPoint) -> Int, _ label: String
  ) {
    let drawn = runs.indices.filter { !runs[$0].isEmpty }
    guard let first = drawn.first, let last = drawn.last else {
      Issue.record("\(label): nothing is drawn")
      return
    }
    // The card is one block of lines, and each position shows one line of the view.
    #expect(drawn.count == last - first + 1, "\(label): one block")
    let indexes = drawn.map { line(runs[$0][0]) }
    for index in drawn {
      #expect(runs[index].allSatisfy { line($0) == line(runs[index][0]) }, "\(label): \(index)")
      // A line keeps the order of its cells and both of its ends.
      let places = runs[index].map(place)
      #expect(zip(places, places.dropFirst()).allSatisfy { $0 <= $1 }, "\(label): \(index) order")
      if places.count > 1 {
        #expect(places.first == 0 && places.last == span - 1, "\(label): \(index) ends")
      }
    }
    // The lines keep their order, and the card keeps its first and last lines.
    #expect(zip(indexes, indexes.dropFirst()).allSatisfy { $0 <= $1 }, "\(label): order")
    if indexes.count > 1 {
      #expect(indexes.first == 0 && indexes.last == lines - 1, "\(label): ends")
    }
  }

  @Test("The card starts edge-on, turns past the viewer and rocks to rest")
  func pose() {
    #expect(FlipPose.pose(at: 0).angle == 90)
    #expect(FlipPose.pose(at: 0).coverage == 0)
    #expect(abs(FlipPose.pose(at: 0.4).angle + 20) < 0.001)
    #expect(abs(FlipPose.pose(at: 0.6).angle - 10) < 0.001)
    #expect(abs(FlipPose.pose(at: 0.8).angle + 5) < 0.001)
    #expect(FlipPose.pose(at: 1).angle == 0)
    // The first turn only closes the angle, and the card is opaque well before it ends.
    let turn = stride(from: 0.0, through: 0.4, by: 0.02).map { FlipPose.pose(at: $0).angle }
    #expect(zip(turn, turn.dropFirst()).allSatisfy { $0 > $1 })
    #expect(FlipPose.pose(at: 0.15).coverage == 0.5)
    #expect(FlipPose.pose(at: 0.3).coverage == 1)
    #expect(FlipPose.pose(at: 0.9).coverage == 1)
  }

  @Test(
    "A card that turns about its vertical line is narrower, and taller on its near edge",
    arguments: [0.08, 0.12, 0.16, 0.2])
  func turnsColumns(_ progress: Double) {
    let size = field.panelSize
    let runs = columns(shown(.left, at: progress))
    expectCard(
      runs, lines: size.width, span: size.height, line: \.x, place: \.y, "left at \(progress)")
    let drawn = runs.filter { !$0.isEmpty }
    #expect(drawn.count < size.width)
    // The left edge is nearer, so it is drawn taller than the frame and the right edge shorter.
    #expect(drawn.first!.count > size.height)
    #expect(drawn.last!.count < size.height)
    let heights = drawn.map(\.count)
    #expect(zip(heights, heights.dropFirst()).allSatisfy { $0 >= $1 })
  }

  @Test(
    "A card that turns about its horizontal line is shorter, and wider on its near edge",
    arguments: [0.14, 0.16, 0.18, 0.2])
  func turnsRows(_ progress: Double) {
    let size = field.panelSize
    let runs = rows(shown(.top, at: progress))
    expectCard(
      runs, lines: size.height, span: size.width, line: \.y, place: \.x, "top at \(progress)")
    let drawn = runs.filter { !$0.isEmpty }
    #expect(drawn.count < size.height)
    #expect(drawn.first!.count > size.width)
    #expect(drawn.last!.count < size.width)
  }

  @Test("The card keeps its shape while it rocks, and the other edge comes forward")
  func rocks() {
    let size = field.panelSize
    for progress in [0.4, 0.5, 0.6, 0.7, 0.8, 0.9] {
      expectCard(
        columns(shown(.left, at: progress)), lines: size.width, span: size.height, line: \.x,
        place: \.y, "at \(progress)")
    }
    // During the first turn the far edge, on the right, is drawn farther inside the frame
    // than the near edge. At the end of that turn the card has turned 20° past the viewer,
    // and the left edge is the far one.
    func gaps(at progress: Double) -> (left: Int, right: Int) {
      let drawn = columns(shown(.left, at: progress)).indices.filter {
        !columns(shown(.left, at: progress))[$0].isEmpty
      }
      return (drawn.first! - field.inset.x, field.inset.x + size.width - 1 - drawn.last!)
    }
    #expect(gaps(at: 0.2).left < gaps(at: 0.2).right)
    #expect(gaps(at: 0.4).left > gaps(at: 0.4).right)
  }

  @Test("Opposite origins give mirrored frames, and a corner selects the left or right edge")
  func mirrors() {
    for progress in [0.15, 0.3, 0.5, 0.7] {
      let size = field.panelSize
      let left = shown(.left, at: progress)
      let right = shown(.right, at: progress)
      let top = shown(.top, at: progress)
      let bottom = shown(.bottom, at: progress)
      for point in field.points {
        let across = left[point.y][field.size.width - 1 - point.x].panel
          .map { Shown.panel(CellPoint(x: size.width - 1 - $0.x, y: $0.y)) }
        #expect(right[point.y][point.x].panel.map(Shown.panel) == across, "\(point)")
        let down = top[field.size.height - 1 - point.y][point.x].panel
          .map { Shown.panel(CellPoint(x: $0.x, y: size.height - 1 - $0.y)) }
        #expect(bottom[point.y][point.x].panel.map(Shown.panel) == down, "\(point)")
      }
      #expect(draw(.topLeft, at: progress) == draw(.left, at: progress))
      #expect(draw(.bottomLeft, at: progress) == draw(.left, at: progress))
      #expect(draw(.topRight, at: progress) == draw(.right, at: progress))
    }
  }

  @Test("Nothing shows edge-on, the view rests unchanged, and the lower paint is never moved")
  func ends() {
    #expect(shown(.left, at: 0).joined().allSatisfy { $0.panel == nil })
    #expect(draw(.left, at: 1) == field.draw(field.panel))
    #expect(draw(.top, at: 1) == field.draw(field.panel))
    for progress in [0.0, 0.2, 0.5, 0.8] {
      let frame = shown(.left, at: progress)
      for point in field.points where frame[point.y][point.x].panel == nil {
        #expect(frame[point.y][point.x] == .lower(point), "\(point) at \(progress)")
      }
    }
  }

  @Test("A turned card is darker, and it fades in while it starts to turn")
  func light() {
    func brightness(_ color: Color?) -> Double {
      guard let color else { return 0 }
      return color.red + color.green + color.blue
    }
    let turned = draw(.left, at: 0.33)
    let frame = field.shown(in: turned)
    let cells = field.points.filter { frame[$0.y][$0.x].panel != nil }
    #expect(!cells.isEmpty)
    // The card is opaque here, so its paper is its own color in shadow.
    for point in cells {
      let paper = turned[point.y][point.x].style?.backgroundColor
      #expect(brightness(paper) < brightness(boardBlue), "\(point)")
      #expect(paper != fieldPaper)
    }
    // Earlier the card is translucent, and the lower paint shows through it.
    let early = draw(.left, at: 0.1)
    let ghost = field.points.filter { field.shown(in: early)[$0.y][$0.x].panel != nil }
    #expect(!ghost.isEmpty)
    let opaque = mixed(
      boardBlue, shadow: 0.6 * abs(sin(FlipPose.pose(at: 0.1).angle * Double.pi / 180)))
    #expect(ghost.allSatisfy { early[$0.y][$0.x].style?.backgroundColor != opaque })
  }

  private func mixed(_ color: Color, shadow: Double) -> Color {
    mix(color, Color(hexRGB: 0), amount: shadow)
  }

  @Test("Wide characters stay whole or become blanks while the card turns")
  func wideGlyphs() {
    for origin in [TransitionOrigin.left, .top] {
      for progress in [0.1, 0.2, 0.3, 0.4, 0.5, 0.7, 0.9] {
        let scene = ZStack {
          Text(String(repeating: "·", count: WidePanel.width + 8))
          WidePanel().modifier(FlipFrame(origin: origin, progress: progress))
        }
        let frame = DefaultRenderer().render(
          scene, proposal: .init(width: WidePanel.width + 8, height: WidePanel.height + 4))
        #expect(frame.diagnostics.runtime.issues.isEmpty)
        expectWholeGlyphs(in: frame.rasterSurface.cells, "\(origin) at \(progress)")
      }
    }
  }
}
