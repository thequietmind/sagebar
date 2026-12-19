// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SageBar",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "SageBar", targets: ["SageBar"])],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0")
    ],
    targets: [
        .target(name: "SageBarCore"),
        .executableTarget(
            name: "SageBar",
            dependencies: ["SageBarCore", .product(name: "Sparkle", package: "Sparkle")],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "SageBarCoreTests", dependencies: ["SageBarCore"])
    ]
)
