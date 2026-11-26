public import SwiftTUIViews

extension Transition where Self == TypewriterTransition {
  /// A transition that reveals the cells of the view in reading order, like text from a
  /// typewriter.
  public static var typewriter: Self { Self() }
}

/// A transition that reveals the cells of a view in reading order.
///
/// On insertion the cells appear from left to right along the top row, then along each row
/// below it, at a constant rate. A removal hides them in the reverse order, from the end of the
/// last row. A hidden cell shows whatever lies beneath the view.
///
/// The transition counts every column of the view, including painted spaces and both columns
/// of a wide character, so the front moves at the same speed over text and over blank space.
///
/// ```swift
/// if showing {
///   Text(message).transition(.typewriter)
/// }
/// ```
public struct TypewriterTransition: Transition {
  /// Creates a typewriter transition.
  public init() {}

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(TypewriterFrame(progress: phase.isIdentity ? 1 : 0))
  }
}

struct TypewriterFrame: ViewModifier, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(TypewriterKernel(progress: sample)), isEnabled: sample < 1)
  }
}

private struct TypewriterKernel: CellColorKernel {
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let bounds = context.sourceBounds
    let count = Double(bounds.size.width) * Double(bounds.size.height)
    let index =
      Double(point.y - bounds.origin.y) * Double(bounds.size.width)
      + Double(point.x - bounds.origin.x)
    return index < (count * progress).rounded(.down) ? paint : paint.hidden
  }
}
