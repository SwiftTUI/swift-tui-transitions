public import SwiftTUIViews

extension Transition where Self == SlideInTransition {
  /// A transition that slides the view into place from the bottom edge of the enclosing
  /// viewport.
  public static var slideIn: Self { Self() }

  /// A transition that slides the view into place from an edge or corner of the enclosing
  /// viewport.
  ///
  /// - Parameter origin: The side or corner of the viewport at which the view starts.
  public static func slideIn(from origin: TransitionOrigin) -> Self { Self(from: origin) }
}

/// A transition that slides a view into place from the edge of the enclosing viewport.
///
/// On insertion the view starts just outside the viewport, on the side that the origin
/// names, and travels in a straight line to its final position. From a corner it travels
/// diagonally. A removal sends it back out the same way. The viewport is the nearest
/// enclosing clip region, such as a scroll view or a clipped frame, or the whole terminal.
///
/// The transition moves the drawn cells of the view and leaves its layout alone, so
/// neighboring views don't move. A cell that the view has left shows whatever lies beneath
/// it. Where the edge of the viewport cuts a wide character in half, that character isn't
/// drawn.
///
/// SwiftTUI's own `move(edge:)` transition travels only the length of the view. Use
/// `SlideInTransition` when the view should arrive from the edge of the screen or of its
/// container.
///
/// ```swift
/// if showing {
///   Drawer().transition(.slideIn(from: .right))
/// }
/// ```
public struct SlideInTransition: Transition {
  let origin: TransitionOrigin

  /// Creates a slide-in transition.
  ///
  /// - Parameter origin: The side or corner of the viewport at which the view starts. The
  ///   default is ``TransitionOrigin/bottom``.
  public init(from origin: TransitionOrigin = .bottom) {
    self.origin = origin
  }

  /// Returns `content` in place in the identity phase and outside the viewport in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(SlideInFrame(origin: origin, progress: phase.isIdentity ? 1 : 0))
  }
}

struct SlideInFrame: ViewModifier, Animatable {
  let origin: TransitionOrigin
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.distortionEffect(
      CellDistortionShader(SlideInKernel(origin: origin, progress: sample))
        .drawing(in: .viewport),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

private struct SlideInKernel: CellDistortionKernel {
  let origin: TransitionOrigin
  let progress: Double

  func sourcePosition(for destination: CellPoint, context: CellEffectContext) -> CellPoint? {
    guard progress < 1 else { return destination }
    let source = context.sourceBounds
    let viewport = context.viewport
    let vector = origin.vector
    // The distance on one axis from the final position to the starting position, which lies
    // just outside the viewport.
    func displacement(_ direction: Int, _ lower: Int, _ upper: Int) -> Int {
      let start = direction > 0 ? lower : direction < 0 ? upper : 0
      return Int((Double(start) + (0 - Double(start)) * progress).rounded())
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
