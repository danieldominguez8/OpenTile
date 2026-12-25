// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "OpenTile", platforms: [.macOS(.v13)], targets: [
    .target(name: "Layout"),
    .executableTarget(name: "OpenTile", dependencies: ["Layout"]),
    .testTarget(name: "OpenTileTests", dependencies: ["OpenTile"]),
    .testTarget(name: "LayoutTests", dependencies: ["Layout"])
])
