import SwiftTUI

@main
struct GalleryApp: App, SwiftTUICommand {
  nonisolated static let configuration = CommandConfiguration(
    commandName: "transition-gallery",
    abstract: "Browse the transitions in SwiftTUITransitions.",
    discussion: """
      Use the arrow keys to choose a transition. Press Space or click the stage to remove \
      the view and to insert it again.
      """)

  @Argument(help: "The transition to open first.")
  var transition: GalleryTransition = .allCases[0]

  @OptionGroup(title: "SwiftTUI Options") var swiftTUIOptions: SwiftTUIOptions

  var body: some Scene {
    WindowGroup {
      GalleryScreen(initial: transition)
    }
    .exitOnKeys([KeyPress(.character("q")), KeyPress(.character("c"), modifiers: .ctrl)])
  }
}
