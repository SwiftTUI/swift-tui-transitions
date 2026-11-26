public import SwiftTUIViews

extension Transition where Self == ZipperTransition {
  /// A transition that opens the view along a central seam with interlocking teeth, starting
  /// at the bottom.
  public static var zipper: Self { Self() }
}

/// A transition that opens a view along a central seam with interlocking teeth.
///
/// The view is divided into eight horizontal teeth. On insertion each tooth widens from the
/// vertical center line, starting with the bottom tooth. Adjacent teeth lead with opposite
/// sides, so the edges of the opening interlock. A removal closes the teeth from the top down.
///
/// ```swift
/// if showing {
///   DetailPanel().transition(.zipper)
/// }
/// ```
public struct ZipperTransition: Transition {
  /// Creates a zipper transition.
  public init() {}

  /// Returns `content` with every tooth open in the identity phase and closed in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.clipShape(ZipperTeeth(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct ZipperTeeth: Shape, Animatable {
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
  }
}
