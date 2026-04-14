// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HomePulse",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "HomePulse", targets: ["HomePulse"])
    ],
    targets: [
        .executableTarget(
            name: "HomePulse",
            path: "Sources/HomePulse"
        ),
        .testTarget(
            name: "HomePulseTests",
            dependencies: ["HomePulse"],
            path: "Tests/HomePulseTests"
        )
    ]
)
