public import SwiftTUIViews

extension Transition where Self == ExplodeTransition {
  /// A transition that assembles the view from scattered fragments, and blasts it apart when
  /// the view is removed.
  public static var explode: Self { Self() }

  /// A transition that assembles the view from scattered fragments, and blasts it apart when
  /// the view is removed.
  ///
  /// - Parameters:
  ///   - force: The distance, in cells, that a fragment travels by the end of a removal.
  ///   - variance: The largest random increase in the distance of a fragment, as a fraction
  ///     of `force`.
  ///   - seed: A value that selects the distance and the shape of each fragment.
  public static func explode(
    force: Double = 8, variance: Double = 0.75, seed: UInt32 = 0
  ) -> Self {
    Self(force: force, variance: variance, seed: seed)
  }
}

/// A transition that blasts a view into fragments.
///
/// On removal every cell of the view is blanked and throws a fragment away from the center of
/// the view. A fragment keeps the foreground color of its cell. It starts as a solid block and
/// decays through smaller block and dot characters as it travels, until it vanishes. An
/// insertion plays the same frames in reverse: the fragments converge and the view assembles
/// from them.
///
/// The fragments travel beyond the frame of the view, as far as the edge of the enclosing
/// viewport. They are drawn over neighboring content and don't affect layout. The space that
/// the view occupies is painted black while the transition runs.
///
/// ```swift
/// if showing {
///   Text("DEPARTURES").transition(.explode(force: 6, seed: 7))
/// }
/// ```
public struct ExplodeTransition: Transition {
  let force: Double
  let variance: Double
  let seed: UInt32

  /// Creates an explode transition.
  ///
  /// - Parameters:
  ///   - force: The distance, in cells, that a fragment travels by the end of a removal. The
  ///     default is `8`.
  ///   - variance: The largest random increase in the distance of a fragment, as a fraction
  ///     of `force`. With the default of `0.75`, a fragment travels between `force` and
  ///     `1.75 × force` cells.
  ///   - seed: A value that selects the distance and the shape of each fragment. The same
  ///     seed always produces the same frames. The default is `0`.
  public init(force: Double = 8, variance: Double = 0.75, seed: UInt32 = 0) {
    self.force = force
    self.variance = variance
    self.seed = seed
  }

  /// Returns `content` unchanged in the identity phase and fully scattered in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      ExplodeFrame(
        force: force, variance: variance, seed: seed, scatter: phase.isIdentity ? 0 : 1))
  }
}

struct ExplodeFrame: ViewModifier, Animatable {
  let force: Double
  let variance: Double
  let seed: UInt32
  /// How far the explosion has run. This is the progress of the upstream effect.
  var scatter: Double

  nonisolated var animatableData: Double {
    get { scatter }
    set { scatter = newValue }
  }

  func body(content: Content) -> some View {
    let kernel = ExplodeKernel(
      force: Float(force), variance: Float(variance), seed: seed, progress: Float(unit(scatter)))
    return content.layerEffect(
      .region(kernel).drawing(in: .viewport), maxSampleOffset: .layerBounds,
      isEnabled: scatter > 0)
  }
}

/// FX's `explode`. The arithmetic uses `Float` so that it selects the same cells as
/// the reference, which computes in `f32`.
struct ExplodeKernel: CellRegionKernel {
  let force: Float
  let variance: Float
  let seed: UInt32
  let progress: Float
  /// The cells that explode, when they are only a part of the layer. The default is the
  /// bounds of the view.
  var area: CellRect? = nil

  private struct Ray {
    let point: CellPoint
    let dx: Float
    let dy: Float
  }

  private static let decay = Array("▉▉▓▙▜▛░▚▗▘▝▔⠢⠌⠐⠁  ")
  private static let black = CellChannel.color(Color(hexRGB: 0))
  private static let blank = CellGlyph(" ", paint: .init(foreground: black, background: black))

  func apply(source: CellLayer, to buffer: inout CellEffectBuffer, context: CellEffectContext) {
    guard progress > 0,
      let area = (area ?? context.sourceBounds).intersection(buffer.bounds)
    else { return }
    let centerX = Float(area.origin.x) + Float(area.size.width) / 2
    let centerY = Float(area.origin.y) + Float(area.size.height) / 2
    var rays: [Ray] = []
    for y in area.origin.y..<area.maxY {
      for x in area.origin.x..<area.maxX {
        let dx = Float(x) - centerX
        let dy = Float(y) - centerY
        let distance = approximateRoot(dx * dx + dy * dy)
        rays.append(
          Ray(
            point: CellPoint(x: x, y: y), dx: distance > 0.1 ? dx / distance : 0,
            dy: distance > 0.1 ? dy / distance : 0))
      }
    }
    // The reference visits cells in this order, and earlier writes take part in later reads.
    // Swift's sort is stable, so ties keep their reading order, as they do in Rust.
    rays.sort { $0.dx + $0.dy < $1.dx + $1.dy }
    var draws: UInt32 = 0
    func random() -> Float {
      defer { draws &+= 1 }
      return SplitMix32.fraction(seed: seed, index: draws)
    }
    for ray in rays {
      let point = ray.point
      let original = buffer.occupant(at: point) ?? CellGlyph(" ")
      buffer.set(Self.blank, at: point)
      guard ray.dx != 0 || ray.dy != 0 else { continue }
      let distance = force * progress * (1 + random() * variance)
      // The reference rejects a negative terminal position before it draws the random value
      // for the decay.
      let x = Float(saturatingSum(context.originInRoot.x, point.x)) + ray.dx * distance
      let y = Float(saturatingSum(context.originInRoot.y, point.y)) + ray.dy * distance
      guard x.sign != .minus, y.sign != .minus else { continue }
      let decay = max(0, progress + (random() * 0.4 - 0.2))
      guard decay <= 1, x.isFinite, y.isFinite, x < Float(Int.max), y < Float(Int.max) else {
        continue
      }
      let target = CellPoint(
        x: saturatingDifference(Int(x.rounded()), context.originInRoot.x),
        y: saturatingDifference(Int(y.rounded()), context.originInRoot.y))
      guard buffer.bounds.contains(target) else { continue }
      // A fragment changes the character and the foreground of the cell on which it lands.
      // That cell keeps its background.
      var landed = buffer.occupant(at: target) ?? CellGlyph(" ")
      landed.character = Self.decay[Int((decay * 17).rounded())]
      landed.paint.foreground = original.paint.foreground
      buffer.set(landed, at: target)
    }
  }
}

extension CellEffectBuffer {
  /// The glyph that covers a position, including a wide glyph whose lead is to its left.
  fileprivate func occupant(at point: CellPoint) -> CellGlyph? {
    switch sample(at: point) {
    case .glyph(let glyph): return glyph
    case .continuation(let back):
      if case .glyph(let glyph) = sample(at: .init(x: point.x - back, y: point.y)) { return glyph }
      return nil
    case .empty: return nil
    }
  }
}

/// The square root as FX computes it, with the `micromath` approximation. An exact
/// root selects different cells.
private func approximateRoot(_ value: Float) -> Float {
  Float(bitPattern: (value.bitPattern + 0x3f80_0000) >> 1)
}

private func saturatingSum(_ value: Int, _ delta: Int) -> Int {
  let (result, overflow) = value.addingReportingOverflow(delta)
  return overflow ? (delta < 0 ? .min : .max) : result
}

private func saturatingDifference(_ value: Int, _ delta: Int) -> Int {
  let (result, overflow) = value.subtractingReportingOverflow(delta)
  return overflow ? (delta > 0 ? .min : .max) : result
}
