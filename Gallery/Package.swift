// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "TransitionGallery",
  platforms: [.macOS(.v15), .iOS(.v18)],
  products: [.executable(name: "transition-gallery", targets: ["TransitionGallery"])],
  dependencies: [
    .package(name: "swift-tui-transitions", path: ".."),
    .package(url: "https://github.com/SwiftTUI/swift-tui.git", exact: "1.0.0-alpha.4"),
    .package(url: "https://github.com/SwiftTUI/swift-tui-core.git", exact: "1.0.0-alpha.5"),
  ],
  targets: [
    .executableTarget(
      name: "TransitionGallery",
      dependencies: [
        .product(name: "SwiftTUITransitions", package: "swift-tui-transitions"),
        .product(name: "SwiftTUI", package: "swift-tui"),
      ]),
    .testTarget(
      name: "TransitionGalleryTests",
      dependencies: [
        "TransitionGallery",
        .product(name: "SwiftTUITransitions", package: "swift-tui-transitions"),
        .product(name: "SwiftTUI", package: "swift-tui"),
        .product(name: "SwiftTUITestSupport", package: "swift-tui-core"),
      ]),
  ]
)
