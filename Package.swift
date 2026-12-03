// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NonoScript",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .tvOS(.v16),
        .watchOS(.v9),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "NonoScript",
            targets: ["NonoScript"]
        ),
    ],
    targets: [
        .target(
            name: "NonoScript",
            path: "Sources/NonoScript"
        ),
        .testTarget(
            name: "NonoScriptTests",
            dependencies: ["NonoScript"],
            path: "Tests/NonoScriptTests"
        ),
    ]
)
