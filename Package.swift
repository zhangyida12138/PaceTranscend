// swift-tools-version: 5.9
import PackageDescription

// Only Foundation-based game rules. App targets remain in the Xcode project.
let package = Package(
    name: "CultivationCore",
    platforms: [.macOS(.v13), .iOS(.v17), .watchOS(.v10)],
    targets: [
        .target(
            name: "CultivationCore",
            path: "Shared/Core",
            exclude: [
                "CultivationCopy.swift",
                "CultivationDayMetrics.swift",
                "CultivationLocalStore.swift",
                "CultivationOnboardingFlags.swift",
                "CultivationSessionEvents.swift",
                "CultivationWidgetReloader.swift",
                "CultivationWidgetStateReader.swift"
            ]
        ),
        .testTarget(
            name: "CultivationCoreTests",
            dependencies: ["CultivationCore"],
            path: "PaceTranscendTests"
        )
    ]
)
