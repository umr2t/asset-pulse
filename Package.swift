// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AssetPulse",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "AssetPulse", targets: ["AssetPulse"]),
        .executable(name: "AssetPulseWidget", targets: ["AssetPulseWidget"])
    ],
    targets: [
        .executableTarget(
            name: "AssetPulse",
            path: "Sources/AssetPulse"
        ),
        .executableTarget(
            name: "AssetPulseWidget",
            path: "Sources/AssetPulseWidget"
        )
    ]
)
