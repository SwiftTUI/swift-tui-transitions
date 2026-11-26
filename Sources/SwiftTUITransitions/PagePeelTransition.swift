public import SwiftTUIViews

extension Transition where Self == PagePeelTransition {
  /// A transition that uncovers the view behind a fold that travels diagonally from the
  /// upper-right corner.
  public static var pagePeel: Self { Self() }
}

/// A transition that uncovers a view behind a fold that travels diagonally.
///
/// On insertion the view appears at its upper-right corner. A crease moves toward the
/// lower-left corner and uncovers the view behind it. A two-tone fold, with a shaded side and
/// a highlighted side, rides on the crease. A removal moves the crease back to the upper-right
/// corner.
///
/// ```swift
/// if showing {
///   Timetable().transition(.pagePeel)
/// }
/// ```
public struct PagePeelTransition: Transition {
  /// Creates a page peel transition.
  public init() {}

  /// Returns `content` fully uncovered in the identity phase and fully covered in the other
  /// phases, with the fold drawn on the crease.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(PagePeelFrame(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct PagePeelFrame: ViewModifier, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    content.clipShape(UncoveredPage(progress: progress))
      .overlay {
        ZStack {
          Fold(progress: progress, highlight: false).fill(Color(red: 0.46, green: 0.64, blue: 0.72))
          Fold(progress: progress, highlight: true).fill(Color(red: 0.91, green: 0.96, blue: 0.93))
        }
        .allowsHitTesting(false).accessibilityHidden()
      }
  }
}

/// The part of the page on the upper-right side of the crease.
private struct UncoveredPage: Shape, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    let s = 2 * p
    if s <= 1 { return rect.polygon([(1 - s, 0), (1, 0), (1, s)]) }
    return rect.polygon([(0, 0), (1, 0), (1, 1), (2 - s, 1), (0, s - 1)])
  }
}

/// One of the two triangles that meet at the middle of the crease.
private struct Fold: Shape {
  let progress: Double
  let highlight: Bool

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    let size = min(0.20, p, 1 - p)
    guard size > 0 else { return Path() }
    let x = 1 - p
    let y = p
    let tip = (x + size, y - size)
    let crease = (x, y)
    let end = highlight ? (x + size, y + size) : (x - size, y - size)
    return rect.polygon([tip, crease, end])
  }
}
