public import SwiftTUIViews

extension Transition where Self == SerpentineWipeTransition {
  /// A transition that reveals the view in four horizontal bands, sweeping each band in the
  /// opposite direction to the band above it.
  public static var serpentineWipe: Self { Self() }
}

/// A transition that reveals a view in horizontal bands that sweep in alternating directions.
///
/// The view is divided into four horizontal bands. On insertion the top band opens from left
/// to right. When it is complete the second band opens from right to left, and so on down the
/// view, like a path that winds back and forth. A removal closes the bands from the bottom up
/// along the same path.
///
/// ```swift
/// if showing {
///   LogView().transition(.serpentineWipe)
/// }
/// ```
public struct SerpentineWipeTransition: Transition {
  /// Creates a serpentine wipe transition.
  public init() {}

  /// Returns `content` with every band open in the identity phase and closed in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.clipShape(SerpentineBands(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct SerpentineBands: Shape, Animatable {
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
      for row in 0..<4 {
        let width = unit(4 * p - Double(row))
        if width > 0 {
          path.addRect(
            rect.region(row.isMultiple(of: 2) ? 0 : 1 - width, Double(row) / 4, width, 0.25))
        }
      }
    }
  }
}
