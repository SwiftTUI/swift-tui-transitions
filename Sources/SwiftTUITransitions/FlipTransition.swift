public import SwiftTUIViews

#if canImport(Darwin)
  import Darwin
#elseif canImport(Glibc)
  import Glibc
#elseif canImport(Android)
  import Android
#elseif canImport(Musl)
  import Musl
#elseif canImport(WASILibc)
  import WASILibc
#elseif canImport(ucrt)
  import ucrt
#endif

extension Transition where Self == FlipTransition {
  /// A transition that turns the view to face the viewer like a card, about its vertical
  /// center line, and lets it rock to rest.
  public static var flip: Self { Self() }

  /// A transition that turns the view to face the viewer like a card, and lets it rock to
  /// rest.
  ///
  /// - Parameter origin: The edge of the view that is nearest to the viewer while the view
  ///   turns. The left and right edges turn the view about its vertical center line, and the
  ///   top and bottom edges about its horizontal center line. A corner selects the left or
  ///   right edge.
  public static func flip(from origin: TransitionOrigin) -> Self { Self(from: origin) }
}

/// A transition that turns a view to face the viewer like a card.
///
/// On insertion the view starts edge-on, so that nothing of it shows, and turns about its
/// center line until it faces the viewer. It turns a little too far, swings back, and rocks
/// twice more before it comes to rest. A removal plays the same frames in reverse: the view
/// rocks, and then it turns away.
///
/// The view is drawn in perspective. The edge that the origin names is nearer to the viewer
/// during the first turn, so that edge is drawn larger and the opposite edge smaller, and
/// the lines of the view converge toward the far edge. A turned view is also drawn darker,
/// as if the light came from the viewer. While the view rocks the other edge comes forward
/// in turn.
///
/// The near edge can be larger than the frame of the view, so the transition draws beyond
/// that frame, as far as the edge of the enclosing viewport. It moves the drawn cells of the
/// view and doesn't affect layout. A turned line keeps its first and last cells and drops
/// evenly spaced cells between them, so a bordered view keeps its border while it turns.
/// Where the turn separates the two halves of a wide character, each half becomes a blank
/// that keeps the colors, decorations and hyperlink of the character.
///
/// The turn follows its own keyframes, which ease each swing. A linear animation therefore
/// gives the motion as it was designed.
///
/// ```swift
/// if showing {
///   Card().transition(.flip(from: .top))
/// }
/// ```
public struct FlipTransition: Transition {
  let origin: TransitionOrigin

  /// Creates a flip transition.
  ///
  /// - Parameter origin: The edge of the view that is nearest to the viewer while the view
  ///   turns. The left and right edges turn the view about its vertical center line, and the
  ///   top and bottom edges about its horizontal center line. A corner selects the left or
  ///   right edge. The default is ``TransitionOrigin/left``.
  public init(from origin: TransitionOrigin = .left) {
    self.origin = origin
  }

  /// Returns `content` face-on in the identity phase and edge-on in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(FlipFrame(origin: origin, progress: phase.isIdentity ? 1 : 0))
  }
}

/// The attitude of the card at one moment of the transition.
struct FlipPose {
  /// The angle between the card and the screen, in degrees. At `90` the card is edge-on.
  var angle = 90.0
  /// The opacity of the card.
  var coverage = 0.0

  /// The pose at a moment of an insertion.
  ///
  /// The angles and their timing are those of the `flipInY` animation of Animate.css. Each
  /// swing is a cubic segment, so the card slows where it turns round.
  @MainActor static func pose(at progress: Double) -> FlipPose {
    KeyframeTimeline(initialValue: FlipPose()) {
      KeyframeTrack(\.angle) {
        CubicKeyframe(-20, duration: .milliseconds(400))
        CubicKeyframe(10, duration: .milliseconds(200))
        CubicKeyframe(-5, duration: .milliseconds(200))
        CubicKeyframe(0, duration: .milliseconds(200))
      }
      KeyframeTrack(\.coverage) {
        LinearKeyframe(1, duration: .milliseconds(300))
      }
    }
    .value(progress: progress)
  }
}

struct FlipFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    let pose = FlipPose.pose(at: sample)
    return content.layerEffect(
      CellLayerShader(
        FlipKernel(
          origin: origin, angle: pose.angle * Double.pi / 180, coverage: unit(pose.coverage))
      )
      .drawing(in: .viewport),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

private struct FlipKernel: CellLayerKernel {
  /// How much of its light a card that is edge-on loses.
  private static let shadow = 0.6
  private static let dark = Color(hexRGB: 0)

  let origin: TransitionOrigin
  /// The angle between the card and the screen, in radians.
  let angle: Double
  let coverage: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    let card = FlipCard(origin: origin, angle: angle, bounds: context.sourceBounds)
    let sample = movedSample(at: point, in: source, coverage: coverage) { card.source(for: $0) }
    let shade = Self.shadow * abs(sin(angle))
    guard shade > 0, case .glyph(var glyph) = sample else { return sample }
    let colors = context.resolvedColors(for: glyph.paint)
    glyph.paint.foreground = .color(mix(colors.foreground, Self.dark, amount: shade))
    if glyph.paint.background != .default {
      glyph.paint.background = .color(mix(colors.background, Self.dark, amount: shade))
    }
    return .glyph(glyph)
  }
}

/// A turned card in perspective, for a view with given bounds.
///
/// A line is a column of the view when the card turns about its vertical center line, and a
/// row when it turns about the horizontal one. Positions are counted in cells from the
/// center of the view. The eye is twice the length of a row of lines away from the card,
/// which gives a view of any size the same perspective.
private struct FlipCard {
  /// The distance of the eye, as a multiple of the number of lines.
  private static let eye = 2.0

  let bounds: CellRect
  /// Whether the lines are columns.
  let turnsColumns: Bool
  /// The number of lines, and the number of cells in one line.
  let lines: Int
  let span: Int
  let cosine: Double
  /// The sine of the angle. It is positive when the first line is nearer to the viewer.
  let sine: Double
  let distance: Double
  /// The first and last positions at which a line is drawn.
  let first: Int
  let last: Int

  init(origin: TransitionOrigin, angle: Double, bounds: CellRect) {
    self.bounds = bounds
    let vector = origin.vector
    turnsColumns = vector.x != 0
    lines = turnsColumns ? bounds.size.width : bounds.size.height
    span = turnsColumns ? bounds.size.height : bounds.size.width
    let direction = turnsColumns ? vector.x : vector.y
    let cosine = cos(angle)
    let sine = sin(angle) * (direction > 0 ? 1 : -1)
    let distance = Self.eye * Double(lines)
    self.cosine = cosine
    self.sine = sine
    self.distance = distance

    // The two edges of the card, projected onto the screen.
    let half = Double(lines) / 2
    func projected(_ position: Double) -> Double {
      position * cosine * distance / (distance + position * sine)
    }
    if cosine > 0, lines > 0 {
      first = Int((projected(-half) + half - 0.5).rounded(.up))
      last = Int((projected(half) + half - 0.5).rounded(.down))
    } else {
      first = 0
      last = -1
    }
  }

  /// The cell of the unmodified view that is drawn at `point`, or `nil` for a cell that the
  /// card doesn't cover.
  func source(for point: CellPoint) -> CellPoint? {
    let x = point.x - bounds.origin.x
    let y = point.y - bounds.origin.y
    let along = turnsColumns ? x : y
    let across = turnsColumns ? y : x
    guard along >= first, along <= last else { return nil }

    // The place on the card that is drawn at this position, and its size on the screen.
    let position = Double(along) + 0.5 - Double(lines) / 2
    let denominator = distance * cosine - position * sine
    guard denominator > 0 else { return nil }
    let onCard = position * distance / denominator
    let scale = distance / (distance + onCard * sine)
    guard scale > 0 else { return nil }
    let line = Self.kept(
      along, from: first, to: last, of: lines,
      at: Int((onCard + Double(lines) / 2).rounded(.down)))

    // The line is drawn about its middle at that size.
    let half = Double(span) / 2
    let top = Int((half * (1 - scale) - 0.5).rounded(.up))
    let bottom = span - 1 - top
    guard across >= top, across <= bottom else { return nil }
    let cell = Self.kept(
      across, from: top, to: bottom, of: span,
      at: Int(((Double(across) + 0.5 - half) / scale + half).rounded(.down)))
    return turnsColumns
      ? CellPoint(x: bounds.origin.x + line, y: bounds.origin.y + cell)
      : CellPoint(x: bounds.origin.x + cell, y: bounds.origin.y + line)
  }

  /// The index, out of `count`, that is drawn at `position` in a run of positions.
  ///
  /// The two ends of the run show the first and last indexes, so that the border of a view
  /// stays whole. The positions between them show `sampled`, kept inside the border.
  private static func kept(
    _ position: Int, from first: Int, to last: Int, of count: Int, at sampled: Int
  ) -> Int {
    if last > first {
      if position == first { return 0 }
      if position == last { return count - 1 }
    }
    return count > 2 ? min(count - 2, max(1, sampled)) : min(count - 1, max(0, sampled))
  }
}
