public import SwiftTUIViews

extension Transition where Self == SuckTransition {
  /// A transition that spreads the view out of a point in the middle of its bottom edge, like
  /// a window that leaves the macOS Dock with the Suck effect.
  public static var suck: Self { Self() }

  /// A transition that spreads the view out of a point on one of its edges, like a window
  /// that leaves the macOS Dock with the Suck effect.
  ///
  /// - Parameters:
  ///   - origin: The edge that holds the point. A corner selects the top or bottom edge and
  ///     places the point at that corner.
  ///   - anchor: The position of the point along the edge, from `0` at the left or top end to
  ///     `1` at the right or bottom end. Pass `nil` for the middle of an edge, or for the
  ///     corner that `origin` names.
  public static func suck(from origin: TransitionOrigin = .bottom, anchor: Double? = nil) -> Self {
    Self(from: origin, anchor: anchor)
  }
}

/// A transition that draws a view into a point on one of its edges, like a window that
/// minimizes into the macOS Dock with the hidden Suck effect.
///
/// On removal the whole view flows toward the point at once, and a part that is nearer to the
/// point moves faster. The outline shrinks toward the point on every side. The middle of the
/// far edge arrives before its ends, so the corners that are farthest from the point trail
/// behind as thin tails, and the last of the view fades at the point. An insertion plays the
/// same frames in reverse.
///
/// ``GenieTransition`` keeps the far edge of the view whole and slides the rows of the view
/// through a funnel one at a time. This transition has no funnel: it moves every edge from
/// the start, and the rows of the view bend toward the point on their way.
///
/// The point lies on the edge of the view itself. The transition draws only inside the frame
/// of the view, so the view never draws over its neighbors, and a cell that the view has left
/// shows whatever lies beneath it. The flow stretches the view along its way to the point and
/// thins it across, so a character near the point can repeat while others drop out. Where
/// the flow separates the two halves of a wide character, each half becomes a blank that
/// keeps the colors, decorations and hyperlink of the character.
///
/// The flow starts gently and gathers speed. With a linear animation, the part of the view
/// that has passed through the point grows at a steady rate in every direction.
///
/// ```swift
/// if showing {
///   Inspector().transition(.suck(from: .bottomRight))
/// }
/// ```
public struct SuckTransition: Transition {
  let origin: TransitionOrigin
  let anchor: Double?

  /// Creates a suck transition.
  ///
  /// - Parameters:
  ///   - origin: The edge that holds the point. A corner selects the top or bottom edge and
  ///     places the point at that corner. The default is ``TransitionOrigin/bottom``.
  ///   - anchor: The position of the point along the edge, from `0` at the left or top end to
  ///     `1` at the right or bottom end. Values outside that range are clamped. The default
  ///     is `nil`, which selects the middle of an edge, or the corner that `origin` names.
  public init(from origin: TransitionOrigin = .bottom, anchor: Double? = nil) {
    self.origin = origin
    self.anchor = anchor
  }

  /// Returns `content` in place in the identity phase and drawn into the point in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      SuckFrame(origin: origin, anchor: anchor, progress: phase.isIdentity ? 1 : 0))
  }
}

struct SuckFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  let anchor: Double?
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      CellLayerShader(SuckKernel(origin: origin, anchor: origin.anchor(anchor), progress: sample)),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

private struct SuckKernel: CellLayerKernel {
  let origin: TransitionOrigin
  /// The position of the point along its edge, in `0...1`.
  let anchor: Double
  let progress: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    guard progress < 1 else { return source.sample(at: point) }
    guard progress > 0 else { return .empty }
    let drain = SuckDrain(
      origin: origin, anchor: anchor, progress: progress, bounds: context.sourceBounds)
    return movedSample(at: point, in: source, coverage: drain.coverage) { drain.source(for: $0) }
  }
}

/// The flow of a view into a point at one moment of the transition, for a view with given
/// bounds.
///
/// Distances are in columns, and a row is two columns tall, so the flow is round on the
/// screen. The flow keeps areas: a part of the view at a distance `d` from the point is drawn
/// at the distance `√(d² − swallowed)` on the same ray, and a part with `d² ≤ swallowed` has
/// passed through the point.
private struct SuckDrain {
  /// The height of a row in columns.
  private static let aspect = 2.0
  /// The distance from the point at which the last of the view starts to fade.
  private static let fadeReach = 4.0

  let bounds: CellRect
  /// The size of the view.
  let width: Double
  let height: Double
  /// The point, measured from the upper-left corner of the view.
  let target: (x: Double, y: Double)
  /// The square of the distance from the point within which the view has passed through it.
  let swallowed: Double
  /// The opacity of the view. Only the last of it is less than opaque.
  let coverage: Double

  init(origin: TransitionOrigin, anchor: Double, progress: Double, bounds: CellRect) {
    self.bounds = bounds
    width = Double(bounds.size.width)
    height = Self.aspect * Double(bounds.size.height)
    let vector = origin.vector
    target =
      vector.y != 0
      ? (anchor * width, vector.y > 0 ? 0 : height) : (vector.x > 0 ? 0 : width, anchor * height)

    var far = 0.0
    for corner in 0..<4 {
      let x = (corner % 2 == 0 ? 0 : width) - target.x
      let y = (corner < 2 ? 0 : height) - target.y
      far = max(far, x * x + y * y)
    }
    // The radius of the part that has passed through the point grows at a steady rate.
    let removal = 1 - progress
    swallowed = far * (removal * removal)
    // The view fades once its farthest corner is close to the point. A view that is smaller
    // than that distance fades all the way.
    let reach = min(Self.fadeReach, far.squareRoot())
    coverage = reach > 0 ? unit((far - swallowed).squareRoot() / reach) : 0
  }

  /// The cell of the unmodified view that is drawn at `point`, or `nil` for a cell that the
  /// view has left.
  func source(for point: CellPoint) -> CellPoint? {
    guard bounds.contains(point) else { return nil }
    let cell = CellPoint(x: point.x - bounds.origin.x, y: point.y - bounds.origin.y)
    // The center of the cell and the place that the flow has brought it from, both as offsets
    // from the point.
    let x = Double(cell.x) + 0.5 - target.x
    let y = Self.aspect * (Double(cell.y) + 0.5) - target.y
    let stretch = (1 + swallowed / (x * x + y * y)).squareRoot()
    // Near the end the rest of the view is thinner than a cell, and the centers of the cells
    // miss it. The cells on the path of a corner then show the nearest cell of the view.
    guard
      let from = holder(x * stretch, y * stretch)
        ?? (isOnTail(cell, x, y) ? holder(x * stretch, y * stretch, isClamped: true) : nil)
    else { return nil }
    return CellPoint(x: bounds.origin.x + from.x, y: bounds.origin.y + from.y)
  }

  /// Whether the path of a corner that has not yet arrived passes through a cell.
  ///
  /// The path is the straight line from the point to the place of the corner. It includes the
  /// cell at the point, which is drawn until the end of a removal. `x` and `y` are the offset
  /// of the center of the cell from the point.
  private func isOnTail(_ cell: CellPoint, _ x: Double, _ y: Double) -> Bool {
    for corner in 0..<4 {
      let cornerX = (corner % 2 == 0 ? 0 : width) - target.x
      let cornerY = (corner < 2 ? 0 : height) - target.y
      let square = cornerX * cornerX + cornerY * cornerY
      guard square > swallowed else { continue }
      let distance = square.squareRoot()
      let directionX = cornerX / distance
      let directionY = cornerY / distance
      if holder(0, 0, side: (directionX, directionY), isClamped: true) == cell { return true }

      // The path has one cell in each column, or one in each row where it is steeper. The
      // cell holds the middle of the part of the path that crosses its column or row.
      let along: Double
      let half: Double
      let rate: Double
      if abs(directionX) * Self.aspect >= abs(directionY) {
        (along, half, rate) = (directionX > 0 ? x : -x, 0.5, abs(directionX))
      } else {
        (along, half, rate) = (directionY > 0 ? y : -y, Self.aspect / 2, abs(directionY))
      }
      guard along + half > 0 else { continue }
      let middle = (max(0, along - half) + along + half) / (2 * rate)
      let tip = (square - swallowed).squareRoot()
      if middle < tip, holder(directionX * middle, directionY * middle, isClamped: true) == cell {
        return true
      }
    }
    return false
  }

  /// The cell of the view that holds the place at an offset from the point, or `nil` for a
  /// place outside the view. A clamped place counts as the nearest cell of the view.
  ///
  /// Cells are counted outward from the point, so that mirrored transitions give mirrored
  /// frames. A place on the line between two cells belongs to the one that is farther from
  /// the point. `side` settles the direction on an axis on which the offset is zero.
  private func holder(
    _ x: Double, _ y: Double, side: (x: Double, y: Double) = (0, 0), isClamped: Bool = false
  ) -> CellPoint? {
    var column = Self.count(from: target.x, by: x, forward: (x != 0 ? x : side.x) >= 0)
    var row = Self.count(
      from: target.y / Self.aspect, by: y / Self.aspect, forward: (y != 0 ? y : side.y) >= 0)
    if isClamped {
      column = min(bounds.size.width - 1, max(0, column))
      row = min(bounds.size.height - 1, max(0, row))
    }
    guard column >= 0, column < bounds.size.width, row >= 0, row < bounds.size.height else {
      return nil
    }
    return CellPoint(x: column, y: row)
  }

  /// The index of the cell that holds the position at an offset from a start, counted in
  /// whole cells from the start in the direction of the offset.
  private static func count(from start: Double, by offset: Double, forward: Bool) -> Int {
    if forward {
      let floor = start.rounded(.down)
      return Int(floor) + Int((start - floor + offset).rounded(.down))
    }
    let ceiling = start.rounded(.up)
    return Int(ceiling) - 1 - Int((ceiling - start - offset).rounded(.down))
  }
}
