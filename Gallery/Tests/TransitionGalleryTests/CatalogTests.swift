import Foundation
import SwiftTUI
import Testing

@testable import TransitionGallery

private struct Panel: View {
  static let width = 30, height = 8

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<Self.height, id: \.self) { row in
        Text("[" + String(repeating: String(UnicodeScalar(65 + row)!), count: Self.width - 2) + "]")
          .foregroundStyle(row.isMultiple(of: 2) ? Color.green : Color.yellow)
      }
    }
    .background(Color.blue)
  }
}

/// A panel in front of lower paint, with room around it for a transition that draws outside
/// the frame of its view.
private struct Host: View {
  static let size = CellSize(width: Panel.width + 8, height: Panel.height + 4)
  let shown: Bool
  let transition: AnyTransition

  var body: some View {
    ZStack {
      VStack(spacing: 0) {
        ForEach(0..<Self.size.height, id: \.self) { _ in
          Text(String(repeating: "·", count: Self.size.width))
        }
      }
      if shown { Panel().transition(transition) }
    }
    .frame(width: Self.size.width, height: Self.size.height)
  }
}

@MainActor
private final class Stage {
  let renderer = DefaultRenderer()
  let start = MonotonicInstant(offset: .seconds(10))
  let transition: AnyTransition

  init(_ transition: AnyTransition) {
    self.transition = transition.animation(.linear(duration: .milliseconds(800)))
  }

  func draw(_ shown: Bool, at milliseconds: Int) -> [[RasterCell]] {
    let frame = renderer.render(
      Host(shown: shown, transition: transition),
      context: ResolveContext(identity: Identity(components: ["catalog"])),
      proposal: ProposedSize(width: Host.size.width, height: Host.size.height),
      frameInstant: start.advanced(by: .milliseconds(milliseconds)))
    #expect(frame.diagnostics.runtime.issues.isEmpty)
    return frame.rasterSurface.cells
  }
}

@MainActor
@Suite("Every transition in the library")
struct CatalogTests {
  /// The name of the shortcut for a transition type: `CRTPowerTransition` has `crtPower`.
  private func shortcut(for type: String) -> String {
    let base = type.dropLast("Transition".count)
    let capitals = base.prefix { $0.isUppercase }
    let lowered = capitals.count > 1 ? capitals.dropLast() : capitals
    return lowered.lowercased() + base.dropFirst(lowered.count)
  }

  @Test("Each transition has its own file, which opens with its shortcuts, and a gallery entry")
  func sourceLayout() throws {
    let package = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let directory = package.appending(path: "Sources/SwiftTUITransitions")
    let files = try FileManager.default.contentsOfDirectory(atPath: directory.path())
      .filter { $0 != "SwiftTUITransitions.docc" }.sorted()
    let transitions = files.filter { $0.hasSuffix("Transition.swift") }
      .map { String($0.dropLast(".swift".count)) }

    // The Swift sources are flat. Two files contain shared code.
    #expect(
      Set(files).subtracting(transitions.map { $0 + ".swift" })
        == ["Support.swift", "TransitionOrigin.swift"])
    #expect(
      transitions.map(shortcut).sorted() == GalleryTransition.allCases.map { "\($0)" }.sorted())
    // The gallery lists the transitions in alphabetical order.
    let names = GalleryTransition.allCases.map(\.rawValue)
    #expect(names == names.sorted())

    for file in files {
      let type = String(file.dropLast(".swift".count))
      let name = shortcut(for: type)
      let lines = try String(contentsOf: directory.appending(path: file), encoding: .utf8)
        .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

      // A public declaration is one that creates a transition, and it has a doc comment.
      let allowed =
        transitions.contains(type)
        ? [
          "public static var \(name): Self", "public static func \(name)(",
          "public struct \(type): Transition {", "public init(",
          "public func body(content: Content, phase: TransitionPhase) -> some View {",
        ] : type == "TransitionOrigin" ? ["public enum TransitionOrigin: Sendable {"] : []
      for (index, line) in lines.enumerated() {
        let declaration = line.drop { $0 == " " }
        guard declaration.hasPrefix("public "), !declaration.hasPrefix("public import ") else {
          continue
        }
        #expect(allowed.contains { declaration.hasPrefix($0) }, "\(file): \(declaration)")
        #expect(
          index > 0 && lines[index - 1].drop { $0 == " " }.hasPrefix("///"),
          "\(file):\(index + 1) has a doc comment")
      }

      guard transitions.contains(type) else { continue }
      // The shortcuts open the file, after its imports. A file that needs C math imports the
      // C library of its platform in a conditional block.
      let code = lines.filter { line in
        let word = line.drop { $0 == " " }
        return !["import ", "public import ", "#if canImport(", "#elseif canImport(", "#endif"]
          .contains { word.hasPrefix($0) } && !word.isEmpty
      }
      #expect(code.first == "extension Transition where Self == \(type) {", "\(file)")
      #expect(lines.contains { $0.hasPrefix("  public static var \(name): Self") }, "\(file)")
      #expect(lines.contains("public struct \(type): Transition {"), "\(file)")
    }
  }

  @Test(
    "An insertion settles on the unmodified view and a removal retraces it",
    arguments: GalleryTransition.allCases)
  func roundTrip(_ entry: GalleryTransition) {
    let stage = Stage(entry.transition)
    let plain = Stage(AnyTransition(.identity))
    let absent = plain.draw(false, at: -40)
    let present = plain.draw(true, at: 0)
    #expect(present != absent)

    #expect(stage.draw(false, at: -40) == absent)
    _ = stage.draw(true, at: 0)
    let quarter = stage.draw(true, at: 200)
    let half = stage.draw(true, at: 400)
    #expect(quarter != half)
    #expect(half != present)
    #expect(half != absent)
    // At rest every glyph, color and span of the view is exactly as it is without a transition.
    #expect(stage.draw(true, at: 900) == present)

    #expect(stage.draw(false, at: 1200) == present)
    #expect(stage.draw(false, at: 1600) == half)
    #expect(stage.draw(false, at: 1800) == quarter)
    #expect(stage.draw(false, at: 2100) == absent)
  }
}
