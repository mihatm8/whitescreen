// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Whitescreen",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Whitescreen", targets: ["Whitescreen"]),
        .library(name: "WhiteLightCore", targets: ["WhiteLightCore"])
    ],
    targets: [
        .target(name: "WhiteLightCore"),
        .executableTarget(name: "Whitescreen", dependencies: ["WhiteLightCore"]),
        .testTarget(name: "WhiteLightCoreTests", dependencies: ["WhiteLightCore"])
    ],
    swiftLanguageModes: [.v5]
)
