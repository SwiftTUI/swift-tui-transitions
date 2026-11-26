public import SwiftTUIViews

extension Transition where Self == BlindsTransition {
  /// A transition that reveals the view through horizontal slats, each three rows tall, that
  /// open from their bottom edges.
  public static var blinds: Self { Self() }

  /// A transition that reveals the view through slats that all open at the same time.
  ///
  /// - Parameters:
  ///   - origin: The side or corner from which every slat opens.
  ///   - size: The number of steps in one slat.
  public static func blinds(from origin: TransitionOrigin = .bottom, size: Int = 3) -> Self {
    Self(from: origin, size: size)
  }
}

/// A transition that reveals a view through slats that all open at the same time.
///
/// The view is divided into slats that run across the direction of travel. On insertion every
/// slat opens one step at a time, starting at the side that faces the origin. A removal closes
/// the slats again. A hidden cell shows whatever lies beneath the view.
///
/// A step is one row from the top or bottom, and one column from the left or right. From a
/// corner the slats are diagonal bands.
///
/// ```swift
/// if showing {
///   Chart().transition(.blinds(from: .left, size: 4))
/// }
/// ```
public struct BlindsTransition: Transition {
  let origin: TransitionOrigin
  let size: Int

  /// Creates a blinds transition.
  ///
  /// - Parameters:
  ///   - origin: The side or corner from which every slat opens. The default is
  ///     ``TransitionOrigin/bottom``.
  ///   - size: The number of steps in one slat. The default is `3`. A value below `1` selects
  ///     the default.
  public init(from origin: TransitionOrigin = .bottom, size: Int = 3) {
    self.origin = origin
    self.size = size > 0 ? size : 3
  }

  /// Returns `content` with every slat open in the identity phase and closed in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      BlindsFrame(origin: origin, size: size, progress: phase.isIdentity ? 1 : 0))
  }
}

struct BlindsFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  let size: Int
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(BlindsKernel(origin: origin, size: size, progress: sample)),
      isEnabled: sample < 1)
  }
}

private struct BlindsKernel: CellColorKernel {
  let origin: TransitionOrigin
  let size: Int
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let sweep = Sweep(origin, at: point, bounds: context.sourceBounds)
    return sweep.along % size < Int(Double(size) * progress) ? paint : paint.hidden
  }
}
