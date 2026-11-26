public import SwiftTUIViews

extension Transition where Self == CheckerTransition {
  /// A transition that reveals the view through a checkerboard of tiles that grow from their
  /// centers in two waves.
  public static var checker: Self { Self() }
}

/// A transition that reveals a view through a checkerboard of growing tiles.
///
/// The view is divided into five columns and three rows of tiles. On insertion the tiles of
/// one checkerboard color grow from their centers and reach full size two thirds of the way
/// through. The tiles of the other color start a third of the way through and finish last. A
/// removal shrinks the tiles in the reverse order.
///
/// ```swift
/// if showing {
///   Dashboard().transition(.checker)
/// }
/// ```
public struct CheckerTransition: Transition {
  /// Creates a checker checker transition.
  public init() {}

  /// Returns `content` with every tile at full size in the identity phase and at no size in
  /// the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.clipShape(CheckerTiles(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct CheckerTiles: Shape, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    return Path { path in
      for row in 0..<3 {
        for column in 0..<5 {
          let delay = (row + column).isMultiple(of: 2) ? 0.0 : 0.32
          let side = unit((p - delay) / 0.68)
          if side > 0 {
            path.addRect(
              rect.region(
                (Double(column) + (1 - side) / 2) / 5,
                (Double(row) + (1 - side) / 2) / 3, side / 5, side / 3))
          }
        }
      }
    }
  }
}
