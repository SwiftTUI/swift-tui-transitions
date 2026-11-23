import SwiftTUI
import SwiftTUITransitions

enum GalleryEffect: String, CaseIterable, ExpressibleByArgument {
  case crtPower = "crt-power"
  case clockWipe = "clock-wipe"
  case pagePeel = "page-peel"
  case zipper
  case checkerBloom = "checker-bloom"
  case serpentineWipe = "serpentine-wipe"
  case inkSpill = "ink-spill"
  case marqueeTrace = "marquee-trace"
  case paperFeed = "paper-feed"
  case cornerDock = "corner-dock"

  var caption: (title: String, description: String) {
    switch self {
    case .crtPower: ("CRT power", "A scanline opens from the center.")
    case .clockWipe: ("Clock wipe", "A clockwise sweep from twelve o’clock.")
    case .pagePeel: ("Page peel", "A folded corner travels down the page.")
    case .zipper: ("Zipper", "Alternating teeth open from the bottom seam.")
    case .checkerBloom: ("Checker bloom", "Two sets of tiles bloom out of phase.")
    case .serpentineWipe: ("Serpentine wipe", "Four bands sweep back and forth.")
    case .inkSpill: ("Ink spill", "A pool of ink spreads in uneven lobes.")
    case .marqueeTrace: ("Marquee trace", "An outline traces the edge before the panel lights up.")
    case .paperFeed: ("Paper feed", "Four short advances feed the panel into place.")
    case .cornerDock: ("Corner dock", "A diagonal arrival settles with a one-cell rebound.")
    }
  }

  @MainActor var transition: AnyTransition {
    switch self {
    case .crtPower: AnyTransition(.crtPower)
    case .clockWipe: AnyTransition(.clockWipe)
    case .pagePeel: AnyTransition(.pagePeel)
    case .zipper: AnyTransition(.zipper)
    case .checkerBloom: AnyTransition(.checkerBloom)
    case .serpentineWipe: AnyTransition(.serpentineWipe)
    case .inkSpill: AnyTransition(.inkSpill)
    case .marqueeTrace: AnyTransition(.marqueeTrace)
    case .paperFeed: AnyTransition(.paperFeed)
    case .cornerDock: AnyTransition(.cornerDock)
    }
  }
}
