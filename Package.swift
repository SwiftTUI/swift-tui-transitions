// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "swift-tui-transitions",
  platforms: [.macOS(.v15), .iOS(.v18)],
  products: [
    .library(name: "SwiftTUITransitions", targets: ["SwiftTUITransitions"]),
    .executable(name: "transition-gallery", targets: ["TransitionGallery"]),
  ],
  dependencies: [
    .package(url: "https://github.com/SwiftTUI/swift-tui.git", branch: "1.0.0-dev"),
    .package(url: "https://github.com/swiftlang/swift-docc-plugin.git", from: "1.5.0"),
  ],
  targets: [
    .target(
      name: "SwiftTUITransitions",
      dependencies: [.product(name: "SwiftTUIViews", package: "swift-tui")]),
    .executableTarget(
      name: "TransitionGallery",
      dependencies: ["SwiftTUITransitions", .product(name: "SwiftTUI", package: "swift-tui")]),
    .testTarget(
      name: "SwiftTUITransitionsTests",
      dependencies: [
        "SwiftTUITransitions", "TransitionGallery",
        .product(name: "SwiftTUI", package: "swift-tui"),
        .product(name: "SwiftTUITestSupport", package: "swift-tui"),
      ]),
  ]
)
