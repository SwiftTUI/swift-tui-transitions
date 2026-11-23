# SwiftTUI Transitions

Ten insertion and removal effects for SwiftTUI views. Each one works with `.transition(_:)` and the animation you choose. The package uses Swift 6.4 and the public SwiftTUI API introduced in 0.24.0.

## Run the gallery

```sh
swift run transition-gallery
```

Use **←** and **→** to browse. Each selection plays its entrance. Press **Space** to remove or insert the panel and **q** to quit. To open one directly, run `swift run transition-gallery page-peel`. The `--help` output lists all ten names.

![Page peel opening and closing the departure board in the terminal gallery](Media/page-peel.gif)

| Transition | On insertion | Terminal recording |
| --- | --- | --- |
| `.crtPower` | Opens a phosphor scanline across the middle, then expands it vertically. | [▶ CRT power](Media/crt-power.gif) |
| `.clockWipe` | Reveals a clockwise sector starting at twelve o’clock. | [▶ Clock wipe](Media/clock-wipe.gif) |
| `.pagePeel` | Lifts a two-tone fold diagonally from the upper-right corner. | [▶ Page peel](Media/page-peel.gif) |
| `.zipper` | Opens interlocking teeth from a central seam, starting at the bottom. | [▶ Zipper](Media/zipper.gif) |
| `.checkerBloom` | Expands a five-by-three checkerboard of tiles from their centers in two waves. | [▶ Checker bloom](Media/checker-bloom.gif) |
| `.serpentineWipe` | Sweeps across four horizontal bands in alternating directions. | [▶ Serpentine wipe](Media/serpentine-wipe.gif) |
| `.inkSpill` | Spreads a seeded, irregular ink pool from the center. | [▶ Ink spill](Media/ink-spill.gif) |
| `.marqueeTrace` | Traces a bright perimeter before crossfading the outline into the content. | [▶ Marquee trace](Media/marquee-trace.gif) |
| `.paperFeed` | Advances the content upward through a clipped window in four mechanical bursts. | [▶ Paper feed](Media/paper-feed.gif) |
| `.cornerDock` | Docks from the lower right and settles horizontally after a one-cell overshoot. | [▶ Corner dock](Media/corner-dock.gif) |

## Use a transition

Import `SwiftTUITransitions` alongside `SwiftTUI`. Apply the transition to the view inside a conditional, then animate the state change.

```swift
import SwiftTUI
import SwiftTUITransitions

struct ClockPreview: View {
  @State private var showing = false

  var body: some View {
    VStack {
      Button("Toggle departures") {
        withAnimation(.linear(duration: .milliseconds(700))) {
          showing.toggle()
        }
      }
      if showing {
        Text("Northbound departures").transition(.clockWipe)
      }
    }
  }
}
```

Use `InkSpillTransition(seed: 7)` to choose a repeatable contour, `CRTPowerTransition(phosphor: .green)` to tint the scanline, or `MarqueeTraceTransition(ink: .yellow)` to color the perimeter. A shape reveal scales to the view’s bounds. Paper feed travels eight rows and corner dock travels seven columns and four rows. Both clip their motion to the panel.

Run `swift test` to check these effects on a rendered panel at fixed instants during insertion and removal.
