// swift-tools-version: 6.0
import PackageDescription

// Root manifest so the package can be added by URL with Swift Package Manager.
// The sources live in ios/; ios/Package.swift is kept for local development there.

let package = Package(
    name: "MobileAgenticAI",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MobileAgenticAI",
            targets: ["MobileAgenticAI"]
        )
    ],
    targets: [
        .target(
            name: "MobileAgenticAI",
            path: "ios/Sources/MobileAgenticAI"
        ),
        .testTarget(
            name: "MobileAgenticAITests",
            dependencies: ["MobileAgenticAI"],
            path: "ios/Tests/MobileAgenticAITests"
        )
    ]
)
