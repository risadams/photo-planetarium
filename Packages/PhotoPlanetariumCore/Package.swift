// swift-tools-version: 6.2
import PackageDescription

// The layout math runs over every photo on every animated frame, so it's optimized even in debug builds.
let fast: [SwiftSetting] = [.unsafeFlags(["-O"], .when(configuration: .debug))]

let package = Package(
    name: "PhotoPlanetariumCore",
    platforms: [.visionOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "PhotoPlanetariumCore", targets: ["PhotoPlanetariumCore"]),
        .library(name: "PhotoPlanetariumSamples", targets: ["PhotoPlanetariumSamples"]),
    ],
    targets: [
        .target(name: "PhotoPlanetariumCore", swiftSettings: fast),
        .target(name: "PhotoPlanetariumSamples", dependencies: ["PhotoPlanetariumCore"], swiftSettings: fast),
        .executableTarget(name: "seed-photos", dependencies: ["PhotoPlanetariumCore", "PhotoPlanetariumSamples"]),
        .testTarget(name: "PhotoPlanetariumCoreTests", dependencies: ["PhotoPlanetariumCore", "PhotoPlanetariumSamples"], swiftSettings: fast),
    ]
)
