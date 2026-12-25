// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("ExistentialAny"),
]

let package = Package(
    name: "NotchIsland",
    platforms: [.macOS("27.0")],
    products: [
        .executable(name: "NotchIsland", targets: ["NotchIsland"]),
    ],
    dependencies: [
        // Crashes, hangs and errors (About ▸ Diagnostics, only when the user turned it on).
        .package(url: "https://github.com/getsentry/sentry-cocoa.git", from: "9.30.0"),
    ],
    targets: [
        .target(
            name: "NotchIslandKit",
            dependencies: [.product(name: "Sentry", package: "sentry-cocoa")],
            swiftSettings: swiftSettings,
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Accelerate"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("QuickLookThumbnailing"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("EventKit"),
                .linkedFramework("Contacts"),
                .linkedFramework("Quartz"),
                .linkedFramework("ScreenCaptureKit"),
            ]
        ),
        .executableTarget(
            name: "NotchIsland",
            dependencies: ["NotchIslandKit"],
            swiftSettings: swiftSettings
        ),
        // What Claude Code's hooks run (Live Activities ▸ Coding Agents): small, no frameworks, in the bundle's Helpers.
        .executableTarget(
            name: "NotchIslandAgentHook",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "NotchIslandKitTests",
            dependencies: ["NotchIslandKit", "NotchIslandAgentHook"],
            exclude: ["Snapshots"],
            swiftSettings: swiftSettings
        ),
    ]
)
