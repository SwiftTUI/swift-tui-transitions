import SwiftTUI
import SwiftTUITransitions

/// The transitions that the gallery shows: one entry for each transition type in the library,
/// in alphabetical order. Every entry uses the default form of its transition.
enum GalleryTransition: String, CaseIterable, Sendable, ExpressibleByArgument {
  case blinds
  case checker = "checker"
  case clockWipe = "clock-wipe"
  case coalesce
  case cornerDock = "corner-dock"
  case crossfade
  case crtPower = "crt-power"
  case decode
  case dissolve
  case explode
  case flip
  case genie
  case glitch
  case inkSpill = "ink-spill"
  case iris
  case marqueeTrace = "marquee-trace"
  case pagePeel = "page-peel"
  case paperFeed = "paper-feed"
  case scramble
  case serpentineWipe = "serpentine-wipe"
  case shade
  case shatter
  case shockwave
  case slam
  case slideIn = "slide-in"
  case suck
  case typewriter
  case unfold
  case warp
  case wave
  case wipe
  case zipper

  /// The name shown in the list and above the stage.
  var title: String {
    switch self {
    case .blinds: "Blinds"
    case .checker: "Checker"
    case .clockWipe: "Clock wipe"
    case .coalesce: "Coalesce"
    case .cornerDock: "Corner dock"
    case .crossfade: "Crossfade"
    case .crtPower: "CRT power"
    case .decode: "Decode"
    case .dissolve: "Dissolve"
    case .explode: "Explode"
    case .flip: "Flip"
    case .genie: "Genie"
    case .glitch: "Glitch"
    case .inkSpill: "Ink spill"
    case .iris: "Iris"
    case .marqueeTrace: "Marquee trace"
    case .pagePeel: "Page peel"
    case .paperFeed: "Paper feed"
    case .scramble: "Scramble"
    case .serpentineWipe: "Serpentine wipe"
    case .shade: "Shade"
    case .shatter: "Shatter"
    case .shockwave: "Shockwave"
    case .slam: "Slam"
    case .slideIn: "Slide in"
    case .suck: "Suck"
    case .typewriter: "Typewriter"
    case .unfold: "Unfold"
    case .warp: "Warp"
    case .wave: "Wave"
    case .wipe: "Wipe"
    case .zipper: "Zipper"
    }
  }

  /// One line that says what an insertion looks like.
  var summary: String {
    switch self {
    case .blinds: "Slats open together, three rows at a time."
    case .checker: "Two sets of tiles grow from their centers in turn."
    case .clockWipe: "A sector sweeps clockwise from twelve o’clock."
    case .coalesce: "Characters appear one by one on a blank field."
    case .cornerDock: "The view docks from the lower right and settles."
    case .crossfade: "The view blends with the content beneath it."
    case .crtPower: "A scanline opens from the center, then expands."
    case .decode: "Columns of bright code fall and resolve."
    case .dissolve: "Cells appear one by one in a scattered order."
    case .explode: "Scattered fragments converge into the view."
    case .flip: "The view turns to face you like a card and rocks."
    case .genie: "The view pours out of a funnel on its bottom edge."
    case .glitch: "Tinted rows snap into line as a signal settles."
    case .inkSpill: "An irregular pool spreads from the center."
    case .iris: "A round opening grows from the center."
    case .marqueeTrace: "A line traces the outline, then the view fades in."
    case .pagePeel: "A fold travels from the upper-right corner."
    case .paperFeed: "Four short advances feed the view into place."
    case .scramble: "Flickering symbols settle into the text."
    case .serpentineWipe: "Four bands open in alternating directions."
    case .shade: "Each cell builds up through shaded blocks."
    case .shatter: "Shards of the view fly together like broken glass."
    case .shockwave: "A ring bursts from the center and ripples outward."
    case .slam: "The view drops in, and the notice shakes."
    case .slideIn: "The view travels in from the bottom of the stage."
    case .suck: "The view spreads out of a point on its bottom edge."
    case .typewriter: "Cells appear in reading order."
    case .unfold: "The view opens from its middle row."
    case .warp: "Stars streak outward, then the view flashes in."
    case .wave: "A glowing, rippling front rises through the view."
    case .wipe: "Rows appear one at a time from the bottom."
    case .zipper: "Interlocking teeth open along a central seam."
    }
  }

  /// The source that applies this transition, as shown above the stage. Each case is named
  /// after the shortcut of its transition.
  var code: String { ".transition(.\(self))" }

  /// The transition itself, in the form that ``code`` shows.
  @MainActor var transition: AnyTransition {
    switch self {
    case .blinds: AnyTransition(.blinds)
    case .checker: AnyTransition(.checker)
    case .clockWipe: AnyTransition(.clockWipe)
    case .coalesce: AnyTransition(.coalesce)
    case .cornerDock: AnyTransition(.cornerDock)
    case .crossfade: AnyTransition(.crossfade)
    case .crtPower: AnyTransition(.crtPower)
    case .decode: AnyTransition(.decode)
    case .dissolve: AnyTransition(.dissolve)
    case .explode: AnyTransition(.explode)
    case .flip: AnyTransition(.flip)
    case .genie: AnyTransition(.genie)
    case .glitch: AnyTransition(.glitch)
    case .inkSpill: AnyTransition(.inkSpill)
    case .iris: AnyTransition(.iris)
    case .marqueeTrace: AnyTransition(.marqueeTrace)
    case .pagePeel: AnyTransition(.pagePeel)
    case .paperFeed: AnyTransition(.paperFeed)
    case .scramble: AnyTransition(.scramble)
    case .serpentineWipe: AnyTransition(.serpentineWipe)
    case .shade: AnyTransition(.shade)
    case .shatter: AnyTransition(.shatter)
    case .shockwave: AnyTransition(.shockwave)
    case .slam: AnyTransition(.slam)
    case .slideIn: AnyTransition(.slideIn)
    case .suck: AnyTransition(.suck)
    case .typewriter: AnyTransition(.typewriter)
    case .unfold: AnyTransition(.unfold)
    case .warp: AnyTransition(.warp)
    case .wave: AnyTransition(.wave)
    case .wipe: AnyTransition(.wipe)
    case .zipper: AnyTransition(.zipper)
    }
  }
}
