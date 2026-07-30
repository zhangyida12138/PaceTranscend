import Foundation

/// 突破当前大境界所需雷劫（`tier` 1…11 对应 major 1…11 → 下一境，难度递增）。
public struct TribulationChallenge: Sendable, Equatable, Identifiable {
    public let tier: Int
    public let name: String
    public let subtitle: String
    public let difficultyStars: Int

    public var id: Int { tier }

    public static func whenBreakingFrom(major: Int) -> TribulationChallenge? {
        guard major >= 1, major < CultivationCurve.maxMajor else { return nil }
        return catalog.first { $0.tier == major }
    }

    /// 设计稿三环代理阈值（逐劫提高）。
    public struct RingThresholds: Sendable, Equatable {
        public var moveKcal: Double
        public var exerciseMinutes: Double
        public var standHours: Double

        public static let tier1 = RingThresholds(moveKcal: 250, exerciseMinutes: 20, standHours: 8)
        public static let tier2 = RingThresholds(moveKcal: 280, exerciseMinutes: 22, standHours: 9)
        public static let tier3 = RingThresholds(moveKcal: 300, exerciseMinutes: 25, standHours: 10)
        public static let tier4 = RingThresholds(moveKcal: 330, exerciseMinutes: 28, standHours: 10)
        public static let tier5 = RingThresholds(moveKcal: 360, exerciseMinutes: 30, standHours: 11)
        public static let tier6 = RingThresholds(moveKcal: 400, exerciseMinutes: 35, standHours: 12)
    }

    /// 雷劫判定策略（难度随 tier 递增）。
    public enum EvaluationStrategy: Sendable, Equatable {
        case consecutiveRings(days: Int, thresholds: RingThresholds, minSleepHours: Double?)
        case distanceOrWorkoutEnergy(km: Double, kcal: Double)
        case heartRateZone(minutes: Double)
        case zoneOrDistance(zoneMinutes: Double, km: Double)
        case ascension
    }

    public var evaluationStrategy: EvaluationStrategy {
        switch tier {
        case 1: .consecutiveRings(days: 3, thresholds: .tier1, minSleepHours: nil)
        case 2: .consecutiveRings(days: 3, thresholds: .tier2, minSleepHours: 6)
        case 3: .consecutiveRings(days: 4, thresholds: .tier3, minSleepHours: nil)
        case 4: .distanceOrWorkoutEnergy(km: 5, kcal: 350)
        case 5: .heartRateZone(minutes: 60)
        case 6: .zoneOrDistance(zoneMinutes: 75, km: 6)
        case 7: .consecutiveRings(days: 5, thresholds: .tier5, minSleepHours: 7)
        case 8: .ascension
        case 9: .consecutiveRings(days: 7, thresholds: .tier6, minSleepHours: 7)
        case 10: .zoneOrDistance(zoneMinutes: 100, km: 9)
        case 11: .ascension
        default: .consecutiveRings(days: 3, thresholds: .tier1, minSleepHours: nil)
        }
    }

    private static let catalog: [TribulationChallenge] = [
        TribulationChallenge(
            tier: 1,
            name: "筑基劫",
            subtitle: "连续 3 日闭合三环（活动 / 锻炼 / 站立）",
            difficultyStars: 1
        ),
        TribulationChallenge(
            tier: 2,
            name: "培元劫",
            subtitle: "连续 3 日三环达标，且每晚睡眠 ≥ 6 小时",
            difficultyStars: 2
        ),
        TribulationChallenge(
            tier: 3,
            name: "通窍劫",
            subtitle: "连续 4 日三环达标（阈值提高）",
            difficultyStars: 3
        ),
        TribulationChallenge(
            tier: 4,
            name: "金丹劫",
            subtitle: "24 小时内跑步/步行 ≥ 5 公里，或单次锻炼 ≥ 350 千卡",
            difficultyStars: 4
        ),
        TribulationChallenge(
            tier: 5,
            name: "元神劫",
            subtitle: "24 小时内心率维持二区以上累计 ≥ 60 分钟",
            difficultyStars: 5
        ),
        TribulationChallenge(
            tier: 6,
            name: "出窍劫",
            subtitle: "二区心率 ≥ 75 分钟，或 24 小时内 ≥ 6 公里",
            difficultyStars: 6
        ),
        TribulationChallenge(
            tier: 7,
            name: "合体劫",
            subtitle: "连续 5 日三环 + 睡眠均 ≥ 7 小时",
            difficultyStars: 7
        ),
        TribulationChallenge(
            tier: 8,
            name: "飞升劫",
            subtitle: "连续 7 日三环达标，且 24 小时内 ≥ 8 公里或二区 ≥ 90 分钟",
            difficultyStars: 8
        ),
        TribulationChallenge(
            tier: 9,
            name: "炼虚劫",
            subtitle: "连续 7 日三环达标，且每晚睡眠 ≥ 7 小时",
            difficultyStars: 8
        ),
        TribulationChallenge(
            tier: 10,
            name: "洞真劫",
            subtitle: "二区心率 ≥ 100 分钟，或 24 小时内 ≥ 9 公里",
            difficultyStars: 9
        ),
        TribulationChallenge(
            tier: 11,
            name: "证道劫",
            subtitle: "连续 7 日三环达标，且 24 小时内 ≥ 8 公里或二区 ≥ 90 分钟",
            difficultyStars: 9
        )
    ]
}

public struct TribulationEvaluation: Sendable, Equatable {
    public var challenge: TribulationChallenge
    public var isFulfilled: Bool
    public var progress: Double
    public var detailLines: [String]
    public var didTimeOut: Bool

    public static let empty = TribulationEvaluation(
        challenge: TribulationChallenge.whenBreakingFrom(major: 1)!,
        isFulfilled: false,
        progress: 0,
        detailLines: [],
        didTimeOut: false
    )
}
