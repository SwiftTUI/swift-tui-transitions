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

extension Transition where Self == SlamTransition {
  /// A transition that drops the view into place from the top of the enclosing viewport, and
  /// shakes the content beneath it when it lands.
  public static var slam: Self { Self() }

  /// A transition that throws the view into place from an edge or corner of the enclosing
  /// viewport, and shakes the content beneath it when it lands.
  ///
  /// - Parameter origin: The side or corner of the viewport at which the view starts.
  public static func slam(from origin: TransitionOrigin) -> Self { Self(from: origin) }
}

/// A transition that throws a view into place and shakes the content beneath it.
///
/// An insertion has two stages. During the first half the view falls from just outside the
/// viewport, on the side that the origin names, and gathers speed until it reaches its final
/// position. During the second half the view stays where it landed, and everything drawn
/// beneath it in the viewport jolts in the direction of the fall and shudders to rest. A
/// removal plays the same frames in reverse: the content beneath the view starts to tremble,
/// and the view lifts away. The viewport is the nearest enclosing clip region, such as a
/// scroll view or a clipped frame, or the whole terminal.
///
/// The shake moves the drawn cells of the lower content and leaves its layout alone. It
/// reaches as far as the edges of the viewport, well beyond the frame of the view. A cell
/// that the lower content has left is blank until the content returns, and a view that is
/// drawn above this one doesn't move. The shake is four columns wide and two rows tall at
/// its start.
///
/// The fall accelerates on its own, so a linear animation gives the motion of a heavy
/// object.
///
/// ```swift
/// ZStack {
///   Timetable()
///   if showing {
///     Alert().transition(.slam(from: .top))
///   }
/// }
/// ```
public struct SlamTransition: Transition {
  let origin: TransitionOrigin

  /// Creates a slam transition.
  ///
  /// - Parameter origin: The side or corner of the viewport at which the view starts. The
  ///   default is ``TransitionOrigin/top``.
  public init(from origin: TransitionOrigin = .top) {
    self.origin = origin
  }

  /// Returns `content` in place over still content in the identity phase, and outside the
  /// viewport in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(SlamFrame(origin: origin, progress: phase.isIdentity ? 1 : 0))
  }
}

/// One modifier supplies the same clock to the fall of the view and to the shake of the
/// content beneath it.
struct SlamFrame: ViewModifier, Animatable {
  /// The part of an insertion at which the view lands.
  static let impact = 0.5
  /// The largest shift of the lower content, in columns and in rows.
  static let jolt = (x: 4.0, y: 2.0)

  let origin: TransitionOrigin
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// How far the view has fallen, from `0` outside the viewport to `1` in place.
  static func fall(at progress: Double) -> Double {
    let time = unit(progress / impact)
    return time * time
  }

  /// The shift of the lower content at a moment of the transition.
  ///
  /// The content starts at its largest shift, in the direction of the fall, and swings back
  /// and forth two and a half times while the swing dies away.
  static func shake(at progress: Double, origin: TransitionOrigin) -> CellPoint {
    guard progress >= impact, progress < 1 else { return .zero }
    let time = (progress - impact) / (1 - impact)
    let swing = (1 - time) * (1 - time) * cos(5 * Double.pi * time)
    let vector = origin.vector
    return CellPoint(
      x: Int((jolt.x * swing * Double(vector.x)).rounded()),
      y: Int((jolt.y * swing * Double(vector.y)).rounded()))
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    let fall = Self.fall(at: sample)
    let shake = Self.shake(at: sample, origin: origin)
    return
      content
      .distortionEffect(
        CellDistortionShader(SlamFallKernel(origin: origin, fall: fall)).drawing(in: .viewport),
        maxSampleOffset: .layerBounds, isEnabled: fall < 1
      )
      .backdropEffect(
        CellLayerShader(SlamShakeKernel(shift: shake)), in: .viewport,
        maxSampleOffset: .cells(x: Int(Self.jolt.x), y: Int(Self.jolt.y)),
        isEnabled: shake != .zero)
  }
}

/// Draws the view on its way from the edge of the viewport.
private struct SlamFallKernel: CellDistortionKernel {
  let origin: TransitionOrigin
  let fall: Double

  func sourcePosition(for destination: CellPoint, context: CellEffectContext) -> CellPoint? {
    guard fall < 1 else { return destination }
    let source = context.sourceBounds
    let viewport = context.viewport
    let vector = origin.vector
    // The distance on one axis from the final position to the starting position, which lies
    // just outside the viewport.
    func displacement(_ direction: Int, _ lower: Int, _ upper: Int) -> Int {
      let start = direction > 0 ? lower : direction < 0 ? upper : 0
      return Int((Double(start) * (1 - fall)).rounded())
    }
    return CellPoint(
      x: destination.x
        - displacement(
          vector.x, viewport.origin.x - source.maxX, viewport.maxX - source.origin.x),
      y: destination.y
        - displacement(
          vector.y, viewport.origin.y - source.maxY, viewport.maxY - source.origin.y))
  }
}

/// Moves the content beneath the view. This kernel runs on the lower paint of the viewport,
/// before the view is drawn over it.
private struct SlamShakeKernel: CellLayerKernel {
  let shift: CellPoint

  func shade(at point: CellPoint, in source: CellLayer, context: CellEffectContext) -> CellSample {
    movedSample(at: point, in: source, coverage: 1) {
      CellPoint(x: $0.x - shift.x, y: $0.y - shift.y)
    }
  }
}
