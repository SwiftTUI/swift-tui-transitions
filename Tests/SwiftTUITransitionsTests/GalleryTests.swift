import SwiftTUI
@_spi(Testing) import SwiftTUITestSupport
import Testing

@testable import TransitionGallery

@MainActor
struct GalleryTests {
  @Test("Space plays the perimeter before the departures appear")
  func marqueeInGallery() throws {
    let terminal = try RunLoopTestHarness(size: CellSize(width: 62, height: 20)) {
      GalleryScreen(initial: .marqueeTrace)
    }
    defer { terminal.shutdown() }
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(264))
    #expect(terminal.lines.contains { $0.contains("╶") })
    #expect(!terminal.lines.contains { $0.contains("NIGHT SERVICE") })
    try terminal.advance(by: .seconds(1))
    #expect(terminal.lines.contains { $0.contains("NIGHT SERVICE") })
    try terminal.press(KeyPress(.space))
    try terminal.advance(by: .milliseconds(800))
    #expect(terminal.lines.contains { $0.contains("╶") })
    #expect(!terminal.lines.contains { $0.contains("NIGHT SERVICE") })
    try terminal.advance(by: .seconds(1))
    #expect(!terminal.lines.contains { $0.contains("╶") })
    try terminal.press(KeyPress(.arrowRight))
    #expect(terminal.lines.contains { $0.contains("Paper feed") })
  }
}
