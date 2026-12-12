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

extension Transition where Self == WarpTransition {
  /// A transition that streaks stars outward from the center of the view, like a jump to
  /// light speed, and brings the view in behind a flash.
  public static var warp: Self { Self() }

  /// A transition that streaks stars outward from the center of the view, like a jump to
  /// light speed, and brings the view in behind a flash.
  ///
  /// - Parameter seed: A value that selects the direction and the timing of each streak.
  public static func warp(seed: UInt32) -> Self { Self(seed: seed) }
}

/// A transition that brings a view in behind streaking stars and a flash.
///
/// On insertion thin streaks of light leave the center of the view in every direction. They
/// gather speed and grow longer as they go, and more of them follow. A third of the way
/// through, the view opens from its center in a white flash and pushes the streaks out
/// before it. The flash then cools, and the cells of the view take their own colors. A
/// removal plays the same frames in reverse: the view heats to white and closes, and the
/// streaks fall back into the center.
///
/// The streaks are finer than a cell. The transition draws them with Braille dots, eight to
/// a cell, in pale colors that change with their direction. They are drawn only inside the
/// frame of the view, over whatever lies beneath it, so the view never draws over its
/// neighbors. A cell of the view that has not yet opened shows whatever lies beneath the
/// view.
///
/// ```swift
/// if showing {
///   Arrivals().transition(.warp(seed: 7))
/// }
/// ```
public struct WarpTransition: Transition {
  let seed: UInt32

  /// Creates a warp transition.
  ///
  /// - Parameter seed: A value that selects the direction and the timing of each streak.
  ///   The same seed always produces the same frames. The default is `0`.
  public init(seed: UInt32 = 0) {
    self.seed = seed
  }

  /// Returns `content` unchanged in the identity phase and hidden in the other phases, with
  /// the streaks drawn over it.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(WarpFrame(seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

/// One modifier supplies the same clock to the view and to the streaks. That keeps the edge
/// of the opening and the tails of the streaks together.
struct WarpFrame: ViewModifier, Animatable {
  private static let ice = Color(red: 0.62, green: 0.84, blue: 1)
  private static let white = Color(red: 1, green: 1, blue: 1)
  private static let violet = Color(red: 0.80, green: 0.72, blue: 1)

  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// How far the view has opened, as a fraction of the distance from its center to a corner.
  nonisolated static func opening(at progress: Double) -> Double {
    unit((progress - 0.32) / 0.3)
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return
      content
      .colorEffect(CellColorShader(WarpArrivalKernel(progress: sample)), isEnabled: sample < 1)
      .overlay {
        Canvas(WarpStreaks(seed: seed, progress: sample))
          .foregroundStyle(
            AngularGradient(
              colors: [
                Self.ice, Self.white, Self.violet, Self.white, Self.ice, Self.white, Self.violet,
                Self.white, Self.ice,
              ], center: .center)
          )
          .opacity(1 - unit((sample - 0.7) / 0.25))
          .allowsHitTesting(false).accessibilityHidden()
      }
  }
}

/// Opens the view from its center and tints the open cells with the flash.
private struct WarpArrivalKernel: CellColorKernel {
  private static let flash = Color(red: 0.9, green: 0.96, blue: 1)
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let opening = WarpFrame.opening(at: progress)
    let bounds = context.sourceBounds
    let aspect = context.cellPixelMetrics.aspectRatio
    let halfWidth = Double(bounds.size.width) / 2
    let halfHeight = aspect * Double(bounds.size.height) / 2
    let x = Double(point.x - bounds.origin.x) + 0.5 - halfWidth
    let y = aspect * (Double(point.y - bounds.origin.y) + 0.5) - halfHeight
    let corner = halfWidth * halfWidth + halfHeight * halfHeight
    guard opening > 0, x * x + y * y < corner * opening * opening else { return paint.hidden }

    // The flash is hottest when the view starts to open, and it cools faster at first.
    let heat = 1 - unit((progress - 0.4) / 0.6)
    let colors = context.resolvedColors(for: paint)
    var changed = paint
    changed.foreground = .color(mix(colors.foreground, Self.flash, amount: heat * heat))
    changed.background = .color(mix(colors.background, Self.flash, amount: 0.9 * heat * heat))
    return changed
  }
}

/// The streaks at one moment of the transition.
///
/// A streak is a line along a ray from the center of the canvas. Its head leaves the center
/// at the time of its birth and gathers speed, and its tail follows a little later, so a
/// faster streak is a longer one. Distances are in columns, and a row counts as two.
private struct WarpStreaks: CanvasDrawing, Equatable {
  /// The height of a row in columns.
  private static let aspect = 2.0
  /// The time that the head of a streak of average pace takes to reach a corner.
  private static let crossing = 0.28
  /// The distance from the center of a cell to its corner, rounded up.
  private static let clearance = 1.2

  let seed: UInt32
  let progress: Double

  func draw(into context: inout CanvasContext) {
    guard progress > 0, progress < 1 else { return }
    let centerX = Double(context.size.width) / 2
    let centerY = Double(context.size.height) / 2
    let corner = (centerX * centerX + Self.aspect * Self.aspect * centerY * centerY).squareRoot()
    guard corner > 0 else { return }
    // The open part of the view pushes the tails of the streaks outward. A tail stays a
    // cell away from it, so that no dot is drawn over a cell that has opened.
    let opening = WarpFrame.opening(at: progress)
    let opened = opening > 0 ? corner * opening + Self.clearance : 0
    let length = 0.07 + 0.1 * progress
    let count = min(240, max(32, 2 * (context.size.width + 2 * context.size.height)))
    for index in 0..<UInt32(count) {
      let angle = 2 * Double.pi * Double(SplitMix32.fraction(seed: seed, index: 3 &* index))
      let birth = 0.45 * Double(SplitMix32.fraction(seed: seed, index: 3 &* index &+ 1))
      let pace = 0.9 + 0.6 * Double(SplitMix32.fraction(seed: seed, index: 3 &* index &+ 2))
      let age = (progress - birth) * pace
      guard age > 0 else { continue }
      func reached(_ time: Double) -> Double {
        let fraction = max(0, time) / Self.crossing
        return corner * fraction * fraction
      }
      let head = min(reached(age), corner)
      let tail = max(reached(age - length), opened)
      guard tail < head else { continue }
      let x = cos(angle)
      let y = sin(angle) / Self.aspect
      context.line(
        from: Point(x: centerX + x * tail, y: centerY + y * tail),
        to: Point(x: centerX + x * head, y: centerY + y * head))
    }
  }
}
