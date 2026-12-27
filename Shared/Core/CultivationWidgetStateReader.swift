import Foundation

/// 表盘复杂功能只读修为快照（从 App Group JSON 读取，无 HealthKit）。
public struct CultivationWidgetState: Sendable, Equatable {
    public var major: Int
    public var minor: Int
    public var experience: Double
    public var awaitingTribulation: Bool
    public var progressPercent: Int
    public var majorTitle: String
    public var minorTitle: String
    public var symbolName: String

    public var inlineText: String {
        if awaitingTribulation { return "\(majorTitle) 待劫" }
        return "\(majorTitle) \(progressPercent)%"
    }

    public var compactPercentText: String {
        awaitingTribulation ? "劫" : "\(progressPercent)"
    }

    public static let placeholder = CultivationWidgetState(
        major: 2,
        minor: 2,
        experience: 420,
        awaitingTribulation: false,
        progressPercent: 42,
        majorTitle: "筑基培元",
        minorTitle: "中期",
        symbolName: "leaf.circle"
    )
}

public enum CultivationWidgetStateReader {
    private struct Snapshot: Decodable {
        var major: Int
        var minor: Int
        var experience: Double
        var awaitingTribulation: Bool
    }

    public static func load() -> CultivationWidgetState {
        guard let snap = readSnapshot() else {
            return CultivationWidgetState(major: 1, minor: 1, experience: 0,
                awaitingTribulation: false, progressPercent: 0,
                majorTitle: "待同步", minorTitle: "打开应用", symbolName: "arrow.triangle.2.circlepath")
        }
        let major = max(1, min(CultivationCurve.maxMajor, snap.major))
        let minor = max(1, min(4, snap.minor))
        let realm = MajorRealm.clampedMajor(major)
        let stage = MajorRealm.clampedMinor(minor)
        let need = CultivationCurve.expRequired(major: major, minor: minor)
        let awaiting = CultivationProgressResolver.isAwaitingTribulation(
            major: major,
            minor: minor,
            experience: snap.experience,
            expRequired: need,
            storedFlag: snap.awaitingTribulation
        )
        let progress = CultivationProgressResolver.progressFraction(
            experience: snap.experience,
            expRequired: need,
            awaitingTribulation: awaiting
        )
        return CultivationWidgetState(
            major: major,
            minor: minor,
            experience: snap.experience,
            awaitingTribulation: awaiting,
            progressPercent: Int((progress * 100).rounded()),
            majorTitle: realm.title,
            minorTitle: stage.title,
            symbolName: realm.symbolName
        )
    }

    private static func readSnapshot() -> Snapshot? {
        guard let data = CultivationPersistence.loadStateData(),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data)
        else { return nil }
        return snap
    }
}
