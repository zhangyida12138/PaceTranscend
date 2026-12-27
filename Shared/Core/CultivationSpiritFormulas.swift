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

struct ActivitySpiritBreakdown: Sendable {
    static let stepInterval = 1000
    static let stepReward = 20
    let energy: Double
    let exercise: Double
    let walking: Double
    var total: Double { energy + exercise + walking }

    init(_ inputs: ActiveSpiritInputs) {
        energy = inputs.activeKcal
        exercise = (inputs.exerciseMinutes / 10) * 50
        walking = floor(inputs.steps / Double(Self.stepInterval)) * Double(Self.stepReward)
    }

    static func stepsRemaining(_ steps: Int) -> Int {
        stepInterval - max(0, steps) % stepInterval
    }
}

public enum CultivationSpiritFormulas: Sendable {
    /// 以当日累计值结算。暂时回退的读数不能降低已入账的上限。
    public static func settleActivity(_ reading: ActiveSpiritInputs, credited: inout ActiveSpiritInputs) -> Double {
        let previous = credited
        credited = ActiveSpiritInputs(
            activeKcal: max(previous.activeKcal, reading.activeKcal),
            exerciseMinutes: max(previous.exerciseMinutes, reading.exerciseMinutes),
            steps: max(previous.steps, reading.steps)
        )
        // 先按累计步数取整再作差，保留上次不足千步的部分。
        let interval = Double(ActivitySpiritBreakdown.stepInterval)
        let steps = (floor(credited.steps / interval) - floor(previous.steps / interval)) * interval
        return rawActiveSpirit(from: ActiveSpiritInputs(
            activeKcal: credited.activeKcal - previous.activeKcal,
            exerciseMinutes: credited.exerciseMinutes - previous.exerciseMinutes,
            steps: steps
        ))
    }


    /// 活动侧原始灵力（未乘心境）：100 kcal→100；10 min→50；1000 步→20。
    public static func rawActiveSpirit(from inputs: ActiveSpiritInputs) -> Double {
        ActivitySpiritBreakdown(inputs).total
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

    /// 元神吐纳：VO2 Max 相对已结算峰值的提升转化为灵力。
    /// - Returns: 原始灵力（再乘心境/体质等倍率）；`creditedPeak` 不随日界清零。
    public static func vo2ImprovementSpirit(current: Double?, creditedPeak: Double) -> Double {
        guard let current, current > 0, creditedPeak > 0 else { return 0 }
        let delta = current - creditedPeak
        guard delta >= 0.05 else { return 0 }
        return delta * 150
    }

    /// 首次读到 VO2 Max 时的开悟灵力（建立基线，避免一次发放大额）。
    public static let vo2FirstSightSpirit: Double = 80

    /// 第六境起：已有 VO2 读数时额外吐纳倍率（叠在 VO2 灵力上）。
    public static func nascentSoulVO2Multiplier(majorLevel: Int, hasVO2Reading: Bool) -> Double {
        guard hasVO2Reading, majorLevel >= 6 else { return 1.0 }
        return 1.25
    }

    /// 每日固定修为：`100 × major + 当前小境需求 × 1%`（每天仅结算一次）。
    public static func dailyBaseSpirit(majorLevel: Int, minorLevel: Int = 1) -> Double {
        let m = max(1, min(CultivationCurve.maxMajor, majorLevel))
        let n = max(1, min(CultivationCurve.maxMinor, minorLevel))
        let need = CultivationCurve.expRequired(major: m, minor: n)
        return 100.0 * Double(m) + need * 0.01
    }

    /// 本周奇遇奖励：随境界缩放，下限 80。
    public static func adventureRewardSpirit(majorLevel: Int, minorLevel: Int) -> Double {
        let need = CultivationCurve.expRequired(major: majorLevel, minor: minorLevel)
        return max(
            CultivationRetentionRules.adventureRewardFloor,
            need * CultivationRetentionRules.adventureRewardNeedFraction
        )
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
    case refining = "今日已锻炼"
    case innerDemon = "走火入魔"
    case meridianBlock = "经络淤堵"
    case blessedRealm = "洞天福地"
    case clearMind = "神清气爽"
    case strongBody = "体质充盈"
    case continuousCultivation = "连修精进"
    case breakWarning = "断修将至"
    case nascentBreath = "元神吐纳"

    public var systemImage: String {
        switch self {
        case .refining: "figure.run"
        case .innerDemon: "flame.fill"
        case .meridianBlock: "figure.seated.side"
        case .blessedRealm: "leaf.fill"
        case .clearMind: "moon.stars.fill"
        case .strongBody: "heart.fill"
        case .continuousCultivation: "calendar.badge.checkmark"
        case .breakWarning: "exclamationmark.triangle.fill"
        case .nascentBreath: "lungs.fill"
        }
    }
}

public extension CultivationSpiritFormulas {
    /// 多来源样本重叠时只计算一次。
    static func coveredSeconds(_ intervals: [(Date, Date)]) -> TimeInterval {
        var end = Date.distantPast
        var total: TimeInterval = 0
        for (start, stop) in intervals.sorted(by: { $0.0 < $1.0 }) where stop > start {
            total += max(0, stop.timeIntervalSince(max(start, end)))
            end = max(end, stop)
        }
        return total
    }
}
