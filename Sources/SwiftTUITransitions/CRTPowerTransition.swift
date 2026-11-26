public import SwiftTUIViews

extension Transition where Self == CRTPowerTransition {
  /// A transition that switches the view on and off like a cathode-ray tube, with a pale
  /// green scanline.
  public static var crtPower: Self { Self() }

  /// A transition that switches the view on and off like a cathode-ray tube.
  ///
  /// - Parameter phosphor: The color of the scanline.
  public static func crtPower(phosphor: Color) -> Self { Self(phosphor: phosphor) }
}

/// A transition that switches a view on and off like a cathode-ray tube.
///
/// On insertion a scanline grows from the center of the view to its full width. The line then
/// fades while the view opens above and below it. A removal plays the same frames in reverse:
/// the view closes to a line, and the line shrinks to nothing.
///
/// ```swift
/// if showing {
///   StatusPanel().transition(.crtPower(phosphor: .green))
/// }
/// ```
public struct CRTPowerTransition: Transition {
  let phosphor: Color

  /// Creates a CRT power transition.
  ///
  /// - Parameter phosphor: The color of the scanline. The default is a pale green.
  public init(phosphor: Color = Color(red: 0.64, green: 1, blue: 0.78)) {
    self.phosphor = phosphor
  }

  /// Returns `content` closed to nothing in every phase except the identity phase, with the
  /// scanline drawn over it.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(CRTPowerFrame(progress: phase.isIdentity ? 1 : 0, phosphor: phosphor))
  }
}

/// One modifier supplies the same clock to the content and to the scanline. That keeps the two
/// stages in step during a retained removal too.
private struct CRTPowerFrame: ViewModifier, Animatable {
  var progress: Double
  let phosphor: Color

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let p = unit(progress)
    return content.clipShape(ScanWindow(progress: p))
      .overlay {
        Scanline(widthFraction: unit(p / 0.35)).fill(phosphor)
          .frame(height: 1)
          .opacity(1 - unit((p - 0.35) / 0.24))
          .allowsHitTesting(false).accessibilityHidden()
      }
  }
}

/// A band around the middle row. It starts to open when the scanline reaches its full width.
private struct ScanWindow: Shape, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: Rect) -> Path {
    let p = unit(progress)
    if p == 1 { return Path(rect) }
    let height = unit((p - 0.35) / 0.65)
    return height == 0 ? Path() : Path(rect.region(0, (1 - height) / 2, 1, height))
  }
}

private struct Scanline: Shape {
  var widthFraction: Double

  func path(in rect: Rect) -> Path {
    widthFraction > 0 ? Path(rect.region((1 - widthFraction) / 2, 0, widthFraction, 1)) : Path()
  }
}
