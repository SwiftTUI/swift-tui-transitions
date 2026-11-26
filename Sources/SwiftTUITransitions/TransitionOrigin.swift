import SwiftTUIViews

/// The side or corner of a view at which a directional transition begins.
///
/// Pass an origin to a transition that travels across the view, such as
/// ``WipeTransition``, ``BlindsTransition``, ``WaveTransition``, ``SlideInTransition``,
/// ``SlamTransition``, ``DecodeTransition``, ``GenieTransition`` or ``SuckTransition``. An
/// insertion starts at the origin and moves toward the opposite side. A removal returns to
/// the origin.
///
/// ```swift
/// Text("Saved").transition(.wipe(from: .left))
/// ```
///
/// A corner produces a diagonal. Terminal cells are about twice as tall as they are wide, so
/// a diagonal advances one step for each column and two steps for each row.
/// ``GenieTransition`` and ``SuckTransition`` have no diagonal. They read a corner as the top
/// or bottom edge, with the opening or the point at that corner. ``FlipTransition`` reads an
/// origin as the edge of the view that is nearest to the viewer, and a corner as the left or
/// right edge.
public enum TransitionOrigin: Sendable {
  /// The top edge. The transition travels downward.
  case top
  /// The bottom edge. The transition travels upward.
  case bottom
  /// The left edge. The transition travels to the right.
  case left
  /// The right edge. The transition travels to the left.
  case right
  /// The top-left corner. The transition travels down and to the right.
  case topLeft
  /// The top-right corner. The transition travels down and to the left.
  case topRight
  /// The bottom-left corner. The transition travels up and to the right.
  case bottomLeft
  /// The bottom-right corner. The transition travels up and to the left.
  case bottomRight

  /// The direction of travel on each axis.
  var vector: (x: Int, y: Int) {
    switch self {
    case .top: (0, 1)
    case .bottom: (0, -1)
    case .left: (1, 0)
    case .right: (-1, 0)
    case .topLeft: (1, 1)
    case .topRight: (-1, 1)
    case .bottomLeft: (1, -1)
    case .bottomRight: (-1, -1)
    }
  }

  /// The position along an edge of the place into which a transition draws a view, in `0...1`.
  ///
  /// `0` is the left or top end of the edge. Without a position, an edge has the place in its
  /// middle, and a corner has it at its own end of the top or bottom edge. A position outside
  /// `0...1` is clamped, and one that is not a number counts as no position.
  func anchor(_ position: Double?) -> Double {
    if let position, position.isFinite { return unit(position) }
    let vector = vector
    return vector.y == 0 || vector.x == 0 ? 0.5 : vector.x > 0 ? 0 : 1
  }
}

/// The position of one cell along and across a sweep that begins at an origin.
struct Sweep {
  /// The number of steps from the origin to this cell.
  let along: Int
  /// The index of the row, column or diagonal that crosses the sweep at this cell.
  let lane: Int
  /// The number of steps that cover the bounds.
  let steps: Int
  /// The number of steps that one cell occupies.
  let stride: Double
  /// The length of the sweep in half-row units.
  let extent: Double
  /// The center of this cell along the sweep, in half-row units.
  let midpoint: Double
  /// The center of this cell across the sweep, in half-row units.
  let laneMidpoint: Double
  let isDiagonal: Bool

  init(_ origin: TransitionOrigin, at position: CellPoint, bounds: CellRect) {
    let vector = origin.vector
    let width = bounds.size.width
    let height = bounds.size.height
    let x = vector.x >= 0 ? position.x - bounds.origin.x : bounds.maxX - 1 - position.x
    let y = vector.y >= 0 ? position.y - bounds.origin.y : bounds.maxY - 1 - position.y
    isDiagonal = vector.x != 0 && vector.y != 0
    if isDiagonal {
      along = x + 2 * y
      lane = x - 2 * y
      steps = width + 2 * (height - 1)
      stride = 4
      extent = Double(width + 2 * height)
      midpoint = Double(along) + 1.5
      laneMidpoint = Double(lane) - 0.5
    } else if vector.x != 0 {
      along = x
      lane = y
      steps = width
      stride = 1
      extent = Double(width)
      midpoint = Double(x) + 0.5
      laneMidpoint = 2 * Double(y) + 1
    } else {
      along = y
      lane = x
      steps = height
      stride = 1
      extent = 2 * Double(height)
      midpoint = 2 * Double(y) + 1
      laneMidpoint = Double(x) + 0.5
    }
  }
}
