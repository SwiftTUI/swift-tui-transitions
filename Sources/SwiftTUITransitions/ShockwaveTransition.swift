public import SwiftTUIViews

extension Transition where Self == ShockwaveTransition {
  /// A transition that reveals the view inside a ring that bursts from its center and ripples
  /// through the content around it.
  public static var shockwave: Self { Self() }

  /// A transition that reveals the view inside a ring that bursts from its center and ripples
  /// through the content around it.
  ///
  /// - Parameter reach: The distance, in columns, that the ring travels beyond the farthest
  ///   corner of the view.
  public static func shockwave(reach: Int) -> Self { Self(reach: reach) }
}

/// A transition that reveals a view inside a ring that ripples through the content around
/// it.
///
/// On insertion a ring grows from the center of the view. The view appears inside the ring,
/// and its cells glow for a moment as the ring passes them. The ring also travels through the
/// content that lies beneath the view and around it, as far as the edge of the enclosing
/// viewport: it pushes that content outward by up to three columns and brightens it, and the
/// content settles back behind the ring. Once the ring has left the frame of the view it
/// weakens, and it dies out `reach` columns beyond the farthest corner. A removal plays the
/// same frames in reverse: the ring gathers from the surroundings and closes over the view.
///
/// The ring is round on screen. The transition reads the proportions of a cell from the
/// terminal, where it reports them, and otherwise counts a row as two columns.
///
/// The transition reads the cells beneath the view on every frame, so the ripple follows
/// content that changes while it runs. It moves drawn cells only: nothing is laid out again,
/// and a view that is drawn above this one doesn't move. A wide character in the band of the
/// ring is drawn as blanks that keep its colors.
///
/// ```swift
/// ZStack {
///   Timetable()
///   if showing {
///     Notice().transition(.shockwave(reach: 24))
///   }
/// }
/// ```
public struct ShockwaveTransition: Transition {
  let reach: Int

  /// Creates a shockwave transition.
  ///
  /// - Parameter reach: The distance, in columns, that the ring travels beyond the farthest
  ///   corner of the view. The ring loses its strength over that distance. The default is
  ///   `16`, and a negative value counts as `0`.
  public init(reach: Int = 16) {
    self.reach = reach
  }

  /// Returns `content` unchanged in the identity phase and hidden inside a closed ring in the
  /// other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(ShockwaveFrame(reach: reach, progress: phase.isIdentity ? 1 : 0))
  }
}

struct ShockwaveFrame: ViewModifier, Animatable {
  let reach: Int
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      .compositing(ShockwaveKernel(reach: Double(max(0, reach)), progress: sample))
        .drawing(in: .viewport),
      maxSampleOffset: .cells(x: ShockwaveKernel.readReach.x, y: ShockwaveKernel.readReach.y),
      isEnabled: sample < 1)
  }
}

private struct ShockwaveKernel: CellCompositingKernel {
  /// How far from the ring the lower paint moves, in columns.
  private static let band = 3.5
  /// The largest distance that the ring pushes the lower paint, in columns.
  private static let push = 3.0
  /// How far behind the ring the cells of the view glow, in columns.
  private static let trail = 6.0
  /// The distance over which the kernel reads the lower paint. The extra columns cover the
  /// neighbors of a wide glyph.
  static let readReach = (x: Int(push) + 2, y: Int(push))

  let reach: Double
  let progress: Double

  func composite(
    at point: CellPoint, source: CellLayer, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    let ring = ShockwaveRing(
      progress: progress, reach: reach, bounds: context.sourceBounds,
      aspect: context.cellPixelMetrics.aspectRatio)
    return writeOverLowerPaint(at: point, backdrop: backdrop) { position in
      draw(at: position, ring: ring, source: source, backdrop: backdrop, context: context)
    }
  }

  /// What the transition draws at one position: a cell of the view inside the ring, moved
  /// lower paint in the band of the ring, and nothing elsewhere.
  private func draw(
    at point: CellPoint, ring: ShockwaveRing, source: CellLayer, backdrop: CellLayer,
    context: CellEffectContext
  ) -> CellCompositeResult {
    // A wide glyph of the view appears when the ring has passed all of its columns.
    switch ring.reveals(point) ? source.sample(at: point) : .empty {
    case .glyph(var glyph):
      let span = (0..<glyph.width).map { CellPoint(x: point.x + $0, y: point.y) }
      if span.allSatisfy(ring.reveals) {
        let glow = span.map { ring.glow(at: $0, trail: Self.trail) }.max() ?? 0
        if glow > 0 {
          let colors = context.resolvedColors(for: glyph.paint)
          let light = context.appearance.foregroundColor
          glyph.paint.foreground = .color(mix(colors.foreground, light, amount: 0.85 * glow))
          if glyph.paint.background != .default {
            glyph.paint.background = .color(mix(colors.background, light, amount: 0.45 * glow))
          }
        }
        return .replace(.glyph(glyph))
      }
    case .continuation(let back):
      if let owner = source.glyph(occupying: point),
        (0..<owner.width).allSatisfy({
          ring.reveals(CellPoint(x: point.x - back + $0, y: point.y))
        })
      {
        return .replace(.continuation(columnsBack: back))
      }
    case .empty:
      break
    }
    return ripple(at: point, ring: ring, backdrop: backdrop, context: context)
  }

  /// The lower paint at a position in the band of the ring. The ring pushes the paint
  /// outward, so the position shows the paint that lies nearer to the center.
  private func ripple(
    at point: CellPoint, ring: ShockwaveRing, backdrop: CellLayer, context: CellEffectContext
  ) -> CellCompositeResult {
    let offset = ring.offset(to: point)
    let amount = ring.strength * (1 - abs(offset.distance - ring.radius) / Self.band)
    guard amount > 0, offset.distance > 0 else { return .keepDestination }
    let reach = Self.push * amount / offset.distance
    let from = CellPoint(
      x: point.x - Int((reach * offset.x).rounded()),
      y: point.y - Int((reach * offset.y / ring.aspect).rounded()))
    guard var lower = backdrop.glyph(occupying: from) else {
      return from == point ? .keepDestination : .replace(.empty)
    }
    if lower.width > 1 { lower.character = " " }
    let colors = context.resolvedColors(for: lower.paint)
    let light = context.appearance.foregroundColor
    lower.paint.foreground = .color(mix(colors.foreground, light, amount: 0.7 * amount))
    if lower.paint.background != .default {
      lower.paint.background = .color(mix(colors.background, light, amount: 0.3 * amount))
    }
    return .replace(.glyph(lower))
  }
}

/// The ring at one moment of the transition, for a view with given bounds.
///
/// Distances are in columns. A row is `aspect` columns tall, so the ring is round on screen.
private struct ShockwaveRing {
  let bounds: CellRect
  let aspect: Double
  /// The center of the view.
  let center: (x: Double, y: Double)
  let radius: Double
  /// How strongly the ring moves and lights the lower paint, in `0...1`.
  let strength: Double

  init(progress: Double, reach: Double, bounds: CellRect, aspect: Double) {
    self.bounds = bounds
    self.aspect = aspect > 0 && aspect.isFinite ? aspect : 2
    let width = Double(bounds.size.width)
    let height = self.aspect * Double(bounds.size.height)
    center = (
      Double(bounds.origin.x) + width / 2, self.aspect * Double(bounds.origin.y) + height / 2
    )
    let corner = (width * width + height * height).squareRoot() / 2
    radius = progress * (corner + reach)
    // The ring keeps its strength inside the view and loses it on the way out.
    strength = radius <= corner ? 1 : reach > 0 ? unit(1 - (radius - corner) / reach) : 0
  }

  /// The offset of the center of a cell from the center of the view.
  func offset(to point: CellPoint) -> (x: Double, y: Double, distance: Double) {
    let x = Double(point.x) + 0.5 - center.x
    let y = aspect * (Double(point.y) + 0.5) - center.y
    return (x, y, (x * x + y * y).squareRoot())
  }

  /// Whether the ring has passed a cell of the view.
  func reveals(_ point: CellPoint) -> Bool {
    bounds.contains(point) && offset(to: point).distance < radius
  }

  /// How brightly a cell of the view glows, in `0...1`. The glow is brightest at the ring and
  /// fades over `trail` columns behind it.
  func glow(at point: CellPoint, trail: Double) -> Double {
    let behind = radius - offset(to: point).distance
    guard behind >= 0, behind < trail else { return 0 }
    return (1 - behind / trail) * (1 - behind / trail)
  }
}
