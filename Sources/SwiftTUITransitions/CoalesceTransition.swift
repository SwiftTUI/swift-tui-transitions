public import SwiftTUIViews

extension Transition where Self == CoalesceTransition {
  /// A transition that starts with the blank background of the view and brings in its
  /// characters one by one.
  public static var coalesce: Self { Self() }

  /// A transition that starts with a blank field and brings in the characters of the view
  /// one by one.
  ///
  /// - Parameters:
  ///   - seed: A value that selects the order in which characters appear.
  ///   - paper: The background color of the blank field. Pass `nil` to keep the background
  ///     of each cell.
  public static func coalesce(seed: UInt32 = 0, paper: Color? = nil) -> Self {
    Self(seed: seed, paper: paper)
  }
}

/// A transition that brings the characters of a view into a blank field one by one.
///
/// On insertion every painted cell of the view starts as a space, so the view first appears as
/// a blank field in its own shape. The characters then appear individually, in an order that
/// the seed selects. A removal replaces the characters with spaces again, and the view
/// disappears when the field is blank.
///
/// By default each blank keeps the background of its cell, so only the text changes. Pass a
/// `paper` color to give the blank field one background color. Each cell then changes to its
/// own background at the moment its character appears. A blank also keeps the text
/// decorations and the hyperlink of its cell, and a wide character becomes two blanks.
///
/// To expose the content beneath the view instead of a blank field, use
/// ``DissolveTransition``.
///
/// ```swift
/// if showing {
///   Text("ARRIVING").transition(.coalesce(seed: 7, paper: .blue))
/// }
/// ```
public struct CoalesceTransition: Transition {
  let seed: UInt32
  let paper: Color?

  /// Creates a coalesce transition.
  ///
  /// - Parameters:
  ///   - seed: A value that selects the order in which characters appear. The same seed
  ///     always produces the same frames. The default is `0`.
  ///   - paper: The background color of the blank field. The default is `nil`, which keeps
  ///     the background of each cell.
  public init(seed: UInt32 = 0, paper: Color? = nil) {
    self.seed = seed
    self.paper = paper
  }

  /// Returns `content` unchanged in the identity phase and as a blank field in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      CoalesceFrame(seed: seed, paper: paper, blankFraction: phase.isIdentity ? 0 : 1))
  }
}

struct CoalesceFrame: ViewModifier, Animatable {
  let seed: UInt32
  let paper: Color?
  /// The fraction of the cells that are blank. This is the progress of the upstream dissolve.
  var blankFraction: Double

  nonisolated var animatableData: Double {
    get { blankFraction }
    set { blankFraction = newValue }
  }

  func body(content: Content) -> some View {
    let fraction = unit(blankFraction)
    return content.layerEffect(
      CellLayerShader(
        CoalesceKernel(seed: seed, paper: paper.map { .color($0) }, fraction: Float(fraction))),
      maxSampleOffset: .zero, isEnabled: fraction > 0)
  }
}

/// FX's `dissolve`. With a paper color it is `dissolve_to`.
private struct CoalesceKernel: CellLayerKernel {
  let seed: UInt32
  let paper: CellChannel?
  let fraction: Float

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    let original = source.sample(at: point)
    let lead: CellPoint
    var glyph: CellGlyph
    switch original {
    case .empty: return .empty
    case .glyph(let sampled):
      glyph = sampled
      lead = point
    case .continuation(let columnsBack):
      guard let owner = source.glyph(occupying: point) else { return .empty }
      glyph = owner
      lead = CellPoint(x: point.x - columnsBack, y: point.y)
    }

    // The reference draws one random value for each cell in reading order.
    let bounds = context.sourceBounds
    let row = UInt32(truncatingIfNeeded: lead.y &- bounds.origin.y)
    let column = UInt32(truncatingIfNeeded: lead.x &- bounds.origin.x)
    let index = row &* UInt32(truncatingIfNeeded: bounds.size.width) &+ column
    guard fraction > SplitMix32.fraction(seed: seed, index: index) else { return original }

    // The lead of a wide glyph supplies the style of both of its blanks.
    glyph.character = " "
    if let paper { glyph.paint.background = paper }
    return .glyph(glyph)
  }
}
