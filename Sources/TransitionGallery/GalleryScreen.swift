import SwiftTUI

private let gold = Color(red: 0.99, green: 0.79, blue: 0.43)
private let aqua = Color(red: 0.46, green: 0.88, blue: 0.79)
private let ivory = Color(red: 0.93, green: 0.94, blue: 0.90)
private let slate = Color(red: 0.55, green: 0.60, blue: 0.63)
private let navy = Color(red: 0.10, green: 0.16, blue: 0.21)
private let plum = Color(red: 0.17, green: 0.08, blue: 0.16)

/// The timing curves that the gallery offers. Each case is named after the shortcut of its
/// animation, which is also its label in the picker.
enum GalleryCurve: String, CaseIterable, Sendable {
  case linear, easeIn, easeOut, easeInOut, spring

  /// The animation that follows this curve for a duration.
  func animation(duration: Duration) -> Animation {
    switch self {
    case .linear: .linear(duration: duration)
    case .easeIn: .easeIn(duration: duration)
    case .easeOut: .easeOut(duration: duration)
    case .easeInOut: .easeInOut(duration: duration)
    case .spring: .spring(duration: duration, bounce: 0.3)
    }
  }
}

/// The gallery: a list of every transition and a stage that shows the selected one.
///
/// Every transition is shown the same way. The stage holds a station notice, and the
/// transition is applied to a departure board in the middle of it. Space or a click on the
/// stage removes the board and inserts it again. A slider and a picker below the stage set
/// the duration and the timing curve of the next insertion or removal.
///
/// A new selection doesn't replace the board at once. The board on the stage leaves with
/// the transition of its own entry, and the lines that describe that entry fade out with it.
/// Then the board of the new selection enters with its transition, and its lines fade in.
/// A board that the user has removed has nothing to play, so the new one enters at once.
///
/// The screen fills the terminal. The stage takes the space that the other parts leave, so a
/// transition that draws beyond the board has more room in a larger terminal, and the list
/// scrolls inside the height of the column beside it.
struct GalleryScreen: View {
  /// The size of the board, and the least space that the stage leaves on each side of it.
  static let boardSize = CellSize(width: 54, height: 9)
  static let boardMargin = (x: 4, y: 1)
  /// The rows of the screen above and below the stage: the heading, the three lines that
  /// describe the selection, the two controls, the keys, and the four blank rows between
  /// them.
  static let chromeHeight = 11
  /// The durations that the slider offers, in seconds, and the distance between them.
  static let durations = 0.2...3.0
  static let durationStep = 0.1

  /// The name of the coordinate space of the viewport of the list.
  private static let listSpace = "gallery-list"

  /// The controls that take the keyboard focus.
  private enum Control: Hashable {
    case duration, curve
  }

  /// The entry that is selected in the list.
  @State private var selection: GalleryTransition
  /// The entry that the stage and the lines above it show. It follows the selection once
  /// the board of the entry before it has left.
  @State private var presented: GalleryTransition
  /// Whether the board is on the stage, and whether the lines that describe the entry show.
  @State private var shown = false
  @State private var described = false
  /// Whether the presented entry is leaving for the selection.
  @State private var isSwitching = false
  /// Whether a removal that the user asked for is still running, and the number of such
  /// removals, which tells the completion of the latest one from an earlier one.
  @State private var isLeaving = false
  @State private var removals = 0
  @State private var seconds: Double
  @State private var curve: GalleryCurve
  /// The first row of the list that shows. It is `nil` until the list has been scrolled,
  /// and until then the list has the selection in its middle.
  @State private var listTop: Int?
  /// The control that had the focus last.
  @State private var control = Control.duration
  @FocusState private var focus: Control?
  @Environment(\.terminalSize) private var terminalSize

  private let listWidth = 19

  /// - Parameters:
  ///   - initial: The transition that is selected at first.
  ///   - duration: How long each insertion and removal takes at first.
  ///   - curve: The timing curve that each insertion and removal follows at first.
  init(
    initial: GalleryTransition, duration: Duration = .milliseconds(500),
    curve: GalleryCurve = .linear
  ) {
    _selection = State(initialValue: initial)
    _presented = State(initialValue: initial)
    _seconds = State(
      initialValue: Double(duration.components.seconds)
        + Double(duration.components.attoseconds) / 1e18)
    _curve = State(initialValue: curve)
  }

  /// The animation that the controls describe.
  private var animation: Animation {
    curve.animation(duration: .milliseconds(Int((seconds * 1000).rounded())))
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
          description
          stage
          controls
        }
        .frame(width: stageWidth, alignment: .leading)
      }
      Text(help).lineLimit(1).foregroundStyle(slate)
    }
    .foregroundStyle(ivory)
    .padding(.horizontal, 1)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .defaultFocus($focus, .duration)
    .onAppear { enter() }
    // The stage takes a new entry while it is empty, and then plays the entry in.
    .onChange(of: presented) { enter() }
    // A click on the list gives the focus to its scroll view. The focus goes back to the
    // control that had it, so that the arrows always adjust one of the two.
    .onChange(of: focus) { _, focused in
      if let focused { control = focused } else { focus = control }
    }
    // This handler runs before the focused view sees a key. It leaves the left and right
    // arrows to the focused control, which they adjust. Tab moves between the two controls
    // only, so the focus never rests on the list, which takes the same keys from here.
    .onKeyPress { key in
      switch key.key {
      case .arrowUp: browse(-1)
      case .arrowDown: browse(1)
      case .space: toggle()
      case .tab: focus = focus == .duration ? .curve : .duration
      default: return .ignored
      }
      return .handled
    }
  }

  // MARK: Layout

  private var index: Int { GalleryTransition.allCases.firstIndex(of: selection) ?? 0 }

  /// The list is left out of a terminal that is too narrow for it and a readable board.
  private var showsList: Bool { terminalSize.width >= 64 }

  /// The stage takes the width that the list leaves, and the height that the rows above and
  /// below it leave.
  private var stageWidth: Int {
    max(16, terminalSize.width - 2 - (showsList ? listWidth + 2 : 0))
  }

  private var stageHeight: Int {
    max(
      Self.boardSize.height + 2 * Self.boardMargin.y, terminalSize.height - Self.chromeHeight)
  }

  /// The board has its full width where the stage is wide enough for it.
  private var boardWidth: Int {
    max(8, min(Self.boardSize.width, stageWidth - 2 * Self.boardMargin.x))
  }

  private var contentWidth: Int { stageWidth + (showsList ? listWidth + 2 : 0) }

  /// The list is as tall as the column beside it: the lines that describe the selection, the
  /// stage and the controls, with a blank row between them.
  private var listHeight: Int { stageHeight + 7 }

  /// The first row of the list that shows, inside the range that the list can scroll.
  private var visibleListTop: Int {
    let limit = max(0, GalleryTransition.allCases.count - listHeight)
    return min(limit, max(0, listTop ?? index - listHeight / 2))
  }

  /// The keys, on one line. A narrow terminal has a shorter form.
  private var help: String {
    let action = "Space or click  \(shown ? "Remove" : "Insert")"
    return showsList
      ? "↑ ↓  Browse   ← →  Adjust   Tab  Switch   \(action)   q  Quit"
      : "↑ ↓ ← → Tab   \(action)   q  Quit"
  }

  // MARK: Parts

  /// The list scrolls inside the height of the column beside it. The wheel moves it, and
  /// a new selection brings its row into view.
  ///
  /// The list is three text views, not one view for each row. The whole screen is laid out
  /// again on every frame of a transition, and a row of its own costs more than a line of text.
  private var list: some View {
    let all = GalleryTransition.allCases
    let before = all[..<index]
    let after = all[(index + 1)...]
    // The last column is left to the scroll indicator.
    let rowWidth = listWidth - 1
    let position = Binding(
      get: { ScrollCellOffset(x: 0, y: visibleListTop) }, set: { listTop = $0.y })
    return ScrollView(.vertical, position: position) {
      VStack(alignment: .leading, spacing: 0) {
        if !before.isEmpty { Text(before.map { "  " + $0.title }.joined(separator: "\n")) }
        Text("▸ " + selection.title).bold().foregroundStyle(navy)
          .frame(width: rowWidth, alignment: .leading)
          .background(gold)
        if !after.isEmpty { Text(after.map { "  " + $0.title }.joined(separator: "\n")) }
      }
      .frame(width: rowWidth, alignment: .leading)
      // The tap is read in the space of the viewport, so the row is the one at that place
      // below the first row that shows.
      .gesture(
        SpatialTapGesture(coordinateSpace: .named(Self.listSpace)).onEnded { tap in
          let row = visibleListTop + Int(tap.location.y)
          if all.indices.contains(row) { select(all[row]) }
        })
    }
    .frame(width: listWidth, height: listHeight, alignment: .topLeading)
    .coordinateSpace(.named(Self.listSpace))
    // A new selection starts the animation that plays the board out. The list is not part
    // of it: its mark and its scrolling follow the keys at once.
    .transaction { $0.disablesAnimations = true }
  }

  /// The duration and the timing curve. The focused one takes the left and right arrows, and
  /// Tab moves the focus to the other.
  private var controls: some View {
    VStack(alignment: .leading, spacing: 0) {
      Slider("Duration", value: $seconds, in: Self.durations, step: Self.durationStep)
        .sliderStyle(GallerySliderStyle(trackWidth: trackWidth, value: durationLabel))
        .focused($focus, equals: .duration)
      Picker("Curve", selection: $curve) {
        ForEach(GalleryCurve.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      .pickerStyle(GalleryPickerStyle(isCompact: !showsList))
      .focused($focus, equals: .curve)
    }
  }

  /// The duration in seconds, to one decimal place.
  private var durationLabel: String {
    let tenths = Int((seconds * 10).rounded())
    return "\(tenths / 10).\(tenths % 10) s"
  }

  /// The slider has one cell for each duration where the stage is wide enough for that.
  private var trackWidth: Int {
    let steps = Int(
      ((Self.durations.upperBound - Self.durations.lowerBound) / Self.durationStep).rounded())
    return max(4, min(steps + 1, stageWidth - controlLabelWidth - 8))
  }

  /// The lines that describe the presented entry. They fade in and out with the board when
  /// the selection changes, and they keep their three rows while they are away.
  private var description: some View {
    VStack(alignment: .leading, spacing: 0) {
      if described {
        VStack(alignment: .leading, spacing: 0) {
          Text(presented.title).bold().foregroundStyle(gold)
          Text(presented.summary).lineLimit(1)
          Text(presented.code).foregroundStyle(aqua)
        }
        .transition(.opacity)
      }
    }
    .frame(width: stageWidth, height: 3, alignment: .topLeading)
  }

  /// The stage. Both the notice and the board are in its middle, and the board covers the
  /// text of the notice.
  private var stage: some View {
    let board = CellSize(width: boardWidth, height: Self.boardSize.height)
    return ZStack {
      StationNotice(width: stageWidth, height: stageHeight, board: board)
      if shown {
        DepartureBoard(width: board.width, height: board.height)
          .transition(presented.transition)
      }
    }
    .frame(width: stageWidth, height: stageHeight)
    .clipped()
    .onTapGesture { toggle() }
  }

  // MARK: Actions

  /// Removes the board, or inserts it again. The lines that describe the entry stay.
  private func toggle() {
    // A board that is leaving for the next entry is not the user's to bring back.
    guard !isSwitching else { return }
    removals += 1
    if shown {
      let removal = removals
      isLeaving = true
      withAnimation(animation) {
        shown = false
      } completion: {
        if removal == removals { isLeaving = false }
      }
    } else {
      isLeaving = false
      withAnimation(animation) { shown = true }
    }
  }

  /// Plays the presented entry in: its board with its transition, and its lines with a fade.
  private func enter() {
    withAnimation(animation) {
      shown = true
      described = true
    }
  }

  /// Gives the empty stage to the selection.
  private func present() {
    isSwitching = false
    isLeaving = false
    removals += 1
    // A selection that has come back to the presented entry plays that entry in again.
    if presented == selection { enter() } else { presented = selection }
  }

  private func browse(_ step: Int) {
    let all = GalleryTransition.allCases
    select(all[(index + step + all.count) % all.count])
  }

  private func select(_ entry: GalleryTransition) {
    guard entry != selection else { return }
    selection = entry
    // Scroll the list just far enough to show the new selection.
    let row = GalleryTransition.allCases.firstIndex(of: entry) ?? 0
    let top = visibleListTop
    listTop = row < top ? row : max(top, row - listHeight + 1)

    // An entry that is already leaving ends with the newest selection.
    guard !isSwitching else { return }
    if shown || isLeaving {
      // The board leaves with its own transition, or goes on leaving, and its lines fade.
      // The stage is given to the selection when both have gone.
      isSwitching = true
      withAnimation(animation) {
        shown = false
        described = false
      } completion: {
        present()
      }
    } else {
      // The user has removed the board. Nothing is left to play out, so the lines leave at
      // once too.
      described = false
      present()
    }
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
/// with the content beneath the board has the same thing to show in every entry. Its text
/// lies in the middle of the stage, inside the frame of the board, which covers it.
struct StationNotice: View {
  let width: Int
  let height: Int
  /// The size of the board.
  let board: CellSize

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text("STATION NOTICE").bold().foregroundStyle(aqua)
      Text("Southbound platform closed").foregroundStyle(gold)
      Text("Use the footbridge to platform 2")
      Text("Next service at 21:10").foregroundStyle(slate)
    }
    .padding(.horizontal, 3)
    .frame(width: board.width, height: board.height, alignment: .leading)
    .frame(width: width, height: height)
    .background(plum)
  }
}

// MARK: - Controls

/// The width of the first column of a control row, with the space that follows it.
private let controlLabelWidth = 11

/// The first column of a control row: a mark on the focused control, and its name.
private struct GalleryControlLabel<Label: View>: View {
  let label: Label
  let isFocused: Bool

  var body: some View {
    HStack(spacing: 1) {
      Text(isFocused ? "▸" : " ").foregroundStyle(gold)
      label.foregroundStyle(isFocused ? gold : ivory)
        .frame(width: controlLabelWidth - 3, alignment: .leading)
    }
  }
}

/// A slider on one row: its name, a track of a given width, and its value.
///
/// The built-in style has a track of eight cells. This one draws a track that the gallery
/// sizes, and the pointer follows the cells that it draws.
private struct GallerySliderStyle: SliderStyle, Equatable {
  let trackWidth: Int
  /// The value as the row shows it.
  let value: String

  func makeBody(configuration: SliderStyleConfiguration) -> some View {
    let width = max(2, trackWidth)
    let fraction = min(1, max(0, configuration.fractionCompleted))
    let position = Int((fraction * Double(width - 1)).rounded())
    let showsFocus = configuration.isFocused && configuration.showsFocusEffect
    return HStack(spacing: 1) {
      GalleryControlLabel(label: configuration.label, isFocused: showsFocus)
      configuration.track {
        Text(
          String(repeating: "━", count: position) + "●"
            + String(repeating: "─", count: width - 1 - position)
        )
        .foregroundStyle(showsFocus ? gold : aqua)
      }
      Text(value)
    }
  }
}

/// A picker on one row: its name and every option, with the selected option highlighted.
/// The left and right arrows step through the options, and a click selects one.
private struct GalleryPickerStyle: PickerStyle, Equatable {
  /// Whether the row leaves out its name and the space around each option, for a narrow
  /// terminal.
  let isCompact: Bool

  func selectionDelta(for event: Key) -> Int? {
    switch event {
    case .arrowLeft: -1
    case .arrowRight: 1
    default: nil
    }
  }

  func makeBody(configuration: PickerStyleConfiguration) -> some View {
    HStack(spacing: 1) {
      if !isCompact {
        GalleryControlLabel(
          label: configuration.label,
          isFocused: configuration.isFocused && configuration.showsFocusEffect)
      }
      HStack(spacing: isCompact ? 1 : 0) {
        ForEach(0..<configuration.options.count, id: \.self) { index in
          let option = configuration.options[index]
          let name = isCompact ? option.label : " \(option.label) "
          option.route {
            if option.isSelected {
              Text(name).bold().foregroundStyle(navy)
                .background(configuration.isFocused && configuration.showsFocusEffect ? gold : aqua)
            } else {
              Text(name).foregroundStyle(slate)
            }
          }
        }
      }
    }
  }
}
