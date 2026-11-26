public import SwiftTUIViews

extension Transition where Self == CornerDockTransition {
  /// A transition that brings the view in diagonally from the lower right and settles it
  /// after a one-cell overshoot.
  public static var cornerDock: Self { Self() }
}

/// A transition that docks a view from the lower right with a small overshoot.
///
/// On insertion the view starts seven columns to the right of its final position and four rows
/// below it. It fades in as it travels up and to the left. It reaches its final row first,
/// passes its final column by one cell, and then settles back. A removal follows the same path
/// in reverse and fades the view out.
///
/// The motion is clipped to the frame of the view, so the view never draws over its
/// neighbors.
///
/// ```swift
/// if showing {
///   Toast().transition(.cornerDock)
/// }
/// ```
public struct CornerDockTransition: Transition {
  /// Creates a corner dock transition.
  public init() {}

  /// Returns `content` in place in the identity phase, and offset to the lower right and
  /// hidden in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(CornerDockFrame(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct CornerDockFrame: ViewModifier, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let p = unit(progress)
    let x = p < 0.75 ? 7 - 8 * p / 0.75 : -1 + (p - 0.75) / 0.25
    let y = 4 * (1 - unit(p / 0.52))
    return content.offset(x: Int(x.rounded()), y: Int(y.rounded())).opacity(unit(p / 0.25))
      .clipped()
  }
}
