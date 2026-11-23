public import SwiftTUIViews

/// Opens a phosphor scanline across the middle, then expands it vertically.
public struct CRTPowerTransition: Transition {
  public let phosphor: Color

  public init(phosphor: Color = Color(red: 0.64, green: 1, blue: 0.78)) {
    self.phosphor = phosphor
  }

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.modifier(CRTPowerEffect(progress: p, phosphor: phosphor))
  }
}

extension Transition where Self == CRTPowerTransition {
  /// Opens a phosphor scanline across the middle, then expands it vertically.
  public static var crtPower: Self { Self() }
}

/// Reveals a clockwise sector starting at twelve o’clock.
public struct ClockWipeTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.clipShape(RevealMask(pattern: .clock, progress: p))
  }
}

extension Transition where Self == ClockWipeTransition {
  /// Reveals a clockwise sector starting at twelve o’clock.
  public static var clockWipe: Self { Self() }
}

/// Lifts a two-tone fold diagonally from the upper-right corner.
public struct PagePeelTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.modifier(PagePeelEffect(progress: p))
  }
}

extension Transition where Self == PagePeelTransition {
  /// Lifts a two-tone fold diagonally from the upper-right corner.
  public static var pagePeel: Self { Self() }
}

/// Opens interlocking teeth from a central seam, starting at the bottom.
public struct ZipperTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.clipShape(RevealMask(pattern: .zipper, progress: p))
  }
}

extension Transition where Self == ZipperTransition {
  /// Opens interlocking teeth from a central seam, starting at the bottom.
  public static var zipper: Self { Self() }
}

/// Expands a five-by-three checkerboard of tiles from their centers in two waves.
public struct CheckerBloomTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.clipShape(RevealMask(pattern: .checker, progress: p))
  }
}

extension Transition where Self == CheckerBloomTransition {
  /// Expands a five-by-three checkerboard of tiles from their centers in two waves.
  public static var checkerBloom: Self { Self() }
}

/// Sweeps across four horizontal bands in alternating directions.
public struct SerpentineWipeTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.clipShape(RevealMask(pattern: .serpentine, progress: p))
  }
}

extension Transition where Self == SerpentineWipeTransition {
  /// Sweeps across four horizontal bands in alternating directions.
  public static var serpentineWipe: Self { Self() }
}

/// Spreads a seeded, irregular ink pool from the center.
public struct InkSpillTransition: Transition {
  public let seed: UInt64

  public init(seed: UInt64 = 1) {
    self.seed = seed
  }

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.clipShape(RevealMask(pattern: .ink(seed), progress: p))
  }
}

extension Transition where Self == InkSpillTransition {
  /// Spreads a seeded, irregular ink pool from the center.
  public static var inkSpill: Self { Self() }
}

/// Traces a bright perimeter before crossfading the outline into the content.
public struct MarqueeTraceTransition: Transition {
  public let ink: Color

  public init(ink: Color = Color(red: 1, green: 0.81, blue: 0.38)) {
    self.ink = ink
  }

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.modifier(MarqueeEffect(progress: p, ink: ink))
  }
}

extension Transition where Self == MarqueeTraceTransition {
  /// Traces a bright perimeter before crossfading the outline into the content.
  public static var marqueeTrace: Self { Self() }
}

/// Advances the content upward through a clipped window in four mechanical bursts.
public struct PaperFeedTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.modifier(PaperFeedEffect(progress: p, rows: 8))
  }
}

extension Transition where Self == PaperFeedTransition {
  /// Advances the content upward through a clipped window in four mechanical bursts.
  public static var paperFeed: Self { Self() }
}

/// Docks from the lower right and settles horizontally after a one-cell overshoot.
public struct CornerDockTransition: Transition {
  public init() {}

  public func body(content: Content, phase: TransitionPhase) -> some View {
    let p: Double = phase.isIdentity ? 1 : 0
    return content.modifier(CornerDockEffect(progress: p))
  }
}

extension Transition where Self == CornerDockTransition {
  /// Docks from the lower right and settles horizontally after a one-cell overshoot.
  public static var cornerDock: Self { Self() }
}
