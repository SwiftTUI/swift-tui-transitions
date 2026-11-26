public import SwiftTUIViews

extension Transition where Self == UnfoldTransition {
  /// A transition that opens the view from its middle row, carrying its top and bottom rows
  /// on the opening edges.
  public static var unfold: Self { Self() }
}

/// A transition that opens a view from its middle row.
///
/// On insertion the view starts as a single row at its vertical center and grows upward and
/// downward to its full height. The first and last rows of the view are drawn on the two
/// moving edges throughout. A bordered view therefore keeps a complete frame while it opens,
/// and its interior rows appear in place between the edges. A removal closes the view back to
/// its middle row.
///
/// The cells outside the open band show whatever lies beneath the view.
///
/// ```swift
/// if showing {
///   Dialog().border(style: .rounded).transition(.unfold)
/// }
/// ```
public struct UnfoldTransition: Transition {
  /// Creates an unfold transition.
  public init() {}

  /// Returns `content` at its full height in the identity phase and closed in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(UnfoldFrame(progress: phase.isIdentity ? 1 : 0))
  }
}

struct UnfoldFrame: ViewModifier, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.distortionEffect(
      CellDistortionShader(UnfoldKernel(progress: sample)).drawing(in: .source),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

private struct UnfoldKernel: CellDistortionKernel {
  let progress: Double

  func sourcePosition(for destination: CellPoint, context: CellEffectContext) -> CellPoint? {
    guard progress < 1 else { return destination }
    let source = context.sourceBounds
    let height = source.size.height
    guard height > 0, progress > 0 else { return nil }
    let band = min(height, 1 + Int(Double(height - 1) * progress))
    let top = source.origin.y + (height - band) / 2
    let bottom = top + band - 1
    guard (top...bottom).contains(destination.y) else { return nil }
    if band > 1 {
      if destination.y == top { return CellPoint(x: destination.x, y: source.origin.y) }
      if destination.y == bottom { return CellPoint(x: destination.x, y: source.maxY - 1) }
    }
    return destination
  }
}
