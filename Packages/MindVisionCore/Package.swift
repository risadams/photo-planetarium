// swift-tools-version: 6.2
import PackageDescription

// The layout math runs over every photo on every animated frame, so it's optimized even in debug builds.
let fast: [SwiftSetting] = [.unsafeFlags(["-O"], .when(configuration: .debug))]

let package = Package(
    name: "MindVisionCore",
    platforms: [.visionOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "MindVisionCore", targets: ["MindVisionCore"]),
        .library(name: "MindVisionSamples", targets: ["MindVisionSamples"]),
    ],
    targets: [
        .target(name: "MindVisionCore", swiftSettings: fast),
        .target(name: "MindVisionSamples", dependencies: ["MindVisionCore"], swiftSettings: fast),
        .executableTarget(name: "seed-photos", dependencies: ["MindVisionCore", "MindVisionSamples"]),
        .testTarget(name: "MindVisionCoreTests", dependencies: ["MindVisionCore", "MindVisionSamples"], swiftSettings: fast),
    ]
)
