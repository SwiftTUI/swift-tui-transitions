import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

@MainActor
@Suite("The slam transition")
struct SlamTests {
  private let field = Field(
    panel: .init(width: 12, height: 4), margin: .init(width: 6, height: 3))

  private func shown(_ origin: TransitionOrigin, at progress: Double) -> [[Shown]] {
    field.shown(
      in: field.draw(field.panel.modifier(SlamFrame(origin: origin, progress: progress))))
  }

  @Test("The view falls from the top of the viewport, gathers speed, and leaves the lower paint")
  func fall() {
    // Half of the way to the landing in time is a quarter of the way in distance.
    #expect(SlamFrame.fall(at: 0) == 0)
    #expect(SlamFrame.fall(at: SlamFrame.impact / 2) == 0.25)
    #expect(SlamFrame.fall(at: SlamFrame.impact) == 1)
    #expect(SlamFrame.fall(at: 0.8) == 1)
    for progress in [0.1, 0.2, 0.3, 0.4, 0.45] {
      let fallen = SlamFrame.fall(at: progress)
      let rise = Int((Double(field.inset.y + field.panelSize.height) * (1 - fallen)).rounded())
      let frame = shown(.top, at: progress)
      for point in field.points {
        let source = CellPoint(x: point.x - field.inset.x, y: point.y - field.inset.y + rise)
        let isPanel =
          (0..<field.panelSize.width).contains(source.x)
          && (0..<field.panelSize.height).contains(source.y)
        #expect(
          frame[point.y][point.x] == (isPanel ? .panel(source) : .lower(point)),
          "\(point) at \(progress)")
      }
    }
  }

  @Test("On landing, the lower paint jolts two rows down and the view stays in place")
  func jolt() {
    #expect(SlamFrame.shake(at: SlamFrame.impact, origin: .top) == CellPoint(x: 0, y: 2))
    let frame = shown(.top, at: SlamFrame.impact)
    for point in field.points {
      let expected: Shown =
        field.frame.contains(point)
        ? .panel(CellPoint(x: point.x - field.inset.x, y: point.y - field.inset.y))
        : point.y < 2 ? .other(" ") : .lower(CellPoint(x: point.x, y: point.y - 2))
      #expect(frame[point.y][point.x] == expected, "\(point)")
    }
  }

  @Test("The shake starts in the direction of the fall, swings back, and dies away")
  func shake() {
    let moments = (0..<500).map { SlamFrame.impact + Double($0) / 1000 }
    let down = moments.map { SlamFrame.shake(at: $0, origin: .top) }
    #expect(down.allSatisfy { $0.x == 0 && abs($0.y) <= 2 })
    #expect(down.first?.y == 2)
    #expect(down.contains { $0.y < 0 })
    // The swing changes direction more than once.
    let signs = down.map { $0.y.signum() }.filter { $0 != 0 }
    #expect(zip(signs, signs.dropFirst()).count { $0 != $1 } >= 2)
    #expect(down.suffix(100).allSatisfy { $0 == .zero })

    #expect(SlamFrame.shake(at: SlamFrame.impact, origin: .bottom) == CellPoint(x: 0, y: -2))
    #expect(SlamFrame.shake(at: SlamFrame.impact, origin: .left) == CellPoint(x: 4, y: 0))
    #expect(SlamFrame.shake(at: SlamFrame.impact, origin: .bottomRight) == CellPoint(x: -4, y: -2))
    // Nothing shakes while the view falls, or at rest.
    #expect(SlamFrame.shake(at: 0.49, origin: .top) == .zero)
    #expect(SlamFrame.shake(at: 1, origin: .top) == .zero)
  }

  @Test("A view from the left travels along its row and jolts the lower paint to the right")
  func sideways() {
    let falling = shown(.left, at: 0.25)
    let travel = Int((Double(field.inset.x + field.panelSize.width) * 0.75).rounded())
    for point in field.points {
      let source = CellPoint(x: point.x - field.inset.x + travel, y: point.y - field.inset.y)
      let isPanel =
        (0..<field.panelSize.width).contains(source.x)
        && (0..<field.panelSize.height).contains(source.y)
      #expect(falling[point.y][point.x] == (isPanel ? .panel(source) : .lower(point)), "\(point)")
    }
    let landed = shown(.left, at: SlamFrame.impact)
    #expect(landed[0][3] == .other(" "))
    #expect(landed[0][4] == .lower(.zero))
    #expect(landed[field.inset.y][field.inset.x] == .panel(.zero))
  }

  @Test("At rest the view and the lower paint are exactly as they are without the transition")
  func rest() {
    let plain = field.draw(field.panel)
    #expect(field.draw(field.panel.modifier(SlamFrame(origin: .top, progress: 1))) == plain)
    #expect(shown(.top, at: 0).joined().allSatisfy { $0.panel == nil })
  }

  @Test("The shake stays inside the nearest clip")
  func clip() {
    let stage = Field(panel: .init(width: 8, height: 2), margin: .init(width: 3, height: 2))
    let room = Field(panel: stage.size, margin: .init(width: 4, height: 3))
    let clipped = ZStack(alignment: .topLeading) {
      stage.lower
      stage.panel.modifier(SlamFrame(origin: .top, progress: SlamFrame.impact))
        .padding(.leading, stage.inset.x).padding(.top, stage.inset.y)
    }
    .frame(width: stage.size.width, height: stage.size.height)
    .clipped()
    let drawn = room.draw(clipped)
    let frame = room.shown(in: drawn)
    let inner = stage.shown(
      in: drawn[room.inset.y..<room.inset.y + stage.size.height].map {
        Array($0[room.inset.x..<room.inset.x + stage.size.width])
      })
    for point in room.points {
      let inside = CellPoint(x: point.x - room.inset.x, y: point.y - room.inset.y)
      guard room.frame.contains(point) else {
        // The paint outside the clip doesn't move.
        #expect(frame[point.y][point.x] == .lower(point), "\(point)")
        continue
      }
      if stage.frame.contains(inside) {
        #expect(drawn[point.y][point.x].style?.backgroundColor == boardBlue, "\(point)")
      } else if inside.y < 2 {
        #expect(inner[inside.y][inside.x] == .other(" "), "\(point)")
      } else {
        #expect(
          inner[inside.y][inside.x] == .lower(CellPoint(x: inside.x, y: inside.y - 2)), "\(point)")
      }
    }
  }
}
