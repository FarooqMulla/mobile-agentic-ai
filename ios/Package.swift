// swift-tools-version: 6.0
import PackageDescription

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
            name: "MobileAgenticAI"
        ),
        .testTarget(
            name: "MobileAgenticAITests",
            dependencies: ["MobileAgenticAI"]
        )
    ]
)
