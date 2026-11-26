import SwiftTUIViews

// Helpers shared by the transitions in this package. Nothing here is public.

// MARK: - Progress

/// Clamps a progress value to `0...1`.
func unit(_ value: Double) -> Double { min(1, max(0, value)) }

// MARK: - Unit-rectangle geometry

// Shape paths use SwiftTUI's unit rectangle. Keeping every threshold relative to the two axes
// means that a resize doesn't change the order in which a shape reveals its content.
extension Rect {
  /// The part of this rectangle selected by a rectangle in unit coordinates.
  func region(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
    Rect(
      origin: Point(x: origin.x + x * size.width, y: origin.y + y * size.height),
      size: Size(width: width * size.width, height: height * size.height))
  }

  /// A closed polygon through points in unit coordinates.
  func polygon(_ points: [(Double, Double)]) -> Path {
    Path { path in
      for (index, pair) in points.enumerated() {
        let point = Point(x: origin.x + pair.0 * size.width, y: origin.y + pair.1 * size.height)
        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      path.close()
    }
  }
}

// MARK: - Seeded values

/// A repeatable value in `0..<1` for one cell and one seed.
///
/// This is 's coordinate hash. It returns the high 53 bits of the mixed word.
func cellHash(at point: CellPoint, seed: UInt32) -> Double {
  let x = UInt64(truncatingIfNeeded: point.x)
  let y = UInt64(truncatingIfNeeded: point.y)
  var bits =
    (x &* 0x9e37_79b9_7f4a_7c15) ^ (y &* 0xc2b2_ae3d_27d4_eb4f)
    ^ (UInt64(seed) &* 0x1656_67b1_9e37_79f9)
  bits = (bits ^ (bits >> 33)) &* 0xff51_afd7_ed55_8ccd
  bits = (bits ^ (bits >> 33)) &* 0xc4ce_b9fe_1a85_ec53
  bits ^= bits >> 33
  return Double(bits >> 11) / 9_007_199_254_740_992
}

/// The random sequence that FX draws from.
///
/// SplitMix32 has additive state, so a value can be read at any index. Each frame reproduces the
/// sequence of the reference iterator without replaying it.
enum SplitMix32 {
  static func word(seed: UInt32, index: UInt32) -> UInt32 {
    var z = seed &+ ((index &+ 1) &* 0x9e37_79b9)
    z = (z ^ (z >> 15)) &* 0x85eb_ca6b
    z = (z ^ (z >> 13)) &* 0xc2b2_ae35
    return z ^ (z >> 16)
  }

  /// The value at `index` as a fraction in `0..<1`.
  static func fraction(seed: UInt32, index: UInt32) -> Float {
    Float(bitPattern: 0x3f80_0000 | (word(seed: seed, index: index) >> 9)) - 1
  }
}

// MARK: - Paint

extension CellPaint {
  /// This paint with no coverage, so the cell shows whatever lies beneath the view.
  var hidden: CellPaint {
    var paint = self
    paint.coverage = 0
    return paint
  }
}

/// Interpolates between two colors in sRGB.
///
/// This is 's mixer. It truncates the fraction to 1/1024 and rounds each interpolated
/// eight-bit channel.
func mix(_ from: Color, _ to: Color, amount: Double) -> Color {
  let fraction = (unit(amount) * 1024).rounded(.down) / 1024
  if fraction == 0 { return from }
  if fraction == 1 { return to }
  let a = from.profile == .sRGB ? from : from.converted(to: .sRGB)
  let b = to.profile == .sRGB ? to : to.converted(to: .sRGB)
  func channel(_ x: Double, _ y: Double) -> Double {
    let first = (unit(x) * 255).rounded()
    let last = (unit(y) * 255).rounded()
    return (first + (last - first) * fraction).rounded() / 255
  }
  return Color(
    red: channel(a.red, b.red), green: channel(a.green, b.green), blue: channel(a.blue, b.blue))
}

// MARK: - Moved cells

/// Draws one cell of a view whose cells a transition has moved.
///
/// `origin` returns the cell of the unmodified view that is drawn at a position, or `nil` for a
/// position that shows whatever lies beneath the view. A wide glyph is drawn whole where all of
/// its columns are drawn in order, in adjacent cells. Elsewhere each of its columns becomes a
/// one-cell blank that keeps the paint, decorations and hyperlink of the glyph. `coverage`
/// scales the opacity of the cell.
func movedSample(
  at point: CellPoint, in source: CellLayer, coverage: Double,
  from origin: (CellPoint) -> CellPoint?
) -> CellSample {
  guard let from = origin(point) else { return .empty }
  func keeps(width: Int, at lead: CellPoint, from leadSource: CellPoint) -> Bool {
    (0..<width).allSatisfy {
      origin(CellPoint(x: lead.x + $0, y: lead.y))
        == CellPoint(x: leadSource.x + $0, y: leadSource.y)
    }
  }
  var glyph: CellGlyph
  switch source.sample(at: from) {
  case .empty:
    return .empty
  case .glyph(let sampled):
    glyph = sampled
    if glyph.width > 1, !keeps(width: glyph.width, at: point, from: from) {
      glyph.character = " "
    }
  case .continuation(let back):
    guard let owner = source.glyph(occupying: from) else { return .empty }
    let lead = CellPoint(x: point.x - back, y: point.y)
    let leadSource = CellPoint(x: from.x - back, y: from.y)
    if keeps(width: owner.width, at: lead, from: leadSource) {
      return .continuation(columnsBack: back)
    }
    // The lead of a wide glyph supplies the style of both of its blanks.
    glyph = owner
    glyph.character = " "
  }
  glyph.paint.coverage *= coverage
  return .glyph(glyph)
}

// MARK: - Lower paint

/// Writes one column of a view over the paint beneath it.
///
/// `contribution` returns what the view draws at a position. A written glyph replaces the glyph
/// it covers. When it covers one column of a wide lower glyph, the other column becomes a
/// one-cell blank that keeps the paint, decorations and hyperlink of the lower glyph.
func writeOverLowerPaint(
  at point: CellPoint, backdrop: CellLayer,
  contribution: (CellPoint) -> CellCompositeResult
) -> CellCompositeResult {
  let here = contribution(point)
  if case .replace(.glyph) = here { return here }
  guard var lower = backdrop.glyph(occupying: point), lower.width > 1 else { return here }
  let lead: Int
  if case .continuation(let back) = backdrop.sample(at: point) {
    lead = point.x - back
  } else {
    lead = point.x
  }
  for x in lead..<(lead + lower.width) where x != point.x {
    let neighbor = CellPoint(x: x, y: point.y)
    if case .replace(.glyph(let replacement)) = contribution(neighbor),
      x > point.x || replacement.width <= point.x - x
    {
      lower.character = " "
      return .replace(.glyph(lower))
    }
    // A wide glyph whose lead is one column outside the lower glyph can overlap it with a
    // tail. Both the tail and the lead of that glyph are sampled.
    if case .replace(.continuation(let back)) = contribution(neighbor),
      x - back > point.x || x < point.x
    {
      lower.character = " "
      return .replace(.glyph(lower))
    }
  }
  return here
}
