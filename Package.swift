// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SageBar",
    platforms: [.macOS(.v14)],
    products: [.library(name: "SageBarCore", targets: ["SageBarCore"])],
    targets: [
        .target(name: "SageBarCore"),
        .testTarget(name: "SageBarCoreTests", dependencies: ["SageBarCore"])
    ]
)
