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
        ),
        .library(
            name: "OuDiaRouteConversion",
            targets: ["OuDiaRouteConversion"]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/yu3san3/OuDiaKit.git",
            branch: "feature/lossless-file-format"
        )
    ],
    targets: [
        .target(name: "DiagramCore"),
        .target(
            name: "OuDiaRouteConversion",
            dependencies: [
                "DiagramCore",
                .product(name: "OuDiaFileFormat", package: "OuDiaKit"),
            ]
        ),
        .testTarget(
            name: "DiagramCoreTests",
            dependencies: ["DiagramCore"]
        ),
        .testTarget(
            name: "OuDiaRouteConversionTests",
            dependencies: [
                "OuDiaRouteConversion",
                "DiagramCore",
            ],
            resources: [.copy("Fixtures")]
        ),
    ]
)
