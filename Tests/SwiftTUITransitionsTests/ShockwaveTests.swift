import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

@MainActor
@Suite("The shockwave transition")
struct ShockwaveTests {
  private static let reach = 16.0
  /// How far from the ring the lower paint moves, in columns.
  private static let band = 3.5

  private let field = Field(
    panel: .init(width: 20, height: 6), margin: .init(width: 12, height: 5))

  /// The distance from the center of the panel to one of its corners.
  private var corner: Double {
    let width = Double(field.panelSize.width)
    let height = 2 * Double(field.panelSize.height)
    return (width * width + height * height).squareRoot() / 2
  }

  private func radius(at progress: Double) -> Double { progress * (corner + Self.reach) }

  private func draw(at progress: Double, reach: Int = Int(reach)) -> [[RasterCell]] {
    field.draw(field.panel.modifier(ShockwaveFrame(reach: reach, progress: progress)))
  }

  @Test("The view appears in place inside a round ring that grows from its center")
  func reveal() {
    var counts: [Int] = []
    for progress in [0.05, 0.15, 0.25, 0.35, 0.6] {
      let frame = field.shown(in: draw(at: progress))
      let radius = radius(at: progress)
      for point in field.points where field.frame.contains(point) {
        let source = CellPoint(x: point.x - field.inset.x, y: point.y - field.inset.y)
        let isInside = field.distanceFromCenter(point) < radius
        #expect(
          (frame[point.y][point.x] == .panel(source)) == isInside, "\(point) at \(progress)")
      }
      // The view is never drawn outside its frame.
      for point in field.points where !field.frame.contains(point) {
        #expect(frame[point.y][point.x].panel == nil, "\(point) at \(progress)")
      }
      counts.append(frame.joined().count { $0.panel != nil })
    }
    #expect(counts == counts.sorted())
    #expect(counts.first! > 0)
    #expect(counts.last == field.panelSize.width * field.panelSize.height)
  }

  @Test("The ring pushes the lower paint outward by a few cells and lights it")
  func ripple() {
    for progress in [0.3, 0.6, 0.8] {
      let drawn = draw(at: progress)
      let frame = field.shown(in: drawn)
      let radius = radius(at: progress)
      var moved = 0
      var lit = 0
      for point in field.points {
        guard case .lower(let source) = frame[point.y][point.x] else {
          #expect(frame[point.y][point.x].panel != nil, "\(point) at \(progress)")
          continue
        }
        let distance = field.distanceFromCenter(point)
        let style = drawn[point.y][point.x].style
        guard abs(distance - radius) < Self.band else {
          // The paint away from the ring is untouched.
          #expect(source == point, "\(point) at \(progress)")
          #expect(style?.foregroundColor == fieldInk && style?.backgroundColor == fieldPaper)
          continue
        }
        // The paint in the band comes from nearer to the center, at most three columns away.
        #expect(abs(source.x - point.x) <= 3 && abs(source.y - point.y) <= 2, "\(point)")
        #expect(field.distanceFromCenter(source) <= distance + 1.2, "\(point) at \(progress)")
        if source != point { moved += 1 }
        if style?.foregroundColor != fieldInk { lit += 1 }
      }
      #expect(moved > 0, "at \(progress)")
      #expect(lit > 0, "at \(progress)")
    }
  }

  @Test("The ring dies out at its reach, and the view rests unchanged")
  func rest() {
    let plain = field.draw(field.panel)
    #expect(draw(at: 1) == plain)
    // Just before the end the ring has no strength left.
    let last = field.shown(in: draw(at: 0.999))
    for point in field.points where !field.frame.contains(point) {
      #expect(last[point.y][point.x] == .lower(point), "\(point)")
    }
    #expect(draw(at: 0.5, reach: -5) == draw(at: 0.5, reach: 0))
    #expect(draw(at: 0.5, reach: 0) != draw(at: 0.5, reach: 16))
    #expect(field.shown(in: draw(at: 0)).joined().allSatisfy { $0.panel == nil })
  }

  @Test("A glowing rim follows the ring across the view")
  func glow() {
    let drawn = draw(at: 0.2)
    let radius = radius(at: 0.2)
    var bright = 0
    for point in field.points where field.frame.contains(point) {
      let distance = field.distanceFromCenter(point)
      guard distance < radius else { continue }
      let paper = drawn[point.y][point.x].style?.backgroundColor
      if radius - distance > 6 {
        #expect(paper == boardBlue, "\(point)")
      } else if paper != boardBlue {
        bright += 1
      }
    }
    #expect(bright > 0)
  }

  @Test("Wide characters beneath the ring stay whole or become blanks")
  func wideLowerPaint() {
    for progress in [0.1, 0.25, 0.4, 0.55, 0.7, 0.85] {
      let scene = ZStack {
        WidePanel()
        Text("AB").background(boardBlue)
          .modifier(ShockwaveFrame(reach: 8, progress: progress))
      }
      let frame = DefaultRenderer().render(
        scene, proposal: .init(width: WidePanel.width, height: WidePanel.height))
      #expect(frame.diagnostics.runtime.issues.isEmpty)
      expectWholeGlyphs(in: frame.rasterSurface.cells, "at \(progress)")
    }
  }
}
