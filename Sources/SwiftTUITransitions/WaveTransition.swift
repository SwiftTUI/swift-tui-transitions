public import SwiftTUIViews

#if canImport(Darwin)
  import Darwin
#elseif canImport(Glibc)
  import Glibc
#elseif canImport(Android)
  import Android
#elseif canImport(Musl)
  import Musl
#elseif canImport(WASILibc)
  import WASILibc
#elseif canImport(ucrt)
  import ucrt
#endif

extension Transition where Self == WaveTransition {
  /// A transition that reveals the view behind a glowing, rippling front that rises from the
  /// bottom edge.
  public static var wave: Self { Self() }

  /// A transition that reveals the view behind a glowing, rippling front.
  ///
  /// - Parameter origin: The side or corner at which the front begins.
  public static func wave(from origin: TransitionOrigin) -> Self { Self(from: origin) }
}

/// A transition that reveals a view behind a glowing, rippling front.
///
/// On insertion a front travels across the view from the origin. Its edge ripples from side to
/// side as it moves. Cells ahead of the front are hidden and show whatever lies beneath the
/// view. Cells just behind it glow: their foreground and background are brightened toward the
/// foreground color of the terminal, and the glow fades over the next few cells. A removal
/// sends the front back to the origin.
///
/// ```swift
/// if showing {
///   Results().transition(.wave(from: .left))
/// }
/// ```
public struct WaveTransition: Transition {
  let origin: TransitionOrigin

  /// Creates a wave transition.
  ///
  /// - Parameter origin: The side or corner at which the front begins. The default is
  ///   ``TransitionOrigin/bottom``.
  public init(from origin: TransitionOrigin = .bottom) {
    self.origin = origin
  }

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(WaveFrame(origin: origin, progress: phase.isIdentity ? 1 : 0))
  }
}

struct WaveFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(WaveKernel(origin: origin, progress: sample)), isEnabled: sample < 1)
  }
}

private struct WaveKernel: CellColorKernel {
  let origin: TransitionOrigin
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let sweep = Sweep(origin, at: point, bounds: context.sourceBounds)
    let norm = sweep.isDiagonal ? 1 / 2.0.squareRoot() : 1
    let length = sweep.extent * norm
    let amplitude = min(3, length / 6)
    let front = -amplitude + progress * (length + 2 * amplitude + 6)
    let phase = progress * 0.75 * 2 * Double.pi
    let wobble = amplitude * sin(sweep.laneMidpoint * norm * 2 * Double.pi / 18 + phase)
    let behind = front + wobble - sweep.midpoint * norm
    if behind >= 6 { return paint }
    guard behind >= 0 else { return paint.hidden }
    let strength = (1 - behind / 6) * (1 - behind / 6)
    let colors = context.resolvedColors(for: paint)
    let glow = context.appearance.foregroundColor
    var changed = paint
    changed.foreground = .color(mix(colors.foreground, glow, amount: 0.85 * strength))
    changed.background = .color(mix(colors.background, glow, amount: 0.4 * strength))
    return changed
  }
}
