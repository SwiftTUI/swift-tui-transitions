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

extension Transition where Self == ClockWipeTransition {
  /// A transition that reveals the view through a sector that sweeps clockwise from twelve
  /// o’clock.
  public static var clockWipe: Self { Self() }
}

/// A transition that reveals a view through a sector that sweeps clockwise.
///
/// On insertion the sector starts as a line from the center of the view to the middle of its
/// top edge. Its hand then turns clockwise through a full circle. A removal turns the hand
/// back counterclockwise until the view is hidden.
///
/// ```swift
/// if showing {
///   Text("Northbound departures").transition(.clockWipe)
/// }
/// ```
public struct ClockWipeTransition: Transition {
  /// Creates a clock wipe transition.
  public init() {}

  /// Returns `content` clipped to a full circle in the identity phase and to an empty sector
  /// in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.clipShape(ClockSector(progress: phase.isIdentity ? 1 : 0))
  }
}

private struct ClockSector: Shape, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 0 { return Path() }
    if p == 1 { return Path(rect) }
    let angle = 2 * Double.pi * p
    let dx = sin(angle)
    let dy = -cos(angle)
    let radius = 0.5 / max(abs(dx), abs(dy))
    var points = [(0.5, 0.5), (0.5, 0.0)]
    let corners = [(1.0, 0.0), (1.0, 1.0), (0.0, 1.0), (0.0, 0.0)]
    for (index, corner) in corners.enumerated() where p > Double(2 * index + 1) / 8 {
      points.append(corner)
    }
    points.append((0.5 + radius * dx, 0.5 + radius * dy))
    return rect.polygon(points)
  }
}
