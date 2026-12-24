# SwiftTUI Transitions

Solidly fancy drop-in view transitions for SwiftTUI apps. Made with SwiftTUI's custom transition and animation APIs to add small moments of delight to your apps.

The library uses SwiftTUI Core. The runnable gallery and its launcher integration tests
live in the separate `Gallery` package. Run `swift test --package-path Gallery --no-parallel` to test it.

## Usage

```swift
.package(url: "https://github.com/SwiftTUI/swift-tui-transitions.git", exact: "1.0.0-alpha.7")
```

[Usage guide](https://swifttui.sh/docs/transitions/documentation/swifttuitransitions/getting-started) · [API reference](https://swifttui.sh/docs/transitions/documentation/swifttuitransitions)

Add the `SwiftTUITransitions` product to your SwiftTUI target to animate views as they appear and disappear. Apply `.transition` to a conditional view and animate the state change that inserts or removes it.

```swift
import SwiftTUI
import SwiftTUITransitions

struct Departures: View {
  @State private var showingBoard = false

  var body: some View {
    VStack {
      Button(showingBoard ? "Hide departures" : "Show departures") {
        withAnimation(.easeInOut) { showingBoard.toggle() }
      }
      if showingBoard {
        Text("21:18   Observatory")
          .padding(1)
          .background(.blue)
          .transition(.clockWipe)
      }
    }
  }
}
```

Run `swift run --package-path Gallery -c release transition-gallery` from this package. Use ↑/↓ to browse and Space to remove or reinsert the departure board.

## Transitions

| Transition | Preview |
| --- | --- |
| `.blinds`<br>Parallel slats open and close in unison. | ![Horizontal slats across the departure board](Media/blinds.gif) |
| `.checker`<br>Two sets of checkerboard tiles grow from their centers in turn. | ![Checkerboard tiles revealing the board](Media/checker.gif) |
| `.clockWipe`<br>A sector sweeps clockwise from twelve o’clock. | ![A clockwise sweep revealing the board](Media/clock-wipe.gif) |
| `.coalesce`<br>Characters assemble in scattered order on the view’s blank background. | ![Letters filling in a blank departure board](Media/coalesce.gif) |
| `.cornerDock`<br>The view slides in from the lower right, overshoots by one cell and settles. | ![The board docking from a corner](Media/corner-dock.gif) |
| `.crossfade`<br>The view blends with the content beneath it. | ![The board fading into the station notice and back](Media/crossfade.gif) |
| `.crtPower`<br>A bright scanline stretches across the middle, then expands vertically. | ![The departure board opening from a CRT scanline](Media/crt-power.gif) |
| `.decode`<br>A falling front of bright code resolves each column into its final text. | ![Columns of code resolving into departures](Media/decode.gif) |
| `.dissolve`<br>Scattered cells appear or disappear individually, exposing the layer underneath. | ![The station notice showing through gaps in the board](Media/dissolve.gif) |
| `.explode`<br>The view bursts into fragments on removal. The fragments converge on insertion. | ![The board bursting apart and reassembling](Media/explode.gif) |
| `.flip`<br>The view pivots in perspective like a card and rocks to rest. | ![The departure board turning edge-on and back](Media/flip.gif) |
| `.genie`<br>The view’s sides curve into a funnel as it slides through a narrow opening. | ![The board flowing through a funnel at its bottom edge](Media/genie.gif) |
| `.glitch`<br>Rows shift sideways and change color before snapping back into alignment. | ![Tinted rows of departures slipping out of alignment](Media/glitch.gif) |
| `.inkSpill`<br>An irregular pool spreads from the center to reveal the view. | ![The departure board spreading like a blot of ink](Media/ink-spill.gif) |
| `.iris`<br>A circular opening grows or shrinks around a point. | ![A circular opening in the middle of the board](Media/iris.gif) |
| `.marqueeTrace`<br>A line traces the border, then the view fades in. | ![A gold line tracing the departure board](Media/marquee-trace.gif) |
| `.pagePeel`<br>A two-tone fold travels diagonally from the upper-right corner. | ![A corner of the departure board peeling back](Media/page-peel-preview.gif) |
| `.paperFeed`<br>Four short upward advances feed the view into place. | ![The board advancing like paper in a printer](Media/paper-feed.gif) |
| `.scramble`<br>Flickering symbols and digits settle into legible text. | ![Scrambled symbols resolving into station names](Media/scramble.gif) |
| `.serpentineWipe`<br>Four horizontal bands sweep in alternating directions. | ![Alternating bands wiping across the board](Media/serpentine-wipe.gif) |
| `.shade`<br>Each cell passes through light, medium and dark shaded blocks. | ![Shaded blocks resolving into the departure board](Media/shade.gif) |
| `.shatter`<br>The view breaks into glass-like shards that fly apart and reassemble. | ![Shards of the departure board scattering](Media/shatter.gif) |
| `.shockwave`<br>An expanding ring reveals the view and ripples the content around it. | ![A shockwave passing through the station notice](Media/shockwave.gif) |
| `.slam`<br>The view drops in from the edge of the viewport and shakes the backdrop on impact. | ![The station notice shaking as the board lands](Media/slam.gif) |
| `.slideIn`<br>The view slides into place from an edge or corner of the viewport. | ![The departure board sliding up from below](Media/slide-in.gif) |
| `.suck`<br>Cells flow toward a single point on an edge, with the farthest corners disappearing last. | ![The board contracting into a point on its bottom edge](Media/suck.gif) |
| `.typewriter`<br>Cells appear one at a time in reading order. | ![Departure rows appearing from left to right](Media/typewriter.gif) |
| `.unfold`<br>The top and bottom edges move apart from the middle row. | ![The departure board unfolding vertically](Media/unfold.gif) |
| `.warp`<br>Stars streak outward from the center before the view opens in a flash. | ![Star trails and a flash revealing the board](Media/warp.gif) |
| `.wave`<br>A glowing, rippling front travels across the view. | ![A luminous wave rising across the board](Media/wave.gif) |
| `.wipe`<br>Rows, columns or diagonal steps appear in order from the chosen edge or corner. | ![Rows sweeping upward across the board](Media/wipe.gif) |
| `.zipper`<br>Interlocking teeth open along a central seam, starting at the bottom. | ![A toothed seam opening up the middle of the board](Media/zipper.gif) |
