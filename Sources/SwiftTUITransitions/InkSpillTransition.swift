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

extension Transition where Self == InkSpillTransition {
  /// A transition that reveals the view through an irregular pool that spreads from the
  /// center.
  public static var inkSpill: Self { Self() }

  /// A transition that reveals the view through an irregular pool that spreads from the
  /// center.
  ///
  /// - Parameter seed: A value that selects the outline of the pool.
  public static func inkSpill(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that reveals a view through an irregular pool that spreads from the center.
///
/// On insertion a pool with an uneven, lobed outline grows from the center of the view until
/// it covers every corner. A removal shrinks the pool back to the center along the same
/// outline.
///
/// The seed selects the orientation and the shape of the lobes. The same seed always produces
/// the same outline, so the transition is repeatable.
///
/// ```swift
/// if showing {
///   Notice().transition(.inkSpill(seed: 7))
/// }
/// ```
public struct InkSpillTransition: Transition {
  let seed: UInt32

  /// Creates an ink spill transition.
  ///
  /// - Parameter seed: A value that selects the outline of the pool. The default is `1`.
  public init(seed: UInt32 = 1) {
    self.seed = seed
  }

  /// Returns `content` clipped to the full pool in the identity phase and to an empty pool in
  /// the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.clipShape(InkPool(seed: UInt64(seed), progress: phase.isIdentity ? 1 : 0))
  }
}

private struct InkPool: Shape, Animatable {
  let seed: UInt64
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    // Mix the seed once for each outline. Only the orientation and the shape of the lobes
    // depend on it, so a removal retraces exactly the same outline.
    let bits = (seed ^ (seed >> 32)) &* 0x9E37_79B9_7F4A_7C15
    let turn = Double.pi * 2
    let a = Double(bits & 0xffff) * turn / 65536
    let b = Double((bits >> 48) & 0xffff) * turn / 65536
    return rect.polygon(
      (0..<36).map { index in
        let t = Double(index) * turn / 36
        let radius = p * (0.94 + 0.15 * sin(3 * t + a) + 0.07 * cos(5 * t + b))
        return (0.5 + radius * cos(t), 0.5 + radius * sin(t))
      })
  }
}
