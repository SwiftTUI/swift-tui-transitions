import SwiftTUIViews

/// A separate modifier supplies one clock to both the content and its
/// decoration. That keeps the two stages in sync on retained removals too.
struct CRTPowerEffect: ViewModifier, Animatable {
  var progress: Double
  let phosphor: Color

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let p = unit(progress)
    return content.clipShape(RevealMask(pattern: .crt, progress: p))
      .overlay {
        CenterLine(widthFraction: unit(p / 0.35)).fill(phosphor)
          .frame(height: 1)
          .opacity(1 - unit((p - 0.35) / 0.24))
          .allowsHitTesting(false).accessibilityHidden()
      }
  }
}

private struct CenterLine: Shape {
  var widthFraction: Double
  func path(in rect: Rect) -> Path {
    widthFraction > 0 ? Path(rect.region((1 - widthFraction) / 2, 0, widthFraction, 1)) : Path()
  }
}

struct PagePeelEffect: ViewModifier, Animatable {
  var progress: Double
  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    content.clipShape(RevealMask(pattern: .page, progress: progress))
      .overlay {
        ZStack {
          Fold(progress: progress, highlight: false).fill(Color(red: 0.46, green: 0.64, blue: 0.72))
          Fold(progress: progress, highlight: true).fill(Color(red: 0.91, green: 0.96, blue: 0.93))
        }
        .allowsHitTesting(false).accessibilityHidden()
      }
  }
}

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

struct MarqueeEffect: ViewModifier, Animatable {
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

struct PaperFeedEffect: ViewModifier, Animatable {
  var progress: Double
  let rows: Int
  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    // In each of four advances the feed moves for 60% of the beat and holds
    // its last row for the remainder.
    let beat = unit(progress) * 4
    let whole = beat.rounded(.down)
    let feed = (whole + unit((beat - whole) / 0.6)) / 4
    let offset = Int((Double(rows) * (1 - feed)).rounded())
    return content.offset(y: offset).clipShape(RevealMask(pattern: .feed, progress: feed))
  }
}

struct CornerDockEffect: ViewModifier, Animatable {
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
