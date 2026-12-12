public import SwiftTUIViews

#if canImport(Darwin)
  import Darwin
#elseif canImport(Glibc)
  import Glibc
#elseif canImport(Android)
  import Android
#elseif canImport(Musl)
  import Musl
#elseif canImport(WASILibc)
  import WASILibc
#elseif canImport(ucrt)
  import ucrt
#endif

extension Transition where Self == ShatterTransition {
  /// A transition that assembles the view from shards that fly together like the pieces of
  /// a broken pane of glass, and breaks it apart when the view is removed.
  public static var shatter: Self { Self() }

  /// A transition that assembles the view from shards that fly together like the pieces of
  /// a broken pane of glass, and breaks it apart when the view is removed.
  ///
  /// - Parameters:
  ///   - shards: The approximate number of pieces into which the view breaks.
  ///   - seed: A value that selects the outline and the path of each shard.
  public static func shatter(shards: Int = 12, seed: UInt32 = 0) -> Self {
    Self(shards: shards, seed: seed)
  }
}

/// A transition that breaks a view into shards, like a pane of glass.
///
/// On removal the view cracks at once, along lines that run outward from a point near its
/// center. Each shard keeps the cells of its part of the view, so its text stays readable
/// while it moves. The shards fly away from that point and fall as they go. The outer
/// shards travel fastest. All of them gather speed, and they fade out toward the end. An
/// insertion plays the same frames in reverse: the shards rise and converge, and the cracks
/// between them close.
///
/// The shards travel beyond the frame of the view, as far as the edge of the enclosing
/// viewport. They are drawn over neighboring content and don't affect layout. A cell that
/// the shards have left shows whatever lies beneath the view. Where a crack separates the
/// two halves of a wide character, each half becomes a blank that keeps the colors,
/// decorations and hyperlink of the character.
///
/// The outline of the shards depends on the size of the view, on their number and on the
/// seed. The transition works that outline out once and keeps it for as long as the view
/// has the same size, so each frame only moves the shards.
///
/// ```swift
/// if showing {
///   Warning().transition(.shatter(shards: 20, seed: 7))
/// }
/// ```
public struct ShatterTransition: Transition {
  let shards: Int
  let seed: UInt32

  /// Creates a shatter transition.
  ///
  /// - Parameters:
  ///   - shards: The approximate number of pieces into which the view breaks. A small view
  ///     has fewer shards, because a shard holds at least one cell. The default is `12`, and
  ///     a value below `1` counts as `1`.
  ///   - seed: A value that selects the outline and the path of each shard. The same seed
  ///     always produces the same frames. The default is `0`.
  public init(shards: Int = 12, seed: UInt32 = 0) {
    self.shards = shards
    self.seed = seed
  }

  /// Returns `content` whole in the identity phase and fully scattered in the other phases.
  public func body(content: Content, phase: TransitionPhase) -> some View {
    content.modifier(
      ShatterFrame(shards: shards, seed: seed, progress: phase.isIdentity ? 1 : 0))
  }
}

struct ShatterFrame: ViewModifier, Animatable {
  let shards: Int
  let seed: UInt32
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let sample = unit(progress)
    return content.layerEffect(
      ShatterKernel(shards: max(1, shards), seed: seed, progress: sample),
      maxSampleOffset: .layerBounds, isEnabled: sample < 1)
  }
}

/// Prepares the shader of one frame.
///
/// The state of the kernel is the pane: the outline of the shards for a view of one size.
/// SwiftTUI keeps it between frames, so the kernel builds it again only when the view
/// changes size.
struct ShatterKernel: CellPreparedLayerKernel {
  /// The part of a removal at which the shards start to fade.
  private static let fadeStart = 0.6

  let shards: Int
  let seed: UInt32
  let progress: Double

  func makeState() -> ShatterPane? { nil }

  func prepare(
    _ state: inout ShatterPane?, source: CellLayer, context: CellPreparationContext
  ) -> CellLayerShader {
    let bounds = context.geometry.sourceBounds
    let pane: ShatterPane
    if let kept = state, kept.size == bounds.size, kept.count == shards, kept.seed == seed {
      pane = kept
    } else {
      pane = ShatterPane(size: bounds.size, count: shards, seed: seed)
      state = pane
    }
    let removal = 1 - progress
    let places = pane.places(at: removal, origin: bounds.origin)
    let coverage = 1 - unit((removal - Self.fadeStart) / (1 - Self.fadeStart))
    return CellLayerShader { point, source, _ in
      movedSample(at: point, in: source, coverage: coverage) { places[$0] }
    }
    .drawing(in: .viewport)
  }
}

/// The shards of a view of one size.
///
/// Cracks run outward from a point of impact near the center of the view and divide it into
/// sectors, and one or two cracks across each sector divide it into rings. A shard is the
/// part of one sector in one ring. Angles and distances count a row as two columns, so the
/// cracks are straight on screen.
struct ShatterPane: Sendable {
  /// The height of a row in columns.
  private static let aspect = 2.0

  /// The path of one shard.
  struct Shard: Sendable {
    /// The direction from the point of impact to the middle of the shard: the columns and
    /// the rows that the shard moves for each column of its travel.
    var x = 0.0
    var y = 0.0
    /// The distance of the middle of the shard from the point of impact, in columns.
    var distance = 0.0
    /// How fast the shard travels and falls, as multiples of the common speeds.
    var speed = 1.0
    var weight = 1.0
  }

  let size: CellSize
  let count: Int
  let seed: UInt32
  /// The shard that holds each cell, in reading order.
  let owners: [Int]
  let shards: [Shard]

  /// Creates a pane from shards that are already worked out.
  init(size: CellSize, count: Int, seed: UInt32, owners: [Int], shards: [Shard] = []) {
    self.size = size
    self.count = count
    self.seed = seed
    self.owners = owners
    self.shards = shards
  }

  init(size: CellSize, count: Int, seed: UInt32) {
    self.size = size
    self.count = count
    self.seed = seed
    let width = max(0, size.width)
    let height = max(0, size.height)
    guard width > 0, height > 0 else {
      owners = []
      shards = []
      return
    }
    var draws: UInt32 = 0
    func random() -> Double {
      defer { draws &+= 1 }
      return Double(SplitMix32.fraction(seed: seed, index: draws))
    }

    let rings = count >= 24 ? 3 : count >= 6 ? 2 : 1
    let sectors = max(1, Int((Double(count) / Double(rings)).rounded(.up)))
    let impact = (
      x: Double(width) * (0.35 + 0.3 * random()),
      y: Self.aspect * Double(height) * (0.35 + 0.3 * random())
    )
    var reach = 0.0
    for corner in 0..<4 {
      let x = (corner % 2 == 0 ? 0 : Double(width)) - impact.x
      let y = (corner < 2 ? 0 : Self.aspect * Double(height)) - impact.y
      reach = max(reach, (x * x + y * y).squareRoot())
    }
    // Each sector starts at an uneven angle, and each of its rings ends at an uneven distance.
    let turn = 2 * Double.pi
    let first = turn * random()
    let starts = (0..<sectors).map {
      turn * (Double($0) + 0.6 * (random() - 0.5)) / Double(sectors)
    }
    let ends = (0..<sectors).map { _ in
      (1..<rings).map { reach * Double($0) / Double(rings) * (0.55 + 0.3 * random()) }
    }

    var owners: [Int] = []
    owners.reserveCapacity(width * height)
    var sums = Array(repeating: (x: 0.0, y: 0.0, cells: 0.0), count: sectors * rings)
    for row in 0..<height {
      for column in 0..<width {
        let x = Double(column) + 0.5 - impact.x
        let y = Self.aspect * (Double(row) + 0.5) - impact.y
        var angle = (atan2(y, x) - first).truncatingRemainder(dividingBy: turn)
        if angle < 0 { angle += turn }
        if angle < starts[0] { angle += turn }
        let sector = starts.lastIndex { $0 <= angle } ?? 0
        let distance = (x * x + y * y).squareRoot()
        let ring = ends[sector].firstIndex { distance < $0 } ?? rings - 1
        let owner = sector * rings + ring
        owners.append(owner)
        sums[owner].x += x
        sums[owner].y += y
        sums[owner].cells += 1
      }
    }
    self.owners = owners
    shards = sums.map { sum in
      var shard = Shard(speed: 0.85 + 0.3 * random(), weight: 0.7 + 0.6 * random())
      guard sum.cells > 0 else { return shard }
      let x = sum.x / sum.cells
      let y = sum.y / sum.cells
      shard.distance = (x * x + y * y).squareRoot()
      (shard.x, shard.y) =
        shard.distance > 0.01
        ? (x / shard.distance, y / shard.distance / Self.aspect) : (0, -1 / Self.aspect)
      return shard
    }
  }

  /// The number of columns and rows by which each shard has moved at a moment of a removal.
  ///
  /// The shards jump apart by the width of a crack at the start. From there they gather
  /// speed and fall. A shard that is farther from the point of impact travels faster, so the
  /// shards spread out and don't overtake each other.
  func offsets(at removal: Double) -> [CellPoint] {
    guard removal > 0 else { return Array(repeating: .zero, count: shards.count) }
    let pace = removal * removal
    let fall = (2 + 0.5 * Double(size.height)) * pace
    return shards.map { shard in
      let travel = (1.2 + (6 + 1.6 * shard.distance) * pace) * shard.speed
      return CellPoint(
        x: Int((shard.x * travel).rounded()),
        y: Int((shard.y * travel + fall * shard.weight).rounded()))
    }
  }

  /// The cell of the view that is drawn at each position, at a moment of a removal.
  /// `origin` is the upper-left corner of the view. Where two shards overlap, the one that
  /// holds the later cell in reading order lies on top.
  func places(at removal: Double, origin: CellPoint) -> [CellPoint: CellPoint] {
    let offsets = offsets(at: removal)
    var places: [CellPoint: CellPoint] = [:]
    places.reserveCapacity(owners.count)
    for (index, owner) in owners.enumerated() {
      let cell = CellPoint(x: origin.x + index % size.width, y: origin.y + index / size.width)
      let offset = offsets[owner]
      places[CellPoint(x: cell.x + offset.x, y: cell.y + offset.y)] = cell
    }
    return places
  }
}
