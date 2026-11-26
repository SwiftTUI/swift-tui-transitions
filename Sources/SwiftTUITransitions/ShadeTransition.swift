public import SwiftTUIViews

extension Transition where Self == ShadeTransition {
  /// A transition that builds up each cell of the view through light, medium and dark shaded
  /// blocks.
  public static var shade: Self { Self() }

  /// A transition that builds up each cell of the view through light, medium and dark shaded
  /// blocks.
  ///
  /// - Parameter seed: A value that selects when each cell starts.
  public static func shade(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that builds up each cell of a view through shaded blocks.
///
/// On insertion each cell passes through three block characters, `░`, `▒` and `▓`, before
/// the cell itself appears. The blocks use the background color of the cell, or its
/// foreground color when it has no background, and they are drawn over the background that
/// lies beneath the view. Cells start at different times, which the seed selects, so the view
/// seems to condense out of a grain. A removal runs the same steps in reverse.
///
/// Until a cell starts, it shows whatever lies beneath the view. A wide character, and a
/// space that has no background, has no shaded steps: it appears when its own steps would
/// have finished.
///
/// ```swift
/// ZStack {
///   Timetable()
///   if showing {
///     Notice().transition(.shade(seed: 7))
///   }
/// }
/// ```
public struct ShadeTransition: Transition {
  let seed: UInt32

  /// Creates a shade transition.
  ///
  /// - Parameter seed: A value that selects when each cell starts. The same seed always
  ///   produces the same frames. The default is `0`.
  public init(seed: UInt32 = 0) {
    self.seed = seed
  }

  /// Returns `content` unchanged in the identity phase and replaced by the content beneath it
  /// in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(ShadeFrame(seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct ShadeFrame: ViewModifier, Animatable {
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      .compositing(ShadeKernel(seed: seed, progress: sample)).drawing(in: .outset(x: 1, y: 0)),
      maxSampleOffset: .cells(x: 1, y: 0), isEnabled: sample < 1)
  }
}

private struct ShadeKernel: CellCompositingKernel {
  private static let blocks: [Character] = ["░", "▒", "▓"]
  let seed: UInt32
  let progress: Double

  func composite(
    at point: CellPoint, source: CellLayer, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    writeOverLowerPaint(at: point, backdrop: backdrop) { position in
      shade(at: position, source: source, backdrop: backdrop, context: context)
    }
  }

  /// The shaded step of one cell. A cell is complete when its step reaches `1`.
  private func step(at point: CellPoint, context: CellEffectContext) -> Double {
    let origin = context.sourceBounds.origin
    let local = CellPoint(x: point.x - origin.x, y: point.y - origin.y)
    return (progress - cellHash(at: local, seed: seed) * 0.6) / 0.4
  }

  private func shade(
    at point: CellPoint, source: CellLayer, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    let input = source.sample(at: point)
    if case .continuation(let back) = input {
      // The second column of a wide glyph appears together with its first column.
      let lead = CellPoint(x: point.x - back, y: point.y)
      return progress < 1 && step(at: lead, context: context) < 1
        ? .keepDestination : .replace(input)
    }
    guard case .glyph(var glyph) = input else { return .keepDestination }
    guard progress < 1 else { return .replace(input) }
    let amount = step(at: point, context: context)
    if amount >= 1 { return .replace(input) }
    let index = Int(max(0, amount) * 4)
    guard index > 0, glyph.width == 1,
      glyph.character != " " || glyph.paint.background != .default
    else { return .keepDestination }
    var lower: CellGlyph?
    if case .glyph(let sampled) = backdrop.sample(at: point) { lower = sampled }
    // The second column of a wide lower glyph has no paper of its own.
    let lowerColors = context.resolvedColors(for: lower?.paint ?? CellPaint())
    let colors = context.resolvedColors(for: glyph.paint)
    glyph.character = Self.blocks[index - 1]
    glyph.removeLink()
    glyph.emphasis = []
    glyph.underline = nil
    glyph.strikethrough = nil
    glyph.paint.foreground = .color(
      glyph.paint.background == .default ? colors.foreground : colors.background)
    glyph.paint.background = .color(lowerColors.background)
    return .replace(.glyph(glyph))
  }
}
