public import SwiftTUIViews

extension Transition where Self == CrossfadeTransition {
  /// A transition that blends the view with the content that lies beneath it.
  public static var crossfade: Self { Self() }
}

/// A transition that blends a view with the content that lies beneath it.
///
/// On insertion the background of each cell changes gradually from the color beneath the
/// view to the cell's own background. During the first half, the characters beneath the
/// view stay visible and fade into that background. During the second half, the characters
/// of the view fade in. A removal plays the same frames in reverse, so the content beneath
/// the view reappears.
///
/// The transition reads the cells beneath the view on every frame. If that content changes
/// while the transition runs, the blend follows it. A cell of the view that has no content
/// leaves the cell beneath it visible.
///
/// ```swift
/// ZStack {
///   Timetable()
///   if showing {
///     Notice().transition(.crossfade)
///   }
/// }
/// ```
public struct CrossfadeTransition: Transition {
  /// Creates a crossfade transition.
  public init() {}

  /// Returns `content` unchanged in the identity phase and replaced by the content beneath it
  /// in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(CrossfadeFrame(progress: phase.isIdentity ? 1 : 0))
  }
}

struct CrossfadeFrame: ViewModifier, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      .compositing(CrossfadeKernel(progress: sample)).drawing(in: .outset(x: 1, y: 0)),
      maxSampleOffset: .cells(x: 1, y: 0), isEnabled: sample < 1)
  }
}

private struct CrossfadeKernel: CellCompositingKernel {
  let progress: Double

  func composite(
    at point: CellPoint, source: CellLayer, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    writeOverLowerPaint(at: point, backdrop: backdrop) { position in
      blend(at: position, source: source, backdrop: backdrop, context: context)
    }
  }

  private func blend(
    at point: CellPoint, source: CellLayer, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    let input = source.sample(at: point)
    guard case .glyph(var glyph) = input else {
      return input == .empty ? .keepDestination : .replace(input)
    }
    guard progress < 1 else { return .replace(input) }
    var lower: CellGlyph?
    if case .glyph(let sampled) = backdrop.sample(at: point) { lower = sampled }
    // The second column of a wide lower glyph has no paper of its own.
    let lowerColors = context.resolvedColors(for: lower?.paint ?? CellPaint())
    let colors = context.resolvedColors(for: glyph.paint)
    let paper = mix(lowerColors.background, colors.background, amount: progress)
    if progress < 0.5, glyph.width == 1, let lower, lower.width == 1 {
      glyph.character = lower.character
      glyph.emphasis = lower.emphasis
      glyph.strikethrough = lower.strikethrough
      glyph.underline = lower.underline.map {
        TextLineStyle(pattern: $0.pattern, color: glyph.underline?.color)
      }
      glyph.copyLink(from: lower)
      glyph.paint.foreground = .color(mix(lowerColors.foreground, paper, amount: 2 * progress))
    } else {
      glyph.paint.foreground = .color(
        mix(paper, colors.foreground, amount: max(2 * progress - 1, 0)))
    }
    glyph.paint.background = .color(paper)
    return .replace(.glyph(glyph))
  }
}
