import SwiftTUI

@main
struct GalleryApp: App {
  nonisolated static let configuration = CommandConfiguration(
    commandName: "transition-gallery",
    abstract: "Browse ten SwiftTUI transitions. Use the arrow keys to browse and Space to play.")

  @Argument(help: "The effect to open.")
  var effect: GalleryEffect = .crtPower

  @OptionGroup(title: "SwiftTUI Options") var swiftTUIOptions: SwiftTUIOptions

  var body: some Scene {
    WindowGroup {
      GalleryScreen(initial: effect)
    }
    .exitOnKeys([KeyPress(.character("q")), KeyPress(.character("c"), modifiers: .ctrl)])
  }
}

private let gold = Color(red: 0.99, green: 0.79, blue: 0.43)
private let aqua = Color(red: 0.46, green: 0.88, blue: 0.79)
private let ivory = Color(red: 0.93, green: 0.94, blue: 0.90)
private let navy = Color(red: 0.10, green: 0.16, blue: 0.21)

struct GalleryScreen: View {
  @State private var effect: GalleryEffect
  @State private var shown = false
  @FocusState private var focused: Bool

  private let animation = Animation.linear(duration: .milliseconds(1050))
  // A GeometryReader around the conditional can skip the intermediate modifier bodies.
  @Environment(\.terminalSize) private var terminalSize
  private var width: Int { max(1, min(54, terminalSize.width - 2)) }

  init(initial: GalleryEffect) {
    _effect = State(initialValue: initial)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text("Transition gallery").foregroundStyle(aqua)
      VStack(alignment: .leading, spacing: 0) {
        Text(effect.caption.title).bold().foregroundStyle(gold)
        Text(effect.caption.description)
      }
      VStack(spacing: 0) {
        if shown {
          DepartureBoard(width: width)
            .transition(effect.transition)
        }
      }
      .frame(width: width, height: 9)
      .id(effect)
      Text("← →  Browse    Space  \(shown ? "Remove" : "Insert")    q  Quit")
    }
    .foregroundStyle(ivory)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .focusable().focused($focused).defaultFocus($focused, true)
    .task(id: effect) { withAnimation(animation) { shown = true } }
    .onKeyPress(.arrowLeft) { _ in
      browse(-1)
      return .handled
    }
    .onKeyPress(.arrowRight) { _ in
      browse(1)
      return .handled
    }
    .onKeyPress(.space) { _ in
      withAnimation(animation) { shown.toggle() }
      return .handled
    }
  }

  private func browse(_ step: Int) {
    let choices = GalleryEffect.allCases
    let index = choices.firstIndex(of: effect) ?? 0
    effect = choices[(index + step + choices.count) % choices.count]
    shown = false
  }
}

private struct DepartureBoard: View {
  let width: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("NIGHT SERVICE").bold().foregroundStyle(gold)
      Text("Northbound departures").foregroundStyle(aqua)
      Text(String(repeating: "─", count: max(0, width - 6))).foregroundStyle(aqua)
      Text("21:18   Observatory")
      Text("21:36   Botanical Gardens")
      Text("21:52   North Pier")
    }
    .padding(.horizontal, 2)
    .frame(width: width, height: 9, alignment: .leading)
    .background(navy).border(style: .rounded)
  }
}
