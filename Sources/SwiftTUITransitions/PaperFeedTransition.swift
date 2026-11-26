public import SwiftTUIViews

extension Transition where Self == PaperFeedTransition {
  /// A transition that feeds the view upward into place in four short advances, like paper
  /// through a printer.
  public static var paperFeed: Self { Self() }
}

/// A transition that feeds a view upward into place in short mechanical advances.
///
/// On insertion the view starts eight rows below its final position and enters through the
/// bottom edge of its own frame. It moves in four advances. Each advance travels for a little
/// more than half of its beat and then holds still. A removal feeds the view back down and out
/// through the same edge.
///
/// The motion is clipped to the frame of the view, so the view never draws over its
/// neighbors.
///
/// ```swift
/// if showing {
///   Receipt().transition(.paperFeed)
/// }
/// ```
public struct PaperFeedTransition: Transition {
  /// Creates a paper feed transition.
  public init() {}

  /// Returns `content` in place in the identity phase and fed out below its frame in the
  /// other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(PaperFeedFrame(progress: phase.isIdentity ? 1 : 0, rows: 8))
  }
}

private struct PaperFeedFrame: ViewModifier, Animatable {
  var progress: Double
  let rows: Int

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    // In each of four advances the feed moves for 60% of the beat and holds its last row for
    // the remainder.
    let beat = unit(progress) * 4
    let whole = beat.rounded(.down)
    let feed = (whole + unit((beat - whole) / 0.6)) / 4
    let offset = Int((Double(rows) * (1 - feed)).rounded())
    return content.offset(y: offset).clipShape(FeedWindow(progress: feed))
  }
}

/// The part of the frame, measured from its bottom edge, that the paper has reached.
private struct FeedWindow: Shape, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    return Path(rect.region(0, 1 - p, 1, p))
  }
}
