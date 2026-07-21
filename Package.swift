// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AssetPulse",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "AssetPulse", targets: ["AssetPulse"])
    ],
    targets: [
        .executableTarget(
            name: "AssetPulse",
            path: "Sources/AssetPulse"
        )
    ]
)
