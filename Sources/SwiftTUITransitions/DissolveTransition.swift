public import SwiftTUIViews

extension Transition where Self == DissolveTransition {
  /// A transition that reveals the cells of the view one by one in a scattered order.
  public static var dissolve: Self { Self() }

  /// A transition that reveals the cells of the view one by one in a scattered order.
  ///
  /// - Parameter seed: A value that selects the order in which cells appear.
  public static func dissolve(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that reveals the cells of a view one by one in a scattered order.
///
/// On insertion the cells appear individually, in an order that the seed selects, until the
/// whole view is present. A removal hides them in the reverse order. A hidden cell is a hole:
/// it shows whatever lies beneath the view.
///
/// To keep the background of the view in place and change only its text, use
/// ``CoalesceTransition``.
///
/// ```swift
/// if showing {
///   Banner().transition(.dissolve(seed: 7))
/// }
/// ```
public struct DissolveTransition: Transition {
  let seed: UInt32

  /// Creates a dissolve transition.
  ///
  /// - Parameter seed: A value that selects the order in which cells appear. The same seed
  ///   always produces the same frames. The default is `0`.
  public init(seed: UInt32 = 0) {
    self.seed = seed
  }

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(DissolveFrame(seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct DissolveFrame: ViewModifier, Animatable {
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(DissolveKernel(seed: seed, progress: sample)), isEnabled: sample < 1)
  }
}

private struct DissolveKernel: CellColorKernel {
  let seed: UInt32
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    return cellHash(at: point, seed: seed) < progress ? paint : paint.hidden
  }
}
