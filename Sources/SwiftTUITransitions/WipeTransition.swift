public import SwiftTUIViews

extension Transition where Self == WipeTransition {
  /// A transition that reveals the view one row at a time, starting at the bottom edge.
  public static var wipe: Self { Self() }

  /// A transition that reveals the view one row, column or diagonal step at a time.
  ///
  /// - Parameter origin: The side or corner at which the reveal begins.
  public static func wipe(from origin: TransitionOrigin) -> Self { Self(from: origin) }
}

/// A transition that reveals a view one row, column or diagonal step at a time.
///
/// On insertion whole rows or columns of cells appear in order, starting at the origin. From a
/// corner the front is a diagonal. A removal hides the cells in the reverse order. A hidden
/// cell shows whatever lies beneath the view.
///
/// ```swift
/// if showing {
///   Sidebar().transition(.wipe(from: .left))
/// }
/// ```
public struct WipeTransition: Transition {
  let origin: TransitionOrigin

  /// Creates a wipe transition.
  ///
  /// - Parameter origin: The side or corner at which the reveal begins. The default is
  ///   ``TransitionOrigin/bottom``.
  public init(from origin: TransitionOrigin = .bottom) {
    self.origin = origin
  }

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(WipeFrame(origin: origin, progress: phase.isIdentity ? 1 : 0))
  }
}

struct WipeFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(WipeKernel(origin: origin, progress: sample)), isEnabled: sample < 1)
  }
}

private struct WipeKernel: CellColorKernel {
  let origin: TransitionOrigin
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let sweep = Sweep(origin, at: point, bounds: context.sourceBounds)
    return sweep.along < Int(Double(sweep.steps) * progress) ? paint : paint.hidden
  }
}
