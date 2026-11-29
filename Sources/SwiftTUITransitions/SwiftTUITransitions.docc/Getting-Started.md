# Animate a view with a transition

Use a wipe to show and hide a departure board.

## Add the package

1. Open the `Package.swift` file for your SwiftTUI app.
2. Add this entry to the package dependencies.

   ```swift
   .package(url: "https://github.com/SwiftTUI/swift-tui-transitions.git", from: "0.1.0")
   ```

3. Add this product to the dependencies of the target that contains the view.

   ```swift
   .product(name: "SwiftTUITransitions", package: "swift-tui-transitions")
   ```

## Show and hide the board

Add the following view to your app.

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
          .transition(.wipe(from: .left))
      }
    }
  }
}
```

Press **Show departures**. The board appears one column at a time from the left.
Press **Hide departures**. The columns disappear in reverse order.

Apply `transition` to the view inside the condition. The button stays on screen when the board disappears.
Use `withAnimation` around the value change that inserts or removes the board.

To change the direction, replace `.left` with `.bottom`. The wipe then reveals one row at a time from the bottom.
For a round opening, replace `.wipe(from: .left)` with `.iris`.

## Try the gallery

1. Open a terminal in the `swift-tui-transitions` checkout.
2. Run `swift run -c release transition-gallery`.
3. Press the Up or Down arrow key to select a transition.
4. Press Space to remove or insert the board.
