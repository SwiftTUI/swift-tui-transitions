public import SwiftTUIViews

extension Transition where Self == MarqueeTraceTransition {
  /// A transition that traces a gold outline around the view, then fades the outline out as
  /// the view fades in.
  public static var marqueeTrace: Self { Self() }

  /// A transition that traces an outline around the view, then fades the outline out as the
  /// view fades in.
  ///
  /// - Parameter ink: The color of the outline.
  public static func marqueeTrace(ink: Color) -> Self { Self(ink: ink) }
}

/// A transition that traces an outline around a view before the view fades in.
///
/// During the first half of an insertion a line travels around the perimeter of the view until
/// the outline is complete. During the second half the view fades in and the outline fades
/// out. A removal plays the same frames in reverse: the view fades into its outline, and the
/// line retracts.
///
/// ```swift
/// if showing {
///   Alert().transition(.marqueeTrace(ink: .yellow))
/// }
/// ```
public struct MarqueeTraceTransition: Transition {
  let ink: Color

  /// Creates a marquee trace transition.
  ///
  /// - Parameter ink: The color of the outline. The default is a warm gold.
  public init(ink: Color = Color(red: 1, green: 0.81, blue: 0.38)) {
    self.ink = ink
  }

  /// Returns `content` at full opacity in the identity phase and hidden in the other phases,
  /// with the outline drawn over it.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(MarqueeTraceFrame(progress: phase.isIdentity ? 1 : 0, ink: ink))
  }
}

private struct MarqueeTraceFrame: ViewModifier, Animatable {
  var progress: Double
  let ink: Color

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let p = unit(progress)
    return content.opacity(unit((p - 0.5) / 0.5))
      .overlay {
        Rectangle().trim(from: 0, to: unit(p / 0.5)).stroke(ink)
          .opacity(p == 0 ? 0 : 1 - unit((p - 0.6) / 0.4))
          .allowsHitTesting(false).accessibilityHidden()
      }
  }
}
