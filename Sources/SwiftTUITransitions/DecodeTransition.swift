public import SwiftTUIViews

extension Transition where Self == DecodeTransition {
  /// A transition that reveals each column of the view behind its own falling front of
  /// bright, flickering code.
  public static var decode: Self { Self() }

  /// A transition that reveals each lane of the view behind its own front of bright,
  /// flickering code.
  ///
  /// - Parameters:
  ///   - origin: The side or corner at which the fronts begin.
  ///   - seed: A value that selects the delay of each lane and the flicker.
  public static func decode(from origin: TransitionOrigin = .top, seed: UInt32 = 0) -> Self {
    Self(from: origin, seed: seed)
  }
}

/// A transition that reveals a view behind fronts of bright, flickering code.
///
/// The view is divided into lanes that run along the direction of travel: columns when the
/// origin is the top or bottom, rows when it is the left or right, and diagonals from a
/// corner. On insertion a front travels along each lane from the origin. Every lane starts
/// after its own delay, which the seed selects, and all the lanes finish together.
///
/// The cell at each front shows a bold hexadecimal digit or symbol in the foreground color of
/// the terminal, and the character changes as the front moves. Cells behind a front show
/// the view. Cells ahead of it show whatever lies beneath the view. A removal sends the fronts
/// back to the origin.
///
/// ```swift
/// if showing {
///   Text(secret).transition(.decode(from: .left, seed: 7))
/// }
/// ```
public struct DecodeTransition: Transition {
  let origin: TransitionOrigin
  let seed: UInt32

  /// Creates a decode transition.
  ///
  /// - Parameters:
  ///   - origin: The side or corner at which the fronts begin. The default is
  ///     ``TransitionOrigin/top``.
  ///   - seed: A value that selects the delay of each lane and the flicker. The same seed
  ///     always produces the same frames. The default is `0`.
  public init(from origin: TransitionOrigin = .top, seed: UInt32 = 0) {
    self.origin = origin
    self.seed = seed
  }

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      DecodeFrame(origin: origin, seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct DecodeFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      CellLayerShader(DecodeKernel(origin: origin, seed: seed, progress: sample)),
      maxSampleOffset: .zero, isEnabled: sample < 1)
  }
}

private struct DecodeKernel: CellLayerKernel {
  private static let code = Array(#"0123456789ABCDEF:=+*<>|/\"#)
  let origin: TransitionOrigin
  let seed: UInt32
  let progress: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    guard progress < 1 else { return source.sample(at: point) }
    let sweep = Sweep(origin, at: point, bounds: context.sourceBounds)
    let delay = cellHash(at: .init(x: sweep.lane, y: -1), seed: seed) * 0.5
    let front = (progress - delay) / (1 - delay) * (Double(sweep.steps) + sweep.stride)
    let along = Double(sweep.along)
    guard along <= front else { return .empty }
    let original = source.sample(at: point)
    guard along + sweep.stride > front, case .glyph(var glyph) = original, glyph.width == 1
    else { return original }
    let step = UInt32(progress * 48)
    let index = cellHash(at: point, seed: seed ^ (step &* 0x9e37_79b9))
    glyph.character = Self.code[Int(index * Double(Self.code.count))]
    glyph.paint.foreground = .color(context.appearance.foregroundColor)
    glyph.emphasis.insert(.bold)
    return .glyph(glyph)
  }
}
