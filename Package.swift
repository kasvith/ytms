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
        // What the app and its desktop widgets share: the snapshot it writes for them, their buttons' intents.
        .target(name: "WidgetShared"),
        .executableTarget(
            name: "ytms",
            dependencies: ["YTMKit", "WidgetShared"]
        ),
        // The desktop widgets: package.sh wraps the binary as Contents/PlugIns/ytmsWidgets.appex. An app
        // extension starts in Foundation's NSExtensionMain, as Xcode links one (its LD_ENTRY_POINT).
        .executableTarget(
            name: "ytmsWidgets",
            dependencies: ["WidgetShared"],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]
        ),
        .testTarget(
            name: "ytmsTests",
            dependencies: ["ytms", "YTMKit", "WidgetShared"]
        ),
        .testTarget(
            name: "YTMKitTests",
            dependencies: ["YTMKit"],
            resources: [.copy("Fixtures")]
        )
    ]
)
