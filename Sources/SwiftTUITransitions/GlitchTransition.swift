public import SwiftTUIViews

extension Transition where Self == GlitchTransition {
  /// A transition that shows the view as a corrupted signal whose rows snap into place.
  public static var glitch: Self { Self() }

  /// A transition that shows the view as a corrupted signal whose rows snap into place.
  ///
  /// - Parameter seed: A value that selects the rows that shift and the cells that drop out.
  public static func glitch(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that shows a view as a corrupted signal that settles.
///
/// On insertion the view appears at once in its most corrupted state and settles in 16
/// steps. The amount of corruption falls with each step. In every step:
///
/// - Some rows shift sideways by up to six columns. A shifted row is tinted red or cyan.
/// - A few cells drop out and show whatever lies beneath the view.
/// - A few single-column characters become shaded blocks.
///
/// The rows, cells and characters that change are different in each step, and the seed
/// selects them. A removal runs the steps in reverse: the corruption grows, and then the view
/// disappears.
///
/// ```swift
/// if showing {
///   ErrorPanel().transition(.glitch(seed: 7))
/// }
/// ```
public struct GlitchTransition: Transition {
  let seed: UInt32

  /// Creates a glitch transition.
  ///
  /// - Parameter seed: A value that selects the rows that shift and the cells that drop out.
  ///   The same seed always produces the same frames. The default is `0`.
  public init(seed: UInt32 = 0) {
    self.seed = seed
  }

  /// Returns `content` unchanged in the identity phase and at its most corrupted in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(GlitchFrame(seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct GlitchFrame: ViewModifier, Animatable {
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      CellLayerShader(GlitchKernel(seed: seed, progress: sample)),
      maxSampleOffset: .cells(x: 6, y: 0), isEnabled: sample < 1)
  }
}

private struct GlitchKernel: CellLayerKernel {
  private static let shades: [Character] = ["░", "▒", "▓"]
  let seed: UInt32
  let progress: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    guard progress < 1 else { return source.sample(at: point) }
    let step = UInt32(progress * 16)
    let amount = 1 - Double(step) / 16
    let seed = seed ^ (step &* 0x9e37_79b9)
    func rowHash(_ x: Int) -> Double { cellHash(at: .init(x: x, y: point.y), seed: seed) }

    let shifted = rowHash(-1) < amount * 0.4
    var sourcePoint = point
    if shifted {
      let distance = 1 + Int(rowHash(-2) * amount * 6)
      sourcePoint.x -= rowHash(-3) < 0.5 ? -distance : distance
    }
    let u = cellHash(at: point, seed: seed)
    guard u >= amount * 0.03 else { return .empty }

    let original = source.sample(at: sourcePoint)
    var glyph: CellGlyph
    switch original {
    case .empty:
      return .empty
    case .continuation(let back):
      // A shifted row turns a tail that is orphaned at its leading edge into a blank.
      guard shifted, point.x - back < context.sourceBounds.origin.x else { return original }
      glyph = CellGlyph(" ")
    case .glyph(let sampled):
      glyph = sampled
      if shifted, point.x + glyph.width > context.sourceBounds.maxX { glyph.character = " " }
    }
    if shifted {
      let tint = Color(hexRGB: point.y.isMultiple(of: 2) ? 0xff3050 : 0x20e0ff)
      let ink = context.resolvedColors(for: glyph.paint).foreground
      glyph.paint.foreground = .color(mix(ink, tint, amount: 0.3 + 0.5 * amount))
    }
    if u < amount * 0.08, glyph.width == 1, glyph.character != " " {
      let i = cellHash(at: .init(x: point.y, y: point.x), seed: seed)
      glyph.character = Self.shades[Int(i * Double(Self.shades.count))]
    }
    return .glyph(glyph)
  }
}
