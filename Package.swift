// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ytms",
    platforms: [
        .macOS(.v26)
    ],
    targets: [
        // Everything that talks to YouTube Music. No UI, so `swift test` runs without the app.
        .target(name: "YTMKit", resources: [.copy("Resources/ejs")]),
        .executableTarget(
            name: "ytms",
            dependencies: ["YTMKit"]
        ),
        .testTarget(
            name: "ytmsTests",
            dependencies: ["ytms", "YTMKit"]
        ),
        .testTarget(
            name: "YTMKitTests",
            dependencies: ["YTMKit"],
            resources: [.copy("Fixtures")]
        )
    ]
)
