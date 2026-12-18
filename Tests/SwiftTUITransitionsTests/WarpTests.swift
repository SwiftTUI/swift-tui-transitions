import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

@MainActor
@Suite("The warp transition")
struct WarpTests {
  private let field = Field(
    panel: .init(width: 30, height: 8), margin: .init(width: 4, height: 2))

  private func draw(at progress: Double, seed: UInt32 = 7) -> [[RasterCell]] {
    field.draw(field.panel.modifier(WarpFrame(seed: seed, progress: progress)))
  }

  private func isBraille(_ shown: Shown) -> Bool {
    guard case .other(let character) = shown, let scalar = character.unicodeScalars.first else {
      return false
    }
    return (0x2801...0x28FF).contains(scalar.value)
  }

  /// The distance of a cell from the center of the panel, as a fraction of the distance of a
  /// corner.
  private func reach(_ point: CellPoint) -> Double {
    let width = Double(field.panelSize.width)
    let height = 2 * Double(field.panelSize.height)
    return field.distanceFromCenter(point) / ((width * width + height * height).squareRoot() / 2)
  }

  @Test("Streaks of Braille dots cross the frame of the view before the view opens")
  func streaks() {
    var counts: [Int] = []
    for progress in [0.05, 0.15, 0.25, 0.3] {
      let drawn = draw(at: progress)
      let frame = field.shown(in: drawn)
      var streaks = 0
      for point in field.points {
        let cell = frame[point.y][point.x]
        if isBraille(cell) {
          streaks += 1
          // The dots are drawn inside the frame, over the paper of the lower paint.
          #expect(field.frame.contains(point), "\(point) at \(progress)")
          #expect(drawn[point.y][point.x].style?.backgroundColor == fieldPaper)
          #expect(drawn[point.y][point.x].style?.foregroundColor != fieldInk)
        } else {
          #expect(cell == .lower(point), "\(point) at \(progress)")
        }
      }
      counts.append(streaks)
    }
    #expect(counts[0] > 0)
    #expect(counts == counts.sorted())
    // The streaks reach the edge of the frame.
    let late = field.shown(in: draw(at: 0.3))
    #expect(field.points.contains { isBraille(late[$0.y][$0.x]) && reach($0) > 0.8 })
  }

  @Test("The view opens from its center in a flash, ahead of the streaks")
  func opening() {
    #expect(WarpFrame.opening(at: 0.32) == 0)
    #expect(WarpFrame.opening(at: 0.62) == 1)
    for progress in [0.4, 0.47, 0.55] {
      let drawn = draw(at: progress)
      let frame = field.shown(in: drawn)
      let opening = WarpFrame.opening(at: progress)
      for point in field.points where field.frame.contains(point) {
        let source = CellPoint(x: point.x - field.inset.x, y: point.y - field.inset.y)
        let isOpen = reach(point) < opening
        #expect((frame[point.y][point.x] == .panel(source)) == isOpen, "\(point) at \(progress)")
        if isOpen {
          // The flash lightens the paper of an open cell.
          let paper = drawn[point.y][point.x].style?.backgroundColor
          #expect((paper?.red ?? 0) > boardBlue.red + 0.2, "\(point) at \(progress)")
        }
      }
    }
  }

  @Test("The flash cools, the streaks leave, and the view rests unchanged")
  func cooling() {
    func heat(at progress: Double) -> Double {
      let drawn = draw(at: progress)
      #expect(field.shown(in: drawn).joined().count { $0.panel != nil } == 30 * 8)
      return drawn[field.inset.y + 4][field.inset.x + 15].style?.backgroundColor?.red ?? 0
    }
    let reds = [0.65, 0.75, 0.85, 0.95].map(heat)
    #expect(zip(reds, reds.dropFirst()).allSatisfy { $0 > $1 }, "\(reds)")
    #expect(reds.last! >= boardBlue.red)
    #expect(!field.shown(in: draw(at: 0.95)).joined().contains(where: isBraille))
    #expect(draw(at: 1) == field.draw(field.panel))
    #expect(draw(at: 0) == field.draw(Spacer(minLength: 0).frame(width: 30, height: 8)))
  }

  @Test("The seed selects the streaks")
  func seeds() {
    #expect(draw(at: 0.25, seed: 7) == draw(at: 0.25, seed: 7))
    #expect(draw(at: 0.25, seed: 7) != draw(at: 0.25, seed: 8))
    // The view opens the same way for every seed.
    let first = field.shown(in: draw(at: 0.5, seed: 7))
    let second = field.shown(in: draw(at: 0.5, seed: 8))
    #expect(first.map { $0.map(\.panel) } == second.map { $0.map(\.panel) })
  }
}
