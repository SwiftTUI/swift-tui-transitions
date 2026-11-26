public import SwiftTUIViews

extension Transition where Self == ScrambleTransition {
  /// A transition that shows the text of the view as flickering symbols and digits that
  /// settle into the original characters.
  public static var scramble: Self { Self() }

  /// A transition that shows the text of the view as flickering symbols and digits that
  /// settle into the original characters.
  ///
  /// - Parameter seed: A value that selects the flicker and the order in which cells settle.
  public static func scramble(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that scrambles the text of a view and settles it into the original characters.
///
/// On insertion every single-column character starts as a symbol or a digit and changes
/// through 24 steps. Cells settle into their original characters one by one, in an order
/// that the seed selects. A removal scrambles the cells again in the reverse order.
///
/// Each replacement keeps the foreground, background, text decorations and hyperlink of the
/// cell it replaces. Spaces, wide characters such as CJK ideographs, and empty cells keep
/// their original appearance throughout.
///
/// ```swift
/// if showing {
///   Text("ACCESS GRANTED").transition(.scramble(seed: 7))
/// }
/// ```
public struct ScrambleTransition: Transition {
  let seed: UInt32

  /// Creates a scramble transition.
  ///
  /// - Parameter seed: A value that selects the flicker and the order in which cells settle.
  ///   The same seed always produces the same frames. The default is `0`.
  public init(seed: UInt32 = 0) {
    self.seed = seed
  }

  /// Returns `content` unchanged in the identity phase and fully scrambled in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(ScrambleFrame(seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct ScrambleFrame: ViewModifier, Animatable {
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      CellLayerShader(ScrambleKernel(seed: seed, progress: sample)),
      maxSampleOffset: .zero, isEnabled: sample < 1)
  }
}

private struct ScrambleKernel: CellLayerKernel {
  private static let glyphs = Array(#"!#$%&*+-/<=>?@\^_|~0123456789"#)
  let seed: UInt32
  let progress: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    let original = source.sample(at: point)
    guard progress < 1,
      case .glyph(var glyph) = original,
      glyph.width == 1, glyph.character != " ",
      cellHash(at: point, seed: seed) >= progress
    else { return original }

    // Each of the 24 steps uses a different sequence of glyphs.
    let step = UInt32(progress * 24)
    let flickerSeed = seed ^ (step &* 0x9e37_79b9)
    let index = Int(cellHash(at: point, seed: flickerSeed) * Double(Self.glyphs.count))
    glyph.character = Self.glyphs[index]
    return .glyph(glyph)
  }
}
