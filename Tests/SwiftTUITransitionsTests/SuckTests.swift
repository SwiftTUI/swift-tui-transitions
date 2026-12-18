import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

private let origins: [TransitionOrigin] = [
  .top, .bottom, .left, .right, .topLeft, .topRight, .bottomLeft, .bottomRight,
]
private let blue = boardBlue
private let destination = "https://example.org/board"

extension Board {
  fileprivate func draw(
    _ origin: TransitionOrigin, anchor: Double? = nil, at progress: Double
  ) -> [[RasterCell]] {
    draw(panel.modifier(SuckFrame(origin: origin, anchor: anchor, progress: progress)))
  }

  fileprivate func sources(
    _ origin: TransitionOrigin, anchor: Double? = nil, at progress: Double
  ) -> [[CellPoint?]] {
    sources(in: draw(origin, anchor: anchor, at: progress))
  }

  /// The point into which the transition draws the panel, in columns from the upper-left
  /// corner of the panel. A row is two columns tall.
  fileprivate func point(_ origin: TransitionOrigin, anchor: Double?) -> (x: Double, y: Double) {
    let across = Double(width)
    let down = 2 * Double(height)
    return switch origin {
    case .top: ((anchor ?? 0.5) * across, 0)
    case .topLeft: ((anchor ?? 0) * across, 0)
    case .topRight: ((anchor ?? 1) * across, 0)
    case .bottom: ((anchor ?? 0.5) * across, down)
    case .bottomLeft: ((anchor ?? 0) * across, down)
    case .bottomRight: ((anchor ?? 1) * across, down)
    case .left: (0, (anchor ?? 0.5) * down)
    case .right: (across, (anchor ?? 0.5) * down)
    }
  }
}

/// Whether a point lies in a cell or on its edge.
private func holds(_ x: Int, _ y: Int, _ point: (x: Double, y: Double)) -> Bool {
  Double(x) <= point.x && point.x <= Double(x + 1) && Double(2 * y) <= point.y
    && point.y <= Double(2 * y + 2)
}

private func drawn(_ sources: [[CellPoint?]]) -> [CellPoint] {
  sources.enumerated().flatMap { y, row in
    row.indices.filter { row[$0] != nil }.map { CellPoint(x: $0, y: y) }
  }
}

private func isIdentity(_ sources: [[CellPoint?]]) -> Bool {
  sources.enumerated().allSatisfy { y, row in
    row.enumerated().allSatisfy { x, source in source == CellPoint(x: x, y: y) }
  }
}

/// Checks the properties that every frame between the two ends of the transition has, for a
/// panel that is drawn into `point`.
private func expectFlow(
  _ sources: [[CellPoint?]], into point: (x: Double, y: Double), _ label: String
) {
  // The panel keeps its order from left to right and from top to bottom. The flow stretches
  // it toward the point, so a cell of the panel can repeat.
  #expect(
    sources.allSatisfy { row in
      let columns = row.compactMap { $0?.x }
      return zip(columns, columns.dropFirst()).allSatisfy { $0 <= $1 }
    }, "\(label): the order along the rows")
  #expect(
    sources[0].indices.allSatisfy { x in
      let rows = sources.compactMap { $0[x]?.y }
      return zip(rows, rows.dropFirst()).allSatisfy { $0 <= $1 }
    }, "\(label): the order along the columns")

  // Everything moves toward the point: no cell shows a cell of the panel that is nearer to
  // the point than itself on either axis.
  var isOutward = true
  var reachesPoint = false
  for (y, row) in sources.enumerated() {
    for (x, source) in row.enumerated() {
      guard let source else { continue }
      let across = Double(x) + 0.5 - point.x
      let down = 2 * (Double(y) + 0.5) - point.y
      if across > 0 && source.x < x || across < 0 && source.x > x { isOutward = false }
      if down > 0 && source.y < y || down < 0 && source.y > y { isOutward = false }
      if holds(x, y, point) { reachesPoint = true }
    }
  }
  #expect(isOutward, "\(label): every cell comes from farther away")
  // The cell at the point is drawn from the first frame of an insertion to the last frame of
  // a removal.
  #expect(reachesPoint, "\(label): the cell at the point is drawn")
}

/// Reads a frame in which two hexadecimal digits give the index of a cell of the panel in
/// reading order and `..` marks a hole.
private func decode(_ rows: [String], width: Int) -> [[CellPoint?]] {
  rows.map { row in
    let digits = Array(row)
    return stride(from: 0, to: digits.count, by: 2).map { index in
      Int(String(digits[index...index + 1]), radix: 16).map {
        CellPoint(x: $0 % width, y: $0 / width)
      }
    }
  }
}

@MainActor
@Suite("The suck transition")
struct SuckTests {
  @Test(
    "The panel is whole at the end of an insertion and absent at its start", arguments: origins)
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
    "The panel flows into the point in order, and the cell at the point is the last to go",
    arguments: origins)
  func flow(_ origin: TransitionOrigin) {
    let boards = [Board(24, 8), Board(13, 5), Board(13, 1), Board(1, 6), Board(2, 2), Board(1, 1)]
    for board in boards {
      for anchor: Double? in [nil, 0.25] {
        let point = board.point(origin, anchor: anchor)
        let name = "\(board.width) by \(board.height), anchor \(anchor.map { "\($0)" } ?? "nil")"
        let frames = (0...32).map { board.sources(origin, anchor: anchor, at: Double($0) / 32) }
        #expect(drawn(frames[0]).isEmpty, "\(name)")
        #expect(isIdentity(frames[32]), "\(name)")
        for step in 1..<32 {
          let label = "\(name) at \(step)/32"
          expectFlow(frames[step], into: point, label)
          // A later frame of an insertion covers every cell that an earlier one covers.
          #expect(
            zip(frames[step - 1], frames[step]).allSatisfy { before, after in
              zip(before, after).allSatisfy { $0 == nil || $1 != nil }
            }, "\(label): frames nest")
        }

        // Close to the end of a removal only the cell at the point is left. A point on the
        // line between two cells leaves both.
        let last = drawn(board.sources(origin, anchor: anchor, at: 1.0 / 4096))
        #expect((1...2).contains(last.count), "\(name)")
        #expect(last.allSatisfy { holds($0.x, $0.y, point) }, "\(name)")
      }
    }
  }

  @Test("Opposite edges give mirror images, and so do opposite anchors")
  func mirrors() {
    for board in [Board(24, 8), Board(13, 5)] {
      let width = board.width
      let height = board.height
      func flipped(_ sources: [[CellPoint?]]) -> [[CellPoint?]] {
        sources.reversed().map { row in
          row.map { $0.map { CellPoint(x: $0.x, y: height - 1 - $0.y) } }
        }
      }
      func reflected(_ sources: [[CellPoint?]]) -> [[CellPoint?]] {
        sources.map { row in
          row.reversed().map { $0.map { CellPoint(x: width - 1 - $0.x, y: $0.y) } }
        }
      }
      for step in 1..<16 {
        let progress = Double(step) / 16
        for anchor: Double? in [nil, 0, 0.25] {
          let label = "anchor \(anchor.map { "\($0)" } ?? "nil") at \(step)/16"
          #expect(
            board.sources(.top, anchor: anchor, at: progress)
              == flipped(board.sources(.bottom, anchor: anchor, at: progress)), "top, \(label)")
          #expect(
            board.sources(.left, anchor: anchor, at: progress)
              == reflected(board.sources(.right, anchor: anchor, at: progress)), "left, \(label)")
        }
        // The anchors are binary fractions, so the two points are mirror images exactly.
        for anchor in [0, 0.25, 0.5] {
          let label = "anchor \(anchor) at \(step)/16"
          for origin: TransitionOrigin in [.top, .bottom] {
            #expect(
              board.sources(origin, anchor: 1 - anchor, at: progress)
                == reflected(board.sources(origin, anchor: anchor, at: progress)),
              "\(origin), \(label)")
          }
          for origin: TransitionOrigin in [.left, .right] {
            #expect(
              board.sources(origin, anchor: 1 - anchor, at: progress)
                == flipped(board.sources(origin, anchor: anchor, at: progress)),
              "\(origin), \(label)")
          }
        }
      }
    }
  }

  @Test("An origin and an anchor name a point, and the same point gives the same frames")
  func points() {
    for board in [Board(24, 8), Board(13, 5)] {
      for progress in [0.3, 0.6, 0.8] {
        func same(
          _ first: TransitionOrigin, _ given: Double?, as second: TransitionOrigin,
          _ anchor: Double?
        ) -> Bool {
          board.draw(first, anchor: given, at: progress)
            == board.draw(second, anchor: anchor, at: progress)
        }
        // A corner of the panel lies on two edges.
        #expect(same(.bottom, 0, as: .left, 1))
        #expect(same(.bottom, 1, as: .right, 1))
        #expect(same(.top, 0, as: .left, 0))
        #expect(same(.top, 1, as: .right, 0))
        // A corner is the top or bottom edge with the point at that corner.
        #expect(same(.bottomLeft, nil, as: .bottom, 0))
        #expect(same(.bottomRight, nil, as: .right, 1))
        #expect(same(.topLeft, nil, as: .left, 0))
        #expect(same(.topRight, nil, as: .top, 1))
        #expect(!same(.bottomLeft, nil, as: .bottom, nil))
        #expect(!same(.bottomLeft, nil, as: .bottomRight, nil))
        #expect(!same(.bottom, nil, as: .top, nil))
        #expect(!same(.left, nil, as: .right, nil))
        // An anchor takes the place of the corner. It is clamped, and a value that is not a
        // number selects the default.
        #expect(same(.bottomRight, 0.5, as: .bottom, nil))
        #expect(same(.topRight, 0.25, as: .top, 0.25))
        #expect(same(.left, 7, as: .left, 1))
        #expect(same(.left, -3, as: .top, 0))
        #expect(same(.bottom, .nan, as: .bottom, nil))
        #expect(same(.topRight, .infinity, as: .top, 1))
        #expect(!same(.left, 0, as: .left, 1))
      }
    }

    // At the end of a removal the panel is at the point that the origin and the anchor name.
    let board = Board(24, 8)
    func last(_ origin: TransitionOrigin, _ anchor: Double?) -> [CellPoint] {
      drawn(board.sources(origin, anchor: anchor, at: 1.0 / 4096))
    }
    #expect(last(.bottom, nil) == [CellPoint(x: 11, y: 7), CellPoint(x: 12, y: 7)])
    #expect(last(.top, 0.25) == [CellPoint(x: 6, y: 0)])
    #expect(last(.bottomRight, nil) == [CellPoint(x: 23, y: 7)])
    #expect(last(.topLeft, nil) == [CellPoint(x: 0, y: 0)])
    #expect(last(.left, nil) == [CellPoint(x: 0, y: 3), CellPoint(x: 0, y: 4)])
    #expect(last(.right, 1) == [CellPoint(x: 23, y: 7)])
    #expect(last(.right, 0.3) == [CellPoint(x: 23, y: 2)])
  }

  @Test("Every edge moves from the start and the rows bend, which the genie never does")
  func unlikeGenie() {
    for board in [Board(24, 8), Board(30, 8), Board(13, 5)] {
      func traits(_ modifier: (Double) -> [[RasterCell]]) -> (breaksFarRow: Bool, bendsRows: Bool) {
        var breaksFarRow = false
        var bendsRows = false
        for step in 1..<32 {
          let sources = board.sources(in: modifier(Double(step) / 32))
          let far = sources[0].count { $0 != nil }
          if far > 0, far < board.width { breaksFarRow = true }
          if sources.contains(where: { row in Set(row.compactMap { $0?.y }).count > 1 }) {
            bendsRows = true
          }
        }
        return (breaksFarRow, bendsRows)
      }
      let suck = traits { board.draw(.bottom, at: $0) }
      #expect(suck.breaksFarRow && suck.bendsRows)
      let genie = traits { progress in
        board.draw(
          board.panel.modifier(GenieFrame(origin: .bottom, anchor: nil, progress: progress)))
      }
      #expect(!genie.breaksFarRow && !genie.bendsRows)
    }
  }

  @Test("A panel of 24 by 8 cells has known frames on its way into a point")
  func knownFrames() {
    let board = Board(24, 8)
    // The number of cells that each row shows on the way into the middle of the bottom edge.
    let counts: [(Double, [Int])] = [
      (0.8, [24, 24, 24, 24, 24, 22, 22, 22]),
      (0.6, [2, 22, 22, 20, 20, 20, 18, 18]),
      (0.4, [0, 2, 12, 18, 16, 14, 12, 6]),
      (0.2, [0, 0, 0, 2, 6, 6, 4, 2]),
      (0.05, [0, 0, 0, 0, 0, 2, 4, 2]),
    ]
    for (progress, expected) in counts {
      let sources = board.sources(.bottom, at: progress)
      #expect(sources.map { row in row.count { $0 != nil } } == expected, "at \(progress)")
    }
    // The far corners trail behind the far edge, and nothing changes in the first frames.
    #expect(mask(board.sources(.bottom, at: 0.7)[0]) == ".#####............#####.")
    #expect(isIdentity(board.sources(.bottom, at: 0.95)))

    // Whole frames from the reference model of the transition.
    let frames: [(TransitionOrigin, Double, [String])] = [
      (
        .bottom, 0.6,
        [
          "..00........................................17..",
          "..0001020304050607090a0b0c0d0e1011121314151617..",
          "..18191a1b1c1d1e1f20222324252728292a2b2c2d2e2f..",
          "....30313233353637383a23243d3f40414244454647....",
          "....48494a4b4c4d3638393b3c3e3f415a5b5c5d5e5f....",
          "....6061616263654e4f515354565859727475767677....",
          "......78797a7b7b64666852556f71738c8c8d8e8f......",
          "......a8a9a9aa9293947d686f8aa3a4a5bdbebebf......",
        ]
      ),
      (
        .bottom, 0.3,
        [
          "................................................",
          "................................................",
          "......0001............................1617......",
          "........0001020405............1213151617........",
          "..........18191b0406080a0d0f11132c2e2f..........",
          "............30311b1d070a0d102a2c4647............",
          "................48321d090e2a455f................",
          "....................601d2a77....................",
        ]
      ),
      (
        .left, 0.5,
        [
          "....................................151617......",
          "..................0e0f101111121314152e2f2f......",
          "........0b0c0d2526272828292a434344454647........",
          "050a243c3d3d3e5657575859595a5b5b5c5d5e5f........",
          "adb29c848585866e6f6f70717172737374757677........",
          "........b3b4b59d9e9fa0a0a1a28b8b8c8d8e8f........",
          "..................b6b7b8b9b9babbbcbda6a7a7......",
          "....................................bdbebf......",
        ]
      ),
      (
        .bottomRight, 0.6,
        [
          "....00..........................................",
          "....000102030405060708090a0b0c..................",
          "....18191a1b1b1c1d1e1f2021220b0c0e0f101113141517",
          "....30303132333435363738393a3b242526272912141517",
          "......60494a4b4c4d4e4f4f5051523b3c3d3e40292b2d2f",
          "......78797a7b646565666768696a6a5354555740422c2e",
          "......90919293939495967f7f80818282836c6d56584246",
          "......a8a9aaababacadaeafafb0b1b1b29a9b9b9c846e42",
        ]
      ),
    ]
    for (origin, progress, rows) in frames {
      #expect(
        board.sources(origin, at: progress) == decode(rows, width: 24), "\(origin) at \(progress)")
    }
    #expect(
      Board(13, 5).sources(.top, anchor: 0.25, at: 0.4)
        == decode(
          [
            "....273923181819..........",
            "....35373a2f312526........",
            "..343537393b3c3e3233......",
            "................3e3f40....",
            "..........................",
          ], width: 13))
  }

  @Test("A drawn cell keeps its style, and only the last of the panel fades", arguments: origins)
  func styles(_ origin: TransitionOrigin) {
    func changed(_ board: Board, at progress: Double) -> (same: Int, faded: Int) {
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
    let board = Board(24, 8)
    for progress in [0.9, 0.75, 0.5, 0.25, 0.05] {
      let count = changed(board, at: progress)
      #expect(count.same > 0 && count.faded == 0, "at \(progress)")
    }
    // At the very end of a removal the farthest corner is close to the point, and what is left
    // is drawn over the lower paint with partial coverage.
    let last = changed(board, at: 0.005)
    #expect(last.same == 0 && last.faded > 0)
    // A view that is smaller than that distance fades all the way.
    for progress in [0.7, 0.4, 0.1] {
      let small = changed(Board(1, 1), at: progress)
      #expect(small.same == 0 && small.faded == 1, "at \(progress)")
    }
  }

  @Test(
    "A wide character is drawn whole or as blanks, and never leaves a hole", arguments: origins)
  func wideCharacters(_ origin: TransitionOrigin) {
    let board = Board(WidePanel.width, WidePanel.height)
    var whole = 0
    var blanks = 0
    for step in 1..<32 {
      let progress = Double(step) / 32
      let label = "at \(step)/32"
      let sources = board.sources(origin, at: progress)
      let drawn = board.draw(
        WidePanel().modifier(SuckFrame(origin: origin, anchor: nil, progress: progress)))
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
          #expect(cell.style?.backgroundColor == blue, "\(label)")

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
    var whole = 0
    var blanks = 0
    // The panel is too small to fade before the last quarter of a removal.
    for step in 5..<16 {
      let progress = Double(step) / 16
      let sources = board.sources(.top, at: progress)
      let drawn = board.draw(
        subject.modifier(SuckFrame(origin: .top, anchor: nil, progress: progress)))
      for (y, row) in sources.enumerated() {
        for (x, source) in row.enumerated() {
          let cell = drawn[y + margin][x + margin]
          guard let source else {
            #expect(cell == lower)
            continue
          }
          guard source.y == 1, source.x > 0 else {
            #expect(cell.character == Array("ABCDEFGHI")[source.y == 0 ? source.x : 0])
            #expect(cell.hyperlink == nil && cell.style?.backgroundColor == blue)
            continue
          }
          #expect(cell.hyperlink == destination, "column \(x), row \(y) at \(step)/16")
          if cell.continuationLeadX != nil { continue }
          #expect(cell.style?.backgroundColor == blue)
          #expect(cell.style?.emphasis.contains(.italic) == true)
          #expect(cell.style?.underlineStyle != nil)
          if cell.spanWidth == 2 {
            #expect(cell.character == "界" && source.x % 2 == 1)
            #expect(drawn[y + margin][x + margin + 1].continuationLeadX == x + margin)
            whole += 1
          } else {
            #expect(cell.character == " ")
            blanks += 1
          }
        }
      }
    }
    #expect(whole > 0 && blanks > 0)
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
          context: ResolveContext(identity: Identity(components: ["suck"])),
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
        board.panel.modifier(SuckFrame(origin: origin, anchor: anchor, progress: progress))
      }
      return DefaultRenderer().render(
        scene, proposal: .init(width: board.size.width, height: board.size.height)
      ).rasterSurface.cells
    }
    #expect(insertion(AnyTransition(.suck), at: 400) == fixed(.bottom, nil, at: 0.5))
    #expect(insertion(AnyTransition(.suck()), at: 200) == fixed(.bottom, nil, at: 0.25))
    #expect(
      insertion(AnyTransition(.suck(from: .left, anchor: 0.25)), at: 400)
        == fixed(.left, 0.25, at: 0.5))
    #expect(
      insertion(AnyTransition(.suck(anchor: 0.75)), at: 600) == fixed(.bottom, 0.75, at: 0.75))
    #expect(
      insertion(AnyTransition(SuckTransition(from: .topRight)), at: 400)
        == fixed(.top, 1, at: 0.5))
    #expect(
      insertion(AnyTransition(SuckTransition(from: .right, anchor: 0)), at: 400)
        != fixed(.right, nil, at: 0.5))
    #expect(fixed(.bottom, nil, at: 0.5) != fixed(.bottom, nil, at: 1))
    #expect(fixed(.bottom, nil, at: 0.5) != fixed(.bottom, nil, at: 0.25))
  }
}
