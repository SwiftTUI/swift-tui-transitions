public import SwiftTUIViews

extension Transition where Self == IrisTransition {
  /// A transition that reveals the view through a round opening that grows from its center.
  public static var iris: Self { Self() }

  /// A transition that reveals the view through a round opening that grows from a cell.
  ///
  /// - Parameter center: The cell at the center of the opening, in the coordinates of the
  ///   root view.
  public static func iris(at center: CellPoint) -> Self { Self(at: center) }
}

/// A transition that reveals a view through a round opening.
///
/// On insertion an opening grows from its center until it reaches the farthest corner of the
/// view. A removal closes the opening again. A hidden cell shows whatever lies beneath the
/// view. The opening looks round on screen because the transition counts each row as two
/// columns.
///
/// By default the opening is centered on the view. To open around another position, such as
/// the cell that the user clicked, pass that cell in the coordinates of the root view.
///
/// ```swift
/// if showing {
///   Preview().transition(.iris(at: clickLocation))
/// }
/// ```
public struct IrisTransition: Transition {
  let center: CellPoint?

  /// Creates an iris transition that opens around the center of the view.
  public init() {
    center = nil
  }

  /// Creates an iris transition that opens around a cell.
  ///
  /// - Parameter center: The cell at the center of the opening, in the coordinates of the
  ///   root view. The cell can lie outside the view.
  public init(at center: CellPoint) {
    self.center = center
  }

  /// Returns `content` fully revealed in the identity phase and fully hidden in the other
  /// phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(IrisFrame(center: center, progress: phase.isIdentity ? 1 : 0))
  }
}

struct IrisFrame: ViewModifier, Animatable {
  let center: CellPoint?
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.colorEffect(
      CellColorShader(IrisKernel(center: center, progress: sample)), isEnabled: sample < 1)
  }
}

private struct IrisKernel: CellColorKernel {
  let center: CellPoint?
  let progress: Double

  func shade(at point: CellPoint, paint: CellPaint, context: CellEffectContext) -> CellPaint {
    guard progress < 1 else { return paint }
    let bounds = context.sourceBounds
    let width = Double(bounds.size.width)
    let height = Double(bounds.size.height)
    let cx = center.map { Double($0.x) - Double(context.originInRoot.x) + 0.5 } ?? width / 2
    let cy = center.map { Double($0.y) - Double(context.originInRoot.y) + 0.5 } ?? height / 2
    let farX = max(cx, width - cx)
    let farY = 2 * max(cy, height - cy)
    let dx = Double(point.x) + 0.5 - cx
    let dy = 2 * (Double(point.y) + 0.5 - cy)
    let radius = (farX * farX + farY * farY) * progress * progress
    return dx * dx + dy * dy < radius ? paint : paint.hidden
  }
}
