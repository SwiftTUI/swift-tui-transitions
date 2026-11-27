# SwiftTUI Transitions

View transitions for terminal UIs written with SwiftTUI.

## Use a transition

Apply these custom transitions to SwiftTUI views just as you would apply transitions in SwiftUI.

1. Apply the transition to a conditionally displayed view.
2. Mark the state change that triggers the display change as animated.

```swift
import SwiftTUI
import SwiftTUITransitions

struct ClockWipePreviewView: View {
  @State private var isVisible = false

  var body: some View {
    VStack {
      if isVisible {
        Text("What time is it?")
          .padding(1)
          .background(.gray)
          .transition(.clockWipe)
      }
      Button("Toggle departures") {
        isVisible.toggle()
      }
    }
    .animation(.easeInOut, value: isVisible)
  }
}
```

## Transitions

| Transition | On insertion | Options | Recording |
| --- | --- | --- | --- |
| `.blinds` | Slats open together, a few steps at a time. | `from:`, `size:` | |
| `.checker` | A five-by-three checkerboard of tiles grows from the tile centers in two waves. | | [▶](Media/checker-checker.gif) |
| `.clockWipe` | A sector sweeps clockwise from twelve o’clock. | | [▶](Media/clock-wipe.gif) |
| `.coalesce` | The view starts as a blank field, and its characters appear one by one. | `seed:`, `paper:` | |
| `.cornerDock` | The view docks from the lower right and settles after a one-cell overshoot. | | [▶](Media/corner-dock.gif) |
| `.crossfade` | The view blends with the content beneath it. | | [▶](Media/crossfade.gif) |
| `.crtPower` | A scanline opens across the middle, then expands vertically. | `phosphor:` | [▶](Media/crt-power.gif) |
| `.decode` | Each column resolves behind its own falling front of bright code. | `from:`, `seed:` | |
| `.dissolve` | Cells appear one by one in a scattered order. | `seed:` | |
| `.explode` | Scattered fragments converge into the view. A removal blasts it apart. | `force:`, `variance:`, `seed:` | [▶](Media/explode.gif) |
| `.flip` | The view turns to face the viewer like a card, drawn in perspective, and rocks to rest. | `from:` | |
| `.genie` | The view pours out of a small opening on one of its edges, and its curved sides straighten, like a window that leaves the macOS Dock. | `from:`, `anchor:` | |
| `.glitch` | Tinted rows snap into line as a corrupted signal settles. | `seed:` | |
| `.inkSpill` | An irregular pool spreads from the center. | `seed:` | [▶](Media/ink-spill.gif) |
| `.iris` | A round opening grows from the center of the view or from a cell. | `at:` | |
| `.marqueeTrace` | A line traces the outline, then the view fades in. | `ink:` | [▶](Media/marquee-trace.gif) |
| `.pagePeel` | A two-tone fold travels diagonally from the upper-right corner. | | [▶](Media/page-peel.gif) |
| `.paperFeed` | Four short advances feed the view upward into place. | | [▶](Media/paper-feed.gif) |
| `.scramble` | Flickering symbols and digits settle into the original text. | `seed:` | [▶](Media/scramble.gif) |
| `.serpentineWipe` | Four horizontal bands open in alternating directions. | | [▶](Media/serpentine-wipe.gif) |
| `.shade` | Each cell builds up through light, medium and dark shaded blocks. | `seed:` | |
| `.shatter` | Shards fly together like the pieces of a broken pane of glass. A removal cracks the view and scatters it. | `shards:`, `seed:` | |
| `.shockwave` | A ring bursts from the center, reveals the view inside it and ripples through the content around it. | `reach:` | |
| `.slam` | The view drops in from an edge of the enclosing viewport, and the content beneath it shakes when it lands. | `from:` | |
| `.slideIn` | The view travels in from an edge or corner of the enclosing viewport. | `from:` | |
| `.suck` | The view spreads out of a point on one of its edges, and its farthest corners arrive last, like a window that leaves the macOS Dock with the hidden Suck effect. | `from:`, `anchor:` | |
| `.typewriter` | Cells appear in reading order. | | |
| `.unfold` | The view opens from its middle row and carries its top and bottom rows on the opening edges. | | [▶](Media/unfold.gif) |
| `.warp` | Stars streak outward from the center in Braille dots, then the view opens in a white flash. | `seed:` | |
| `.wave` | A glowing, rippling front crosses the view. | `from:` | |
| `.wipe` | Rows, columns or diagonal steps appear one at a time. | `from:` | |
| `.zipper` | Interlocking teeth open along a central seam, starting at the bottom. | | [▶](Media/zipper.gif) |

**Origins.** A `from:` option takes a `TransitionOrigin`: `.top`, `.bottom`, `.left`, `.right` or one of the four corners. The transition starts there and travels to the opposite side. A corner produces a diagonal. For `.genie` the origin is the edge that holds the opening, and a corner selects the top or bottom edge with the opening at that corner. Its `anchor:` option places the opening anywhere along the edge, from `0` at the left or top end to `1` at the right or bottom end. For `.suck` the origin and the `anchor:` option name a point on the edge in the same way, and a corner is that corner of the view. For `.slam` the origin is the side of the viewport from which the view falls. For `.flip` the origin is the edge of the view that is nearest to the viewer while the view turns, and a corner selects the left or right edge.

**Seeds.** A `seed:` option selects the random pattern. The same seed always produces the same frames.

**Content beneath the view.** A cell that a transition hides shows whatever is drawn beneath the view. Crossfade and Shade also read those cells and blend with them, so they suit a view that covers other content, such as the top view of a `ZStack`. Shockwave and Slam go further and move that content while they run, as far as the edge of the enclosing viewport: Shockwave ripples it, and Slam shakes it. The content is back in place when the transition ends.

**Reduced motion.** SwiftTUI plays no transition when `accessibilityReduceMotion` is set. The view appears and disappears at once.

## Run the gallery

```sh
swift build -c release
.build/release/transition-gallery
```

The gallery lists every transition and shows the selected one on a stage. Each transition is applied, on its own, to the same departure board in front of the same station notice. The gallery fills the terminal: the stage takes the space that the other parts leave, with the board in its middle, so a transition that draws beyond the board has more room in a larger terminal.

- Press **↑** or **↓** to choose a transition, or click its name. The board on the stage leaves with the transition of its own entry, and then the board of the new selection enters with its transition. The lines that describe each entry fade out and in with its board. A board that you have removed has nothing to play out, so the new one enters at once. The list scrolls when it is longer than the page: it follows the selection, and the wheel moves it.
- Press **Space** or click the stage to remove the board, and again to insert it.
- Use the slider and the picker below the stage to set how long the next insertion or removal takes, from 0.2 to 3 seconds, and which timing curve it follows. The gallery starts at half a second and `linear`. The curves are `linear`, `easeIn`, `easeOut`, `easeInOut` and `spring`. Press **←** or **→** to adjust the control that has the focus, and **Tab** to move to the other one. You can also click a curve, and click or drag on the slider.
- Press **q** to quit.

