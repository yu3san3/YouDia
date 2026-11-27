// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "DiagramCore",
    platforms: [
        .macOS(.v26),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "DiagramCore",
            targets: ["DiagramCore"]
        )
    ],
    targets: [
        .target(name: "DiagramCore"),
        .testTarget(
            name: "DiagramCoreTests",
            dependencies: ["DiagramCore"]
        ),
    ]
)
