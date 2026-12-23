// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RadioCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RadioCore", targets: ["RadioCore"])],
    targets: [
        .target(name: "RadioCore", resources: [.process("Resources")]),
        .testTarget(name: "RadioCoreTests", dependencies: ["RadioCore"]),
    ]
)
