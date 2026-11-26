import SwiftTUI

private let gold = Color(red: 0.99, green: 0.79, blue: 0.43)
private let aqua = Color(red: 0.46, green: 0.88, blue: 0.79)
private let ivory = Color(red: 0.93, green: 0.94, blue: 0.90)
private let slate = Color(red: 0.55, green: 0.60, blue: 0.63)
private let navy = Color(red: 0.10, green: 0.16, blue: 0.21)
private let plum = Color(red: 0.17, green: 0.08, blue: 0.16)

/// The gallery: a list of every transition and a stage that shows the selected one.
///
/// Every transition is shown the same way. The stage holds a station notice, and the
/// transition is applied to a departure board in front of it. Space or a click on the stage
/// removes the board and inserts it again.
struct GalleryScreen: View {
  /// The size of the stage around the board, and of the board itself.
  static let stageHeight = 13
  static let boardHeight = 9
  static let boardMargin = 4

  @State private var selection: GalleryTransition
  @State private var shown = false
  @FocusState private var focused: Bool
  @Environment(\.terminalSize) private var terminalSize

  private let animation: Animation
  private let listWidth = 19

  /// - Parameters:
  ///   - initial: The transition that is selected at first.
  ///   - duration: How long each insertion and removal takes.
  init(initial: GalleryTransition, duration: Duration = .milliseconds(1050)) {
    _selection = State(initialValue: initial)
    animation = .linear(duration: duration)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      HStack(spacing: 0) {
        Text("Transition gallery").bold().foregroundStyle(aqua)
        Spacer(minLength: 2)
        Text("\(index + 1) of \(GalleryTransition.allCases.count)").foregroundStyle(slate)
      }
      .frame(width: contentWidth)
      HStack(alignment: .top, spacing: 2) {
        if showsList { list }
        VStack(alignment: .leading, spacing: 1) {
          VStack(alignment: .leading, spacing: 0) {
            Text(selection.title).bold().foregroundStyle(gold)
            Text(selection.summary).lineLimit(1)
          }
          Text(selection.code).foregroundStyle(aqua)
          stage
        }
        .frame(width: stageWidth, alignment: .leading)
      }
      Text("↑ ↓  Browse    Space or click  \(shown ? "Remove" : "Insert")    q  Quit")
        .foregroundStyle(slate)
    }
    .foregroundStyle(ivory)
    .padding(.horizontal, 1)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .focusable().focused($focused).defaultFocus($focused, true)
    .onKeyPress { key in
      switch key.key {
      case .arrowUp, .arrowLeft: browse(-1)
      case .arrowDown, .arrowRight: browse(1)
      case .space: toggle()
      default: return .ignored
      }
      return .handled
    }
  }

  // MARK: Layout

  private var index: Int { GalleryTransition.allCases.firstIndex(of: selection) ?? 0 }

  /// The list is left out of a terminal that is too narrow for it and a readable board.
  private var showsList: Bool { terminalSize.width >= 64 }

  private var stageWidth: Int {
    max(16, min(62, terminalSize.width - 2 - (showsList ? listWidth + 2 : 0)))
  }

  private var contentWidth: Int { stageWidth + (showsList ? listWidth + 2 : 0) }

  /// The rows of the list that fit, scrolled so that the selection stays in view.
  private var listedTransitions: ArraySlice<GalleryTransition> {
    let all = GalleryTransition.allCases
    let count = min(all.count, max(3, terminalSize.height - 4))
    let start = min(max(0, index - count / 2), all.count - count)
    return all[start..<(start + count)]
  }

  // MARK: Parts

  /// The list is three text views, not one view for each row. The whole screen is laid out
  /// again on every frame of a transition, and a row of its own costs more than a line of text.
  private var list: some View {
    let rows = listedTransitions
    let before = rows.prefix { $0 != selection }
    let after = rows.drop { $0 != selection }.dropFirst()
    return VStack(alignment: .leading, spacing: 0) {
      if !before.isEmpty { Text(before.map { "  " + $0.title }.joined(separator: "\n")) }
      Text("▸ " + selection.title).bold().foregroundStyle(navy)
        .frame(width: listWidth, alignment: .leading)
        .background(gold)
      if !after.isEmpty { Text(after.map { "  " + $0.title }.joined(separator: "\n")) }
    }
    .frame(width: listWidth, alignment: .leading)
    .gesture(
      SpatialTapGesture().onEnded { tap in
        let row = rows.startIndex + Int(tap.location.y)
        if rows.indices.contains(row) { select(rows[row]) }
      })
  }

  private var stage: some View {
    ZStack {
      StationNotice(width: stageWidth, height: Self.stageHeight)
      if shown {
        DepartureBoard(width: stageWidth - 2 * Self.boardMargin, height: Self.boardHeight)
          .transition(selection.transition)
      }
    }
    .frame(width: stageWidth, height: Self.stageHeight)
    .clipped()
    .onTapGesture { toggle() }
    // Each selection gets a new stage, which plays the insertion as soon as it appears.
    .onAppear { withAnimation(animation) { shown = true } }
    .id(selection)
  }

  // MARK: Actions

  private func toggle() {
    withAnimation(animation) { shown.toggle() }
  }

  private func browse(_ step: Int) {
    let all = GalleryTransition.allCases
    select(all[(index + step + all.count) % all.count])
  }

  private func select(_ entry: GalleryTransition) {
    guard entry != selection else { return }
    shown = false
    selection = entry
  }
}

/// The view that every transition inserts and removes.
struct DepartureBoard: View {
  let width: Int
  let height: Int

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
    .frame(width: width, height: height, alignment: .leading)
    .background(navy).border(style: .rounded)
  }
}

/// The content behind the board. It fills the stage, so a transition that exposes or blends
/// with the content beneath the board has the same thing to show in every entry.
struct StationNotice: View {
  let width: Int
  let height: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text("STATION NOTICE").bold().foregroundStyle(aqua)
      Text("Southbound platform closed").foregroundStyle(gold)
      Text("Use the footbridge to platform 2")
      Text("Next service at 21:10").foregroundStyle(slate)
    }
    .padding(.horizontal, GalleryScreen.boardMargin + 3)
    .frame(width: width, height: height, alignment: .leading)
    .background(plum)
  }
}
