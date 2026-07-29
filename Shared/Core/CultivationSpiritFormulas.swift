import Foundation

// MARK: - 灵力与心境（与 docs/DESIGN.md、reference-formulas.md 一致）

public struct ActiveSpiritInputs: Sendable, Equatable {
    public var activeKcal: Double
    public var exerciseMinutes: Double
    public var steps: Double

    public init(activeKcal: Double, exerciseMinutes: Double, steps: Double) {
        self.activeKcal = max(0, activeKcal)
        self.exerciseMinutes = max(0, exerciseMinutes)
        self.steps = max(0, steps)
    }
}

public enum CultivationSpiritFormulas: Sendable {
    /// 活动侧原始灵力（未乘心境）：100 kcal→100；10 min→50；1000 步→20。
    public static func rawActiveSpirit(from inputs: ActiveSpiritInputs) -> Double {
        let fromKcal = inputs.activeKcal
        let fromExercise = (inputs.exerciseMinutes / 10.0) * 50.0
        let fromSteps = floor(inputs.steps / 1000.0) * 20.0
        return fromKcal + fromExercise + fromSteps
    }

    /// 昨夜主睡眠时长（小时）→ 心境倍率。
    public static func sleepMultiplier(hours: Double?) -> Double {
        guard let hours else { return 1.0 }
        if hours < 6 { return 0.5 }
        if hours >= 7, hours <= 9 { return 1.2 }
        return 1.0
    }

    /// 深度睡眠占比 > 20% 时触发「感悟」随机跳过小境界进度（返回是否触发）。
    public static func rollSleepInsight(deepSleepFraction: Double?) -> Bool {
        guard let f = deepSleepFraction, f > 0.2 else { return false }
        return Double.random(in: 0..<1) < 0.08
    }

    /// 当日静息心率低于滚动基线：灵力 ×1.1。
    public static func restingHeartRateBonus(today: Double?, baseline: Double?) -> Double {
        guard let today, let baseline, baseline > 0, today < baseline else { return 1.0 }
        return 1.1
    }

    public static func combinedMultiplier(sleepHours: Double?, todayRHR: Double?, rhrBaseline: Double?) -> Double {
        sleepMultiplier(hours: sleepHours) * restingHeartRateBonus(today: todayRHR, baseline: rhrBaseline)
    }

    /// HRV 高于基线时渡劫进度加成（最高 +15%）。
    public static func hrvTribulationProgressFactor(today: Double?, baseline: Double?) -> Double {
        guard let today, let baseline, baseline > 0, today > baseline else { return 1.0 }
        let ratio = today / baseline
        return min(1.15, max(1.0, ratio))
    }

    /// 户外「洞天福地」灵力倍率。
    public static func outdoorBlessingMultiplier(hasOutdoorWorkout: Bool) -> Double {
        hasOutdoorWorkout ? 2.0 : 1.0
    }

    /// 每日固定修为基数：100 × 大境界等级。
    public static func dailyBaseSpirit(majorLevel: Int) -> Double {
        100.0 * Double(max(1, min(9, majorLevel)))
    }

    /// 体质倍率 1.0…2.0：静息心率、HRV 越好，加成越高（最多再翻一倍）。
    public static func constitutionMultiplier(
        todayRHR: Double?,
        rhrBaseline: Double?,
        todayHRV: Double?,
        hrvBaseline: Double?
    ) -> Double {
        var bonus = 0.0

        if let todayRHR, let base = rhrBaseline, base > 0, todayRHR < base {
            // 静息心率低于基线：最多 +0.5
            bonus += min(0.5, ((base - todayRHR) / base) * 1.25)
        } else if let todayRHR, (50...65).contains(todayRHR) {
            // 无基线时，理想静息心率区间给小幅加成
            bonus += 0.15
        }

        if let todayHRV, let base = hrvBaseline, base > 0, todayHRV > base {
            // HRV 高于基线：最多 +0.5
            bonus += min(0.5, ((todayHRV - base) / base) * 1.0)
        } else if let todayHRV, todayHRV >= 40 {
            bonus += 0.15
        }

        return min(2.0, max(1.0, 1.0 + bonus))
    }
}

public enum CultivationStatusTag: String, Sendable, CaseIterable {
    case refining = "洗髓中"
    case innerDemon = "走火入魔"
    case meridianBlock = "经络淤堵"
    case blessedRealm = "洞天福地"
    case clearMind = "神清气爽"
    case strongBody = "体质充盈"

    public var systemImage: String {
        switch self {
        case .refining: "figure.run"
        case .innerDemon: "flame.fill"
        case .meridianBlock: "figure.seated.side"
        case .blessedRealm: "leaf.fill"
        case .clearMind: "moon.stars.fill"
        case .strongBody: "heart.fill"
        }
    }
}
