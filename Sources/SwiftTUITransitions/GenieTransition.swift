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

extension Transition where Self == GenieTransition {
  /// A transition that pours the view out of a small opening in the middle of its bottom
  /// edge, like a window that leaves the macOS Dock.
  public static var genie: Self { Self() }

  /// A transition that pours the view out of a small opening on one of its edges, like a
  /// window that leaves the macOS Dock.
  ///
  /// - Parameters:
  ///   - origin: The edge that holds the opening. A corner selects the top or bottom edge and
  ///     places the opening at that corner.
  ///   - anchor: The position of the opening along the edge, from `0` at the left or top end
  ///     to `1` at the right or bottom end. Pass `nil` for the middle of an edge, or for the
  ///     corner that `origin` names.
  public static func genie(from origin: TransitionOrigin = .bottom, anchor: Double? = nil) -> Self {
    Self(from: origin, anchor: anchor)
  }
}

/// A transition that draws a view into a small opening on one of its edges, like a window
/// that minimizes into the macOS Dock.
///
/// A removal has two stages that overlap. First the edge at the origin narrows to an opening
/// that is four columns wide, or two rows tall on the left and right edges. The far edge
/// keeps its size, and the two sides between them bend into S-shaped curves that form a
/// funnel. Then the view slides through the funnel toward the opening, one row or column at a
/// time. Each line of the view is squeezed to the width of the funnel at its position. The
/// far edge enters the opening last and fades as it goes. An insertion plays the same frames
/// in reverse: the view pours out of the opening, and then the funnel opens to the frame of
/// the view.
///
/// The opening lies on the edge of the view itself. The transition draws only inside the
/// frame of the view, so the view never draws over its neighbors, and a cell outside the
/// funnel shows whatever lies beneath the view. A squeezed line keeps its first and last
/// cells and drops evenly spaced cells between them, so a bordered view keeps its border
/// along the curves. Where the squeeze separates the two halves of a wide character, each
/// half becomes a blank that keeps the colors, decorations and hyperlink of the character.
///
/// Both stages ease in and out on their own. A linear animation therefore gives the motion
/// of the original.
///
/// ```swift
/// if showing {
///   Inspector().transition(.genie(from: .bottom, anchor: 0.8))
/// }
/// ```
public struct GenieTransition: Transition {
  let origin: TransitionOrigin
  let anchor: Double?

  /// Creates a genie transition.
  ///
  /// - Parameters:
  ///   - origin: The edge that holds the opening. A corner selects the top or bottom edge and
  ///     places the opening at that corner. The default is ``TransitionOrigin/bottom``.
  ///   - anchor: The position of the opening along the edge, from `0` at the left or top end
  ///     to `1` at the right or bottom end. Values outside that range are clamped. The
  ///     default is `nil`, which selects the middle of an edge, or the corner that `origin`
  ///     names.
  public init(from origin: TransitionOrigin = .bottom, anchor: Double? = nil) {
    self.origin = origin
    self.anchor = anchor
  }

  /// Returns `content` in place in the identity phase and drawn into the opening in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      GenieFrame(origin: origin, anchor: anchor, progress: phase.isIdentity ? 1 : 0))
  }
}

struct GenieFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  let anchor: Double?
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      CellLayerShader(
        GenieKernel(origin: origin, anchor: origin.anchor(anchor), progress: sample)),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

private struct GenieKernel: CellLayerKernel {
  let origin: TransitionOrigin
  /// The position of the opening along its edge, in `0...1`.
  let anchor: Double
  let progress: Double

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    guard progress < 1 else { return source.sample(at: point) }
    let funnel = GenieFunnel(
      origin: origin, anchor: anchor, progress: progress, bounds: context.sourceBounds)
    return movedSample(at: point, in: source, coverage: funnel.coverage) { funnel.source(for: $0) }
  }
}

/// The funnel at one moment of the transition, for a view with given bounds.
///
/// A line is a row of the view when the opening is on the top or bottom edge, and a column
/// when it is on the left or right edge. Line `0` is the far edge, and the last line holds
/// the opening. The stages, their easing and the curve of the sides follow BCGenieEffect, a
/// recreation of the macOS effect.
private struct GenieFunnel {
  /// The size of the opening in columns. A row counts as two columns.
  private static let neck = 4
  /// The part of a removal in which the sides bend.
  private static let curveEnd = 0.4
  /// The part of a removal at which the view starts to slide.
  private static let slideStart = 0.3

  let bounds: CellRect
  /// Whether the lines are rows.
  let isVertical: Bool
  /// Whether line `0` is the last row or column of the bounds.
  let isReversed: Bool
  let lines: Int
  /// The number of cells in one line.
  let span: Int
  /// The cells that the opening leaves on each side of it.
  let lower: Double
  let upper: Double
  /// How far the sides have bent toward the opening, in `0...1`.
  let bend: Double
  /// The number of lines that the view has slid toward the opening.
  let shift: Int
  /// The opacity of the view. Only the last line that remains is less than opaque.
  let coverage: Double

  init(origin: TransitionOrigin, anchor: Double, progress: Double, bounds: CellRect) {
    let vector = origin.vector
    self.bounds = bounds
    isVertical = vector.y != 0
    isReversed = isVertical ? vector.y > 0 : vector.x > 0
    lines = isVertical ? bounds.size.height : bounds.size.width
    span = isVertical ? bounds.size.width : bounds.size.height
    let opening = min(span, isVertical ? Self.neck : Self.neck / 2)
    lower = anchor * Double(span - opening)
    upper = Double(span - opening) - lower

    let removal = 1 - progress
    bend = Self.ease(removal / Self.curveEnd)
    // A view that is no wider than the opening has no funnel to wait for.
    let start = Self.inset(lower) + Self.inset(upper) > 0 ? Self.slideStart : 0
    let slide = Self.ease((removal - start) / (1 - start))
    let travel = slide * Double(lines - 1)
    shift = slide >= 1 ? lines : Int((travel + 0.5).rounded(.down))
    if shift < lines - 1 {
      coverage = 1
    } else if lines == 1 {
      coverage = 1 - slide
    } else {
      // The last line fades over the half step that would carry it out of the view.
      coverage = 1 - unit((travel - (Double(lines) - 1.5)) / 0.5)
    }
  }

  /// The cell of the unmodified view that is drawn at `point`, or `nil` for a cell outside
  /// the funnel.
  func source(for point: CellPoint) -> CellPoint? {
    guard bounds.contains(point) else { return nil }
    let x = point.x - bounds.origin.x
    let y = point.y - bounds.origin.y
    let along = isVertical ? y : x
    let across = isVertical ? x : y
    let line = isReversed ? lines - 1 - along : along
    guard line >= shift else { return nil }

    let side = bend * Self.curve(lines == 1 ? 1 : Double(line) / Double(lines - 1))
    let first = Self.inset(lower * side)
    let width = span - first - Self.inset(upper * side)
    let step = across - first
    guard step >= 0, step < width else { return nil }
    // The first and last cells of the line stay. The cells between them are the nearest ones
    // to evenly spaced positions.
    let sampled =
      width > 1 ? (2 * step * (span - 1) + width - 1) / (2 * (width - 1)) : (span - 1) / 2
    let sourceLine = line - shift
    let sourceAlong = isReversed ? lines - 1 - sourceLine : sourceLine
    return isVertical
      ? CellPoint(x: bounds.origin.x + sampled, y: bounds.origin.y + sourceAlong)
      : CellPoint(x: bounds.origin.x + sourceAlong, y: bounds.origin.y + sampled)
  }

  private static func ease(_ value: Double) -> Double {
    let t = unit(value)
    return t * t * (3 - 2 * t)
  }

  /// The number of whole cells that a side has moved in. A half rounds down, so a line is
  /// never narrower than the opening.
  private static func inset(_ value: Double) -> Int { max(0, Int((value - 0.5).rounded(.up))) }

  /// How far a side has come across at a fraction of the distance along the view. Both are
  /// in `0...1`.
  ///
  /// The side is the cubic Bézier curve through (0, 0), (0, ½), (1, ½) and (1, 1), in which
  /// the first coordinate runs across the view. It leaves the far edge and reaches the
  /// opening parallel to the direction of travel.
  private static func curve(_ along: Double) -> Double {
    guard along > 0 else { return 0 }
    guard along < 1 else { return 1 }
    // The distance along is t³ − 1.5t² + 1.5t. This is its real root.
    let q = along - 0.5
    let r = (q * q / 4 + 1.0 / 64).squareRoot()
    let t = unit(0.5 + cbrt(q / 2 + r) + cbrt(q / 2 - r))
    return t * t * (3 - 2 * t)
  }
}
