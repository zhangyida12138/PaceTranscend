import Foundation

// MARK: - App Group 与存档路径（Store / Widget / 扩展共用）

public enum CultivationPersistence {
    public static let appGroupIdentifier = "group.com.pacetranscend.PaceTranscend"
    public static let stateFileName = "cultivation_state.json"

    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .autoupdatingCurrent
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    public static func dayKey(for date: Date = Date()) -> String {
        dayKeyFormatter.string(from: date)
    }

    public static func stateFileURL() -> URL? {
        #if canImport(Darwin)
        if let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupIdentifier
        ) {
            return container
                .appendingPathComponent("Library/Application Support", isDirectory: true)
                .appendingPathComponent(stateFileName, isDirectory: false)
        }
        #endif
        #if os(iOS)
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(stateFileName)
        #elseif os(watchOS)
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(stateFileName)
        #else
        return nil
        #endif
    }

    public static func loadStateData() -> Data? {
        guard let url = stateFileURL() else { return nil }
        return try? Data(contentsOf: url)
    }

    public static func writeStateData(_ data: Data, to location: URL? = stateFileURL()) throws {
        guard let url = location else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: [.atomic])
    }
}

// MARK: - 进度与待劫（Widget 与 UI 共用）

public enum CultivationProgressResolver {
    public static func isAwaitingTribulation(
        major: Int = 1,
        minor: Int,
        experience: Double,
        expRequired: Double,
        storedFlag: Bool
    ) -> Bool {
        guard major < CultivationCurve.maxMajor else { return false }
        guard minor >= 4 else { return false }
        if storedFlag { return true }
        return experience >= expRequired
    }

    public static func progressFraction(
        experience: Double,
        expRequired: Double,
        awaitingTribulation: Bool
    ) -> Double {
        if awaitingTribulation { return 1 }
        guard expRequired > 0 else { return 0 }
        return min(1, max(0, experience / expRequired))
    }
}
