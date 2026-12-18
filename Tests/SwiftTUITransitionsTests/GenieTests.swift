import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

private let edges: [TransitionOrigin] = [.top, .bottom, .left, .right]
private let blue = boardBlue
private let destination = "https://example.org/board"

extension Board {
  fileprivate func draw(
    _ origin: TransitionOrigin, anchor: Double? = nil, at progress: Double
  ) -> [[RasterCell]] {
    draw(panel.modifier(GenieFrame(origin: origin, anchor: anchor, progress: progress)))
  }

  fileprivate func sources(
    _ origin: TransitionOrigin, anchor: Double? = nil, at progress: Double
  ) -> [[CellPoint?]] {
    sources(in: draw(origin, anchor: anchor, at: progress))
  }
}

/// A frame in the coordinates of the funnel.
///
/// A line is a row of the panel for an opening on the top or bottom edge and a column for one
/// on the left or right edge. Line `0` is the far edge, and the last line holds the opening.
/// The source of each cell is a point whose `y` is a line and whose `x` is a position across
/// it.
private struct Funnel {
  let lines: [[CellPoint?]]

  init(_ sources: [[CellPoint?]], origin: TransitionOrigin) {
    let height = sources.count
    let width = sources[0].count
    switch origin {
    case .bottom, .bottomLeft, .bottomRight:
      lines = sources
    case .top, .topLeft, .topRight:
      lines = sources.reversed().map { row in
        row.map { $0.map { CellPoint(x: $0.x, y: height - 1 - $0.y) } }
      }
    case .right:
      lines = (0..<width).map { i in
        (0..<height).map { j in sources[j][i].map { CellPoint(x: $0.y, y: $0.x) } }
      }
    case .left:
      lines = (0..<width).map { i in
        (0..<height).map { j in
          sources[j][width - 1 - i].map { CellPoint(x: $0.y, y: width - 1 - $0.x) }
        }
      }
    }
  }

  /// The number of cells across a line.
  var span: Int { lines[0].count }
  /// The number of visible cells in each line.
  var widths: [Int] { lines.map { line in line.count { $0 != nil } } }
  /// The number of lines at the far edge that show nothing.
  var shift: Int { lines.prefix { line in line.allSatisfy { $0 == nil } }.count }
  var isIdentity: Bool {
    lines.enumerated().allSatisfy { i, line in
      line.enumerated().allSatisfy { j, source in source == CellPoint(x: j, y: i) }
    }
  }

  /// Checks the properties that every frame of the transition has, for an opening of `neck`
  /// cells.
  func expectShape(neck: Int, _ label: String) {
    let shift = self.shift
    let widths = self.widths
    for (i, line) in lines.enumerated().dropFirst(shift) {
      // The visible lines form one block that reaches the opening. Each of them is one run of
      // cells.
      let visible = line.indices.filter { line[$0] != nil }
      guard let first = visible.first, let last = visible.last else {
        Issue.record("\(label): line \(i) is empty behind line \(shift)")
        continue
      }
      #expect(visible.count == last - first + 1, "\(label): line \(i) is one run")
      // The panel slides in one piece: this line shows one line of the panel, and the far
      // edge of the panel is the first line that remains.
      let sampled = visible.map { line[$0]! }
      #expect(sampled.allSatisfy { $0.y == i - shift }, "\(label): line \(i) shows one line")
      // A squeezed line keeps the order of its cells and both of its ends.
      #expect(
        zip(sampled, sampled.dropFirst()).allSatisfy { $0.x < $1.x }, "\(label): line \(i) order")
      if sampled.count > 1 {
        #expect(sampled.first?.x == 0 && sampled.last?.x == span - 1, "\(label): line \(i) ends")
      }
    }
    let remaining = widths.dropFirst(shift)
    #expect(remaining.allSatisfy { $0 >= neck }, "\(label): no line is narrower than the opening")
    #expect(
      zip(remaining, remaining.dropFirst()).allSatisfy { $0 >= $1 },
      "\(label): the funnel narrows toward the opening")
    // The far edge of the frame is never bent. A single line is also the opening.
    if shift == 0, lines.count > 1 {
      #expect(widths[0] == span, "\(label): the far line is whole")
    }
  }
}

/// The size of the opening for a view with `span` cells across, with the anchor in the middle.
/// An opening that can't be centered is one cell larger.
private func centeredNeck(span: Int, isVertical: Bool) -> Int {
  let opening = min(span, isVertical ? 4 : 2)
  return opening + (span - opening) % 2
}

@MainActor
@Suite("The genie transition")
struct GenieTests {
  @Test("The panel is whole at the end of an insertion and absent at its start", arguments: edges)
  func rest(_ origin: TransitionOrigin) {
    for board in [Board(24, 8), Board(13, 5), Board(1, 1)] {
      let whole = board.draw(board.panel)
      let absent = Array(
        repeating: Array(repeating: lower, count: board.size.width), count: board.size.height)
      #expect(whole != absent)
      // A spring carries the progress past both ends.
      for progress in [1, 1.2] { #expect(board.draw(origin, at: progress) == whole) }
      for progress in [0, -0.2] { #expect(board.draw(origin, at: progress) == absent) }
    }
  }

  @Test(
    "The sides bend into a funnel, and the panel slides through it in one piece",
    arguments: edges)
  func funnel(_ origin: TransitionOrigin) throws {
    let isVertical = origin == .top || origin == .bottom
    for board in [Board(24, 8), Board(13, 5)] {
      let frames = (0...64).map { step in
        Funnel(board.sources(origin, at: Double(step) / 64), origin: origin)
      }
      let neck = centeredNeck(span: frames[0].span, isVertical: isVertical)
      for (step, frame) in frames.enumerated() {
        let label = "\(board.width) by \(board.height) at \(step)/64"
        frame.expectShape(neck: neck, label)
        // The bend is complete before the first 40 percent of a removal has passed.
        if step > 0, step <= 38 { #expect(frame.widths.last == neck, "\(label)") }
        guard step > 0 else { continue }
        // A later frame of an insertion covers every cell that an earlier one covers.
        let earlier = frames[step - 1]
        #expect(earlier.shift >= frame.shift, "\(label)")
        for (before, after) in zip(earlier.lines, frame.lines) {
          #expect(
            zip(before, after).allSatisfy { $0 == nil || $1 != nil }, "\(label): frames nest")
        }
      }
      #expect(frames[0].shift == frames[0].lines.count)
      #expect(frames[64].isIdentity)
      // The last line stays until the very end of a removal.
      #expect(frames[1].shift == frames[1].lines.count - 1)

      // A removal starts at the opening: the first frame that differs has a narrow line at
      // the opening, the whole far line, and every line still in place.
      let first = try #require(frames.last { !$0.isIdentity })
      #expect(first.shift == 0)
      #expect(try #require(first.widths.last) < first.span)
      #expect(first.widths[0] == first.span)
      // The slide starts after the first 30 percent of a removal.
      #expect(frames[64 - 20].shift == 0)
      #expect(frames[64 - 32].shift > 0)
    }
  }

  @Test("A panel of 24 by 8 cells has known row widths on its way into the bottom edge")
  func widths() {
    let board = Board(24, 8)
    let expected: [(Double, [Int])] = [
      (0.8, [24, 24, 22, 20, 18, 16, 14, 14]),
      (0.6, [24, 24, 22, 16, 12, 6, 4, 4]),
      (0.4, [0, 0, 0, 16, 12, 6, 4, 4]),
      (0.2, [0, 0, 0, 0, 0, 0, 4, 4]),
      (0.05, [0, 0, 0, 0, 0, 0, 0, 4]),
    ]
    for (progress, widths) in expected {
      let frame = Funnel(board.sources(.bottom, at: progress), origin: .bottom)
      #expect(frame.widths == widths, "at \(progress)")
    }
    // The opening is in the middle of the bottom edge, and the border cells ride the curves.
    let sources = board.sources(.bottom, at: 0.6)
    #expect(mask(sources[7]) == "..........####..........")
    #expect(sources[7].compactMap { $0?.x } == [0, 8, 15, 23])
    #expect(sources[3].compactMap { $0 }.first == CellPoint(x: 0, y: 3))
    #expect(sources[3].compactMap { $0 }.last == CellPoint(x: 23, y: 3))
    // Three rows have passed through the opening, and the top row of the panel is next.
    #expect(board.sources(.bottom, at: 0.4)[3][4] == CellPoint(x: 0, y: 0))
  }

  @Test("A drawn cell keeps its style, and only the last line fades", arguments: edges)
  func styles(_ origin: TransitionOrigin) {
    let board = Board(24, 8)
    func changed(at progress: Double) -> (same: Int, faded: Int) {
      let drawn = board.draw(origin, at: progress)
      var same = 0
      var faded = 0
      for (y, row) in board.sources(in: drawn).enumerated() {
        for (x, source) in row.enumerated() {
          guard let source else { continue }
          let cell = drawn[y + margin][x + margin]
          let original = board.cells[source.y][source.x]
          #expect(cell.character == original.character)
          if cell == original { same += 1 } else { faded += 1 }
        }
      }
      return (same, faded)
    }
    for progress in [0.9, 0.75, 0.5, 0.25] {
      let count = changed(at: progress)
      #expect(count.same > 0 && count.faded == 0, "at \(progress)")
    }
    // Close to the end of a removal one line is left, and it is drawn over the lower paint
    // with partial coverage.
    let last = changed(at: 0.03)
    #expect(last.same == 0 && last.faded > 0)
  }

  @Test("Opposite edges give mirror images, and so do opposite anchors")
  func mirrors() {
    for board in [Board(24, 8), Board(13, 5)] {
      let width = board.width
      let height = board.height
      for step in 1..<16 {
        let progress = Double(step) / 16
        let bottom = board.sources(.bottom, at: progress)
        let flipped = bottom.reversed().map { row in
          row.map { $0.map { CellPoint(x: $0.x, y: height - 1 - $0.y) } }
        }
        #expect(board.sources(.top, at: progress) == flipped, "top at \(step)/16")
        let right = board.sources(.right, at: progress)
        let reflected = right.map { row in
          row.reversed().map { $0.map { CellPoint(x: width - 1 - $0.x, y: $0.y) } }
        }
        #expect(board.sources(.left, at: progress) == reflected, "left at \(step)/16")

        for origin in edges {
          func covered(_ anchor: Double) -> [[Bool]] {
            board.sources(origin, anchor: anchor, at: progress).map { $0.map { $0 != nil } }
          }
          let isVertical = origin == .top || origin == .bottom
          func mirrored(_ cells: [[Bool]]) -> [[Bool]] {
            isVertical ? cells.map { $0.reversed() } : cells.reversed()
          }
          for anchor in [0, 0.25] {
            #expect(
              covered(1 - anchor) == mirrored(covered(anchor)),
              "\(origin) with anchor \(anchor) at \(step)/16")
          }
          #expect(covered(0.5) == mirrored(covered(0.5)), "\(origin) at \(step)/16")
        }
      }
    }
  }

  @Test("A corner is the top or bottom edge with the opening at that corner")
  func corners() {
    let board = Board(24, 8)
    for progress in [0.3, 0.6, 0.8] {
      func same(
        _ corner: TransitionOrigin, _ given: Double?, as edge: TransitionOrigin, _ anchor: Double?
      ) -> Bool {
        board.draw(corner, anchor: given, at: progress)
          == board.draw(edge, anchor: anchor, at: progress)
      }
      #expect(same(.bottomLeft, nil, as: .bottom, 0))
      #expect(same(.bottomRight, nil, as: .bottom, 1))
      #expect(same(.topLeft, nil, as: .top, 0))
      #expect(same(.topRight, nil, as: .top, 1))
      #expect(!same(.bottomLeft, nil, as: .bottom, nil))
      #expect(!same(.bottomLeft, nil, as: .bottomRight, nil))
      // An anchor takes the place of the corner. It is clamped, and a value that is not a
      // number selects the default.
      #expect(same(.bottomLeft, 0.5, as: .bottom, nil))
      #expect(same(.topRight, 0.25, as: .top, 0.25))
      #expect(same(.bottom, 0.5, as: .bottom, nil))
      #expect(same(.left, 7, as: .left, 1))
      #expect(same(.left, -3, as: .left, 0))
      #expect(same(.bottom, .nan, as: .bottom, nil))
      #expect(same(.topRight, .infinity, as: .top, 1))
      #expect(!same(.left, 0, as: .left, 1))
    }

    // The opening is flush with the end of the edge that the anchor names.
    func sources(_ origin: TransitionOrigin, _ anchor: Double?) -> [[CellPoint?]] {
      board.sources(origin, anchor: anchor, at: 0.6)
    }
    #expect(mask(sources(.bottomLeft, nil)[7]) == "####....................")
    #expect(mask(sources(.topRight, nil)[0]) == "....................####")
    #expect(mask(sources(.bottom, 0.25)[7]) == ".....####...............")
    #expect(mask(sources(.right, 1).map { $0[23] }) == "......##")
    #expect(mask(sources(.left, 0).map { $0[0] }) == "##......")
    #expect(mask(sources(.left, nil).map { $0[0] }) == "...##...")
  }

  @Test("A single line narrows and fades in place, and a narrow view only slides")
  func smallSizes() {
    func frames(_ board: Board, _ origin: TransitionOrigin) -> [Funnel] {
      let isVertical = origin == .top || origin == .bottom
      let frames = (0...64).map { step in
        Funnel(board.sources(origin, at: Double(step) / 64), origin: origin)
      }
      let neck = centeredNeck(span: frames[0].span, isVertical: isVertical)
      for (step, frame) in frames.enumerated() {
        frame.expectShape(neck: neck, "\(board.width) by \(board.height) at \(step)/64")
      }
      #expect(frames[0].shift == frames[0].lines.count)
      #expect(frames[64].isIdentity)
      return frames
    }

    // One row toward the bottom and one column toward the right are a single line. It
    // narrows to the opening and stays until the end.
    let row = frames(Board(13, 1), .bottom)
    #expect(row[1...].allSatisfy { $0.shift == 0 })
    #expect(row[1...38].allSatisfy { $0.widths == [5] })
    #expect(mask(row[32].lines[0]) == "....#####....")
    #expect(row[32].lines[0].compactMap { $0?.x } == [0, 3, 6, 9, 12])
    let column = frames(Board(1, 6), .right)
    #expect(column[1...].allSatisfy { $0.shift == 0 })
    #expect(column[1...38].allSatisfy { $0.widths == [2] })
    #expect(frames(Board(1, 1), .top)[1...].allSatisfy { $0.widths == [1] })

    // A view that is no wider than the opening has nothing to bend. It slides for the whole
    // of the transition, where a wider view first waits for its funnel.
    for (board, origin) in [
      (Board(4, 6), TransitionOrigin.bottom), (Board(3, 6), .top), (Board(6, 2), .left),
      (Board(13, 1), .left), (Board(1, 6), .bottom),
    ] {
      let slide = frames(board, origin)
      let span = slide[0].span
      #expect(slide.allSatisfy { frame in frame.widths.allSatisfy { $0 == 0 || $0 == span } })
      #expect(slide[48].shift > 0, "\(board.width) by \(board.height) slides at once")
    }
    #expect(frames(Board(24, 6), .bottom)[48].shift == 0)
    #expect(frames(Board(13, 4), .left)[48].shift == 0)
  }

  @Test(
    "A wide character is drawn whole or as blanks, and never leaves a hole", arguments: edges)
  func wideCharacters(_ origin: TransitionOrigin) {
    let board = Board(WidePanel.width, WidePanel.height)
    var whole = 0
    var blanks = 0
    for step in 1..<32 {
      let progress = Double(step) / 32
      let label = "at \(step)/32"
      let sources = board.sources(origin, at: progress)
      let frame = Funnel(sources, origin: origin)
      let isFading = frame.shift == frame.lines.count - 1
      let drawn = board.draw(
        WidePanel().modifier(GenieFrame(origin: origin, anchor: nil, progress: progress)))
      for (y, row) in drawn.enumerated() {
        for (x, cell) in row.enumerated() {
          let inside =
            (margin..<margin + board.width).contains(x)
            && (margin..<margin + board.height).contains(y)
          guard inside, let source = sources[y - margin][x - margin] else {
            #expect(cell == lower, "\(label): column \(x), row \(y) shows the lower paint")
            continue
          }
          #expect(cell != lower, "\(label): column \(x), row \(y) is not a hole")
          if !isFading { #expect(cell.style?.backgroundColor == blue, "\(label)") }

          guard let lead = WidePanel.lead(at: source) else {
            #expect(cell.character == (source.x == 0 ? "a" : "b") && cell.spanWidth == 1)
            continue
          }
          // The character is whole where its two columns are drawn side by side.
          let start = x - (source.x - lead)
          let columns = (0..<2).map { column -> CellPoint? in
            let local = start + column - margin
            return (0..<board.width).contains(local) ? sources[y - margin][local] : nil
          }
          let isWhole =
            columns[0] == CellPoint(x: lead, y: source.y)
            && columns[1] == CellPoint(x: lead + 1, y: source.y)
          if !isWhole {
            #expect(cell.character == " " && cell.spanWidth == 1, "\(label): \(x), \(y)")
            #expect(cell.continuationLeadX == nil, "\(label): \(x), \(y)")
            blanks += 1
          } else if x == start {
            #expect(cell.character == (source.y.isMultiple(of: 2) ? "界" : "列"), "\(label)")
            #expect(cell.spanWidth == 2 && cell.continuationLeadX == nil, "\(label): \(x), \(y)")
            whole += 1
          } else {
            #expect(cell.continuationLeadX == start, "\(label): \(x), \(y)")
            #expect(row[start].spanWidth == 2, "\(label): \(x), \(y)")
          }
        }
      }
    }
    #expect(whole > 0 && blanks > 0)
  }

  @Test("The blanks of a wide link keep its style, its decorations and its destination")
  func wideLink() {
    let board = Board(9, 2)
    let subject = VStack(alignment: .leading, spacing: 0) {
      Text("ABCDEFGHI")
      HStack(spacing: 0) {
        Text("A")
        Link(Text("界界界界").italic().underline(), destination: LinkDestination(destination))
      }
    }
    .background(blue)
    func bottomRow(at progress: Double) -> ArraySlice<RasterCell> {
      let drawn = board.draw(
        subject.modifier(GenieFrame(origin: .bottom, anchor: nil, progress: progress)))
      #expect(String(drawn[margin][margin..<margin + 9].map(\.character)) == "ABCDEFGHI")
      return drawn[margin + 1][margin..<margin + 9]
    }
    func isBlank(_ cell: RasterCell) -> Bool {
      cell.character == " " && cell.spanWidth == 1 && cell.continuationLeadX == nil
        && cell.hyperlink == destination && cell.style?.backgroundColor == blue
        && cell.style?.emphasis.contains(.italic) == true && cell.style?.underlineStyle != nil
    }
    func isWhole(_ row: ArraySlice<RasterCell>, at x: Int) -> Bool {
      row[x].character == "界" && row[x].spanWidth == 2 && row[x].hyperlink == destination
        && row[x + 1].continuationLeadX == x && row[x + 1].hyperlink == destination
    }

    // Seven cells show columns 0, 1, 3, 4, 5, 7 and 8 of the row. The second and fourth
    // characters keep both of their columns.
    let wide = bottomRow(at: 0.8)
    #expect(wide[margin] == lower && wide[margin + 8] == lower)
    #expect(wide[margin + 1].character == "A" && wide[margin + 1].hyperlink == nil)
    #expect(isBlank(wide[margin + 2]) && isBlank(wide[margin + 5]))
    #expect(isWhole(wide, at: margin + 3) && isWhole(wide, at: margin + 6))

    // Five cells show columns 0, 2, 4, 6 and 8, which are the second halves of all four
    // characters.
    let narrow = bottomRow(at: 0.6)
    #expect(narrow[margin..<margin + 2].allSatisfy { $0 == lower })
    #expect(narrow[(margin + 7)...].allSatisfy { $0 == lower })
    #expect(narrow[margin + 2].character == "A")
    #expect(narrow[(margin + 3)..<(margin + 7)].allSatisfy(isBlank))
  }

  @Test("The shortcuts and the initializer pass the origin and the anchor to the frames")
  func shortcuts() {
    let board = Board(24, 8)
    func insertion(_ transition: AnyTransition, at milliseconds: Int) -> [[RasterCell]] {
      let renderer = DefaultRenderer()
      let start = MonotonicInstant(offset: .seconds(10))
      let animated = transition.animation(.linear(duration: .milliseconds(800)))
      var cells: [[RasterCell]] = []
      for (shown, time) in [(false, -40), (true, 0), (true, milliseconds)] {
        let frame = renderer.render(
          Toggled(board: board, shown: shown, transition: animated),
          context: ResolveContext(identity: Identity(components: ["genie"])),
          proposal: ProposedSize(width: board.size.width, height: board.size.height),
          frameInstant: start.advanced(by: .milliseconds(time)))
        #expect(frame.diagnostics.runtime.issues.isEmpty)
        cells = frame.rasterSurface.cells
      }
      return cells
    }
    func fixed(_ origin: TransitionOrigin, _ anchor: Double?, at progress: Double) -> [[RasterCell]]
    {
      let scene = ZStack(alignment: .topLeading) {
        board.backdrop
        board.panel.modifier(GenieFrame(origin: origin, anchor: anchor, progress: progress))
      }
      return DefaultRenderer().render(
        scene, proposal: .init(width: board.size.width, height: board.size.height)
      ).rasterSurface.cells
    }
    #expect(insertion(AnyTransition(.genie), at: 400) == fixed(.bottom, nil, at: 0.5))
    #expect(insertion(AnyTransition(.genie()), at: 200) == fixed(.bottom, nil, at: 0.25))
    #expect(
      insertion(AnyTransition(.genie(from: .left, anchor: 0.25)), at: 400)
        == fixed(.left, 0.25, at: 0.5))
    #expect(
      insertion(AnyTransition(.genie(anchor: 0.75)), at: 600) == fixed(.bottom, 0.75, at: 0.75))
    #expect(
      insertion(AnyTransition(GenieTransition(from: .topRight)), at: 400)
        == fixed(.top, 1, at: 0.5))
    #expect(
      insertion(AnyTransition(GenieTransition(from: .right, anchor: 0)), at: 400)
        != fixed(.right, nil, at: 0.5))
    #expect(fixed(.bottom, nil, at: 0.5) != fixed(.bottom, nil, at: 1))
  }
}
