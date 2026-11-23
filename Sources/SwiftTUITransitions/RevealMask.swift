import Foundation
import SwiftTUIViews

func unit(_ value: Double) -> Double { min(1, max(0, value)) }

/// Shape paths use SwiftTUI's unit rectangle. Keep all thresholds relative to
/// the two axes so a resize doesn't change the ordering of the reveal.
struct RevealMask: Shape, Animatable {
  enum Pattern: Sendable {
    case clock, zipper, checker, serpentine
    case ink(UInt64)
    case crt, page, feed
  }

  let pattern: Pattern
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    switch pattern {
    case .clock:
      let angle = 2 * Double.pi * p
      let dx = sin(angle)
      let dy = -cos(angle)
      let radius = 0.5 / max(abs(dx), abs(dy))
      var points = [(0.5, 0.5), (0.5, 0.0)]
      let corners = [(1.0, 0.0), (1.0, 1.0), (0.0, 1.0), (0.0, 0.0)]
      for (index, corner) in corners.enumerated() where p > Double(2 * index + 1) / 8 {
        points.append(corner)
      }
      points.append((0.5 + radius * dx, 0.5 + radius * dy))
      return rect.polygon(points)
    case .zipper:
      return Path { path in
        for tooth in 0..<8 {
          let start = Double(tooth) * 0.075
          let left = unit((p - start - (tooth.isMultiple(of: 2) ? 0 : 0.08)) / 0.39)
          let right = unit((p - start - (tooth.isMultiple(of: 2) ? 0.08 : 0)) / 0.39)
          if left + right > 0 {
            path.addRect(
              rect.region(0.5 - left / 2, Double(7 - tooth) / 8, (left + right) / 2, 0.125))
          }
        }
      }
    case .checker:
      return Path { path in
        for row in 0..<3 {
          for col in 0..<5 {
            let delay = (row + col).isMultiple(of: 2) ? 0.0 : 0.32
            let side = unit((p - delay) / 0.68)
            if side > 0 {
              path.addRect(
                rect.region(
                  (Double(col) + (1 - side) / 2) / 5,
                  (Double(row) + (1 - side) / 2) / 3, side / 5, side / 3))
            }
          }
        }
      }
    case .serpentine:
      return Path { path in
        for row in 0..<4 {
          let width = unit(4 * p - Double(row))
          if width > 0 {
            path.addRect(
              rect.region(row.isMultiple(of: 2) ? 0 : 1 - width, Double(row) / 4, width, 0.25))
          }
        }
      }
    case .ink(let seed):
      // Mix the seed once per outline. Only its orientation and lobe shape
      // depend on it, so removal retraces exactly the same contour.
      let bits = (seed ^ (seed >> 32)) &* 0x9E37_79B9_7F4A_7C15
      let turn = Double.pi * 2
      let a = Double(bits & 0xffff) * turn / 65536
      let b = Double((bits >> 48) & 0xffff) * turn / 65536
      return rect.polygon(
        (0..<36).map { index in
          let t = Double(index) * turn / 36
          let radius = p * (0.94 + 0.15 * sin(3 * t + a) + 0.07 * cos(5 * t + b))
          return (0.5 + radius * cos(t), 0.5 + radius * sin(t))
        })
    case .crt:
      let height = unit((p - 0.35) / 0.65)
      return height == 0 ? Path() : Path(rect.region(0, (1 - height) / 2, 1, height))
    case .page:
      let s = 2 * p
      if s <= 1 { return rect.polygon([(1 - s, 0), (1, 0), (1, s)]) }
      return rect.polygon([(0, 0), (1, 0), (1, 1), (2 - s, 1), (0, s - 1)])
    case .feed:
      return Path(rect.region(0, 1 - p, 1, p))
    }
  }
}

extension Rect {
  func region(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
    Rect(
      origin: Point(x: origin.x + x * size.width, y: origin.y + y * size.height),
      size: Size(width: width * size.width, height: height * size.height))
  }

  func polygon(_ points: [(Double, Double)]) -> Path {
    Path { path in
      for (index, pair) in points.enumerated() {
        let point = Point(x: origin.x + pair.0 * size.width, y: origin.y + pair.1 * size.height)
        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      path.close()
    }
  }
}
