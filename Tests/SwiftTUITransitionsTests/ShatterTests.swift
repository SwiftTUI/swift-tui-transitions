import SwiftTUIRuntime
import Testing

@testable import SwiftTUITransitions

@MainActor
@Suite("The shatter transition")
struct ShatterTests {
  private let field = Field(
    panel: .init(width: 24, height: 6), margin: .init(width: 10, height: 5))

  private func pane(_ count: Int = 12, seed: UInt32 = 7) -> ShatterPane {
    ShatterPane(size: field.panelSize, count: count, seed: seed)
  }

  private func draw(at progress: Double, shards: Int = 12, seed: UInt32 = 7) -> [[RasterCell]] {
    field.draw(
      field.panel.modifier(ShatterFrame(shards: shards, seed: seed, progress: progress)))
  }

  @Test("The pane divides every cell among about as many shards as were asked for")
  func partition() {
    let cells = field.panelSize.width * field.panelSize.height
    for count in [1, 2, 5, 12, 30] {
      let owners = pane(count).owners
      #expect(owners.count == cells)
      let used = Set(owners).count
      #expect(used >= max(1, count / 2) && used <= count + 2, "\(used) shards for \(count)")
      #expect(owners.allSatisfy { pane(count).shards.indices.contains($0) })
    }
    #expect(pane(seed: 7).owners == pane(seed: 7).owners)
    #expect(pane(seed: 7).owners != pane(seed: 8).owners)
    // A view with no cells has no shards.
    #expect(ShatterPane(size: .init(width: 0, height: 4), count: 12, seed: 7).owners.isEmpty)
  }

  @Test("Each shard moves in one piece, away from the point of impact, and the rest is lower paint")
  func rigidShards() {
    let pane = pane()
    let width = field.panelSize.width
    for progress in [0.95, 0.8, 0.6, 0.4, 0.2] {
      let frame = field.shown(in: draw(at: progress))
      let offsets = pane.offsets(at: 1 - progress)
      var seen: Set<CellPoint> = []
      for point in field.points {
        guard let source = frame[point.y][point.x].panel else {
          #expect(frame[point.y][point.x] == .lower(point), "\(point) at \(progress)")
          continue
        }
        let offset = offsets[pane.owners[source.y * width + source.x]]
        #expect(
          CellPoint(x: point.x - field.inset.x - source.x, y: point.y - field.inset.y - source.y)
            == offset, "\(point) at \(progress)")
        #expect(seen.insert(source).inserted, "\(source) is drawn once at \(progress)")
      }
      #expect(!seen.isEmpty, "at \(progress)")
    }
    // A shard travels farther as the removal goes on.
    let near = pane.offsets(at: 0.3)
    let far = pane.offsets(at: 0.9)
    #expect(zip(near, far).allSatisfy { abs($0.x) <= abs($1.x) })
    #expect(zip(near, far).contains { abs($0.x) + 4 < abs($1.x) })
  }

  @Test("The view cracks by a cell at the start of a removal and is whole at rest")
  func cracks() {
    let plain = field.draw(field.panel)
    #expect(draw(at: 1) == plain)
    let offsets = pane().offsets(at: 0.001)
    #expect(offsets.allSatisfy { abs($0.x) <= 2 && abs($0.y) <= 1 })
    #expect(offsets.contains { $0 != .zero })
    #expect(pane().offsets(at: 0).allSatisfy { $0 == .zero })
    let cracked = field.shown(in: draw(at: 0.999))
    #expect(draw(at: 0.999) != plain)
    // Most of the view is still inside its frame, and lower paint shows through the cracks.
    let inside = field.points.filter { field.frame.contains($0) }
    let kept = inside.count { cracked[$0.y][$0.x].panel != nil }
    #expect(kept < inside.count && kept > inside.count / 2)
  }

  @Test("The shards leave the frame of the view and fade toward the end")
  func flight() {
    let drawn = draw(at: 0.5)
    let frame = field.shown(in: drawn)
    let outside = field.points.filter {
      !field.frame.contains($0) && frame[$0.y][$0.x].panel != nil
    }
    #expect(!outside.isEmpty)
    // A shard is opaque until it starts to fade.
    #expect(outside.allSatisfy { drawn[$0.y][$0.x].style?.backgroundColor == boardBlue })

    let late = draw(at: 0.2)
    let faded = field.points.filter { field.shown(in: late)[$0.y][$0.x].panel != nil }
    #expect(!faded.isEmpty)
    #expect(faded.allSatisfy { late[$0.y][$0.x].style?.backgroundColor != boardBlue })
    #expect(field.shown(in: draw(at: 0)).joined().allSatisfy { $0.panel == nil })
  }

  @Test("The seed and the number of shards select the frames")
  func options() {
    #expect(draw(at: 0.6, seed: 7) == draw(at: 0.6, seed: 7))
    #expect(draw(at: 0.6, seed: 7) != draw(at: 0.6, seed: 8))
    #expect(draw(at: 0.6, shards: 12) != draw(at: 0.6, shards: 4))
    // A number below one counts as one shard, which moves the view in one piece.
    #expect(draw(at: 0.6, shards: 0) == draw(at: 0.6, shards: 1))
    let whole = field.shown(in: draw(at: 0.6, shards: 1))
    let sources = field.points.compactMap { point in
      whole[point.y][point.x].panel.map { CellPoint(x: point.x - $0.x, y: point.y - $0.y) }
    }
    #expect(sources.count == field.panelSize.width * field.panelSize.height)
    #expect(Set(sources).count == 1)
  }

  @Test("The kernel keeps its pane between frames and builds another for a new size")
  func keptPane() {
    func prepare(_ state: inout ShatterPane?, size: CellSize, progress: Double) {
      let bounds = CellRect(origin: .zero, size: size)
      let geometry = CellEffectContext(
        sourceBounds: bounds, outputBounds: bounds, viewport: bounds, originInRoot: .zero,
        appearance: .fallback)
      _ = ShatterKernel(shards: 12, seed: 7, progress: progress).prepare(
        &state, source: CellEffectBuffer(bounds: bounds).snapshot(),
        context: .init(
          geometry: geometry, elapsed: .zero, delta: .zero, previousSourceBounds: nil))
    }
    var state = ShatterKernel(shards: 12, seed: 7, progress: 0.5).makeState()
    #expect(state == nil)
    prepare(&state, size: field.panelSize, progress: 0.5)
    #expect(state?.size == field.panelSize)
    #expect(state?.owners == pane().owners)
    // A marked pane survives a frame of the same size.
    state = ShatterPane(size: field.panelSize, count: 12, seed: 7, owners: [])
    prepare(&state, size: field.panelSize, progress: 0.4)
    #expect(state?.owners.isEmpty == true)
    prepare(&state, size: .init(width: 10, height: 3), progress: 0.4)
    #expect(state?.owners.count == 30)
  }

  @Test("Wide characters stay whole inside a shard and become blanks across a crack")
  func wideGlyphs() {
    for progress in [0.999, 0.9, 0.7, 0.5, 0.3] {
      let scene = ZStack {
        Text(String(repeating: "·", count: WidePanel.width + 8))
        WidePanel().modifier(ShatterFrame(shards: 12, seed: 7, progress: progress))
      }
      let frame = DefaultRenderer().render(
        scene, proposal: .init(width: WidePanel.width + 8, height: WidePanel.height + 4))
      #expect(frame.diagnostics.runtime.issues.isEmpty)
      expectWholeGlyphs(in: frame.rasterSurface.cells, "at \(progress)")
    }
  }
}
