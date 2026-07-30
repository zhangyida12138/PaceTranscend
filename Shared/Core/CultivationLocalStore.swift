import Combine
import Foundation

// MARK: - 纯前端持久化（App Group 容器内 JSON，无服务端）

@MainActor
public final class CultivationLocalStore: ObservableObject {
    public static let shared = CultivationLocalStore()
    public static let appGroupIdentifier = CultivationPersistence.appGroupIdentifier

    @Published public private(set) var major: Int = 1
    @Published public private(set) var minor: Int = 1
    @Published public private(set) var experience: Double = 0
    /// 小境界圆满且经验已满，等待渡劫突破大境界。
    @Published public private(set) var awaitingTribulation: Bool = false
    @Published public private(set) var todayActiveSpirit: Double = 0
    @Published public private(set) var todaySleepSpirit: Double = 0
    @Published public private(set) var mentalMultiplier: Double = 1
    /// 体质倍率（1.0…2.0），由静息心率 / HRV 等评估。
    @Published public private(set) var constitutionMultiplier: Double = 1
    @Published public private(set) var hasInnerDemonDebuff: Bool = false
    @Published public private(set) var hasMeridianBlock: Bool = false
    @Published public private(set) var spiritGainPenalty: Double = 1
    @Published public private(set) var tribulationStartedAt: Date?
    /// 断修警告：连续多日无环，再断一日将降境。
    @Published public private(set) var breakCultivationWarning: Bool = false
    /// 正向连修天数（连续有环闭合）。
    @Published public private(set) var consecutiveRingDays: Int = 0
    /// 待劫期间积蓄的灵力（破境后带入 / 进度里程碑奖励）。
    @Published public private(set) var tribulationCarrySpirit: Double = 0
    /// 最近一次留存向提示（连修奖励等）。
    @Published public private(set) var lastRetentionMessage: String?

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .prettyPrinted]
        return e
    }()

    private let decoder = JSONDecoder()

    private struct Snapshot: Codable, Equatable {
        var major: Int
        var minor: Int
        var experience: Double
        var awaitingTribulation: Bool
        var syncDayKey: String?
        var creditedActiveKcal: Double
        var creditedSteps: Double
        var creditedExerciseMinutes: Double
        var todayActiveSpirit: Double
        var todaySleepSpirit: Double
        var restingHRBaseline: Double?
        var tribulationLockoutUntil: Date?
        var hasInnerDemonDebuff: Bool
        var hasMeridianBlock: Bool
        var spiritGainPenalty: Double
        var sleepPenaltyAppliedToday: Bool
        var tribulationStartedAt: Date?
        var consecutiveNoRingDays: Int
        var ringStreakDayKey: String?
        var hrvBaseline: Double?
        var meridianPenaltyAppliedToday: Bool
        var demotionAppliedForStreakKey: String?
        var dailyBaseGrantedToday: Bool
        var tribulationCarrySpirit: Double
        var consecutiveRingDays: Int
        var lastStreakRewardTier: Int
        var positiveRingDayKey: String?
        var lastTribulationMilestoneTier: Int
        var breakCultivationWarning: Bool

        init(
            major: Int,
            minor: Int,
            experience: Double,
            awaitingTribulation: Bool,
            syncDayKey: String? = nil,
            creditedActiveKcal: Double = 0,
            creditedSteps: Double = 0,
            creditedExerciseMinutes: Double = 0,
            todayActiveSpirit: Double = 0,
            todaySleepSpirit: Double = 0,
            restingHRBaseline: Double? = nil,
            tribulationLockoutUntil: Date? = nil,
            hasInnerDemonDebuff: Bool = false,
            hasMeridianBlock: Bool = false,
            spiritGainPenalty: Double = 1,
            sleepPenaltyAppliedToday: Bool = false,
            tribulationStartedAt: Date? = nil,
            consecutiveNoRingDays: Int = 0,
            ringStreakDayKey: String? = nil,
            hrvBaseline: Double? = nil,
            meridianPenaltyAppliedToday: Bool = false,
            demotionAppliedForStreakKey: String? = nil,
            dailyBaseGrantedToday: Bool = false,
            tribulationCarrySpirit: Double = 0,
            consecutiveRingDays: Int = 0,
            lastStreakRewardTier: Int = 0,
            positiveRingDayKey: String? = nil,
            lastTribulationMilestoneTier: Int = 0,
            breakCultivationWarning: Bool = false
        ) {
            self.major = major
            self.minor = minor
            self.experience = experience
            self.awaitingTribulation = awaitingTribulation
            self.syncDayKey = syncDayKey
            self.creditedActiveKcal = creditedActiveKcal
            self.creditedSteps = creditedSteps
            self.creditedExerciseMinutes = creditedExerciseMinutes
            self.todayActiveSpirit = todayActiveSpirit
            self.todaySleepSpirit = todaySleepSpirit
            self.restingHRBaseline = restingHRBaseline
            self.tribulationLockoutUntil = tribulationLockoutUntil
            self.hasInnerDemonDebuff = hasInnerDemonDebuff
            self.hasMeridianBlock = hasMeridianBlock
            self.spiritGainPenalty = spiritGainPenalty
            self.sleepPenaltyAppliedToday = sleepPenaltyAppliedToday
            self.tribulationStartedAt = tribulationStartedAt
            self.consecutiveNoRingDays = consecutiveNoRingDays
            self.ringStreakDayKey = ringStreakDayKey
            self.hrvBaseline = hrvBaseline
            self.meridianPenaltyAppliedToday = meridianPenaltyAppliedToday
            self.demotionAppliedForStreakKey = demotionAppliedForStreakKey
            self.dailyBaseGrantedToday = dailyBaseGrantedToday
            self.tribulationCarrySpirit = tribulationCarrySpirit
            self.consecutiveRingDays = consecutiveRingDays
            self.lastStreakRewardTier = lastStreakRewardTier
            self.positiveRingDayKey = positiveRingDayKey
            self.lastTribulationMilestoneTier = lastTribulationMilestoneTier
            self.breakCultivationWarning = breakCultivationWarning
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            major = try c.decode(Int.self, forKey: .major)
            minor = try c.decode(Int.self, forKey: .minor)
            experience = try c.decode(Double.self, forKey: .experience)
            awaitingTribulation = try c.decode(Bool.self, forKey: .awaitingTribulation)
            syncDayKey = try c.decodeIfPresent(String.self, forKey: .syncDayKey)
            creditedActiveKcal = try c.decodeIfPresent(Double.self, forKey: .creditedActiveKcal) ?? 0
            creditedSteps = try c.decodeIfPresent(Double.self, forKey: .creditedSteps) ?? 0
            creditedExerciseMinutes = try c.decodeIfPresent(Double.self, forKey: .creditedExerciseMinutes) ?? 0
            todayActiveSpirit = try c.decodeIfPresent(Double.self, forKey: .todayActiveSpirit) ?? 0
            todaySleepSpirit = try c.decodeIfPresent(Double.self, forKey: .todaySleepSpirit) ?? 0
            restingHRBaseline = try c.decodeIfPresent(Double.self, forKey: .restingHRBaseline)
            tribulationLockoutUntil = try c.decodeIfPresent(Date.self, forKey: .tribulationLockoutUntil)
            hasInnerDemonDebuff = try c.decodeIfPresent(Bool.self, forKey: .hasInnerDemonDebuff) ?? false
            hasMeridianBlock = try c.decodeIfPresent(Bool.self, forKey: .hasMeridianBlock) ?? false
            spiritGainPenalty = try c.decodeIfPresent(Double.self, forKey: .spiritGainPenalty) ?? 1
            sleepPenaltyAppliedToday = try c.decodeIfPresent(Bool.self, forKey: .sleepPenaltyAppliedToday) ?? false
            tribulationStartedAt = try c.decodeIfPresent(Date.self, forKey: .tribulationStartedAt)
            consecutiveNoRingDays = try c.decodeIfPresent(Int.self, forKey: .consecutiveNoRingDays) ?? 0
            ringStreakDayKey = try c.decodeIfPresent(String.self, forKey: .ringStreakDayKey)
            hrvBaseline = try c.decodeIfPresent(Double.self, forKey: .hrvBaseline)
            meridianPenaltyAppliedToday = try c.decodeIfPresent(Bool.self, forKey: .meridianPenaltyAppliedToday) ?? false
            demotionAppliedForStreakKey = try c.decodeIfPresent(String.self, forKey: .demotionAppliedForStreakKey)
            dailyBaseGrantedToday = try c.decodeIfPresent(Bool.self, forKey: .dailyBaseGrantedToday) ?? false
            tribulationCarrySpirit = try c.decodeIfPresent(Double.self, forKey: .tribulationCarrySpirit) ?? 0
            consecutiveRingDays = try c.decodeIfPresent(Int.self, forKey: .consecutiveRingDays) ?? 0
            lastStreakRewardTier = try c.decodeIfPresent(Int.self, forKey: .lastStreakRewardTier) ?? 0
            positiveRingDayKey = try c.decodeIfPresent(String.self, forKey: .positiveRingDayKey)
            lastTribulationMilestoneTier = try c.decodeIfPresent(Int.self, forKey: .lastTribulationMilestoneTier) ?? 0
            breakCultivationWarning = try c.decodeIfPresent(Bool.self, forKey: .breakCultivationWarning) ?? false
        }
    }

    private var syncDayKey: String?
    private var sleepPenaltyAppliedToday: Bool = false
    private var meridianPenaltyAppliedToday: Bool = false
    private var dailyBaseGrantedToday: Bool = false
    private var creditedActiveKcal: Double = 0
    private var creditedSteps: Double = 0
    private var creditedExerciseMinutes: Double = 0
    private var restingHRBaseline: Double?
    private var tribulationLockoutUntil: Date?
    private var consecutiveNoRingDays: Int = 0
    private var ringStreakDayKey: String?
    private var hrvBaseline: Double?
    private var demotionAppliedForStreakKey: String?
    private var lastStreakRewardTier: Int = 0
    private var positiveRingDayKey: String?
    private var lastTribulationMilestoneTier: Int = 0

    /// 供雷劫判定读取 HRV 加成。
    public var currentHRVBaseline: Double? { hrvBaseline }

    private init() {
        load()
    }

    public var majorRealm: MajorRealm { MajorRealm.clampedMajor(major) }
    public var minorStage: MinorRealmStage { MajorRealm.clampedMinor(minor) }

    public func expRequiredNow() -> Double {
        CultivationCurve.expRequired(major: major, minor: minor)
    }

    public var progressUnit: Double {
        let need = expRequiredNow()
        guard need > 0 else { return 0 }
        return min(1, experience / need)
    }

    /// 今日进度条中「活动灵力」占比（紫/绿双色条）。
    public var todayActiveSpiritFraction: Double {
        let total = todayActiveSpirit + todaySleepSpirit
        guard total > 0 else { return 1 }
        return todayActiveSpirit / total
    }

    public var isInTribulationLockout: Bool {
        guard let until = tribulationLockoutUntil else { return false }
        return until > Date()
    }

    public var tribulationLockoutDaysRemaining: Int? {
        guard let until = tribulationLockoutUntil, until > Date() else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: until).day ?? 0
        return max(1, days)
    }

    public var currentTribulationChallenge: TribulationChallenge? {
        TribulationChallenge.whenBreakingFrom(major: major)
    }

    /// 从磁盘重新读取（手表与手机切换前台时调用，便于共享容器写入后刷新）。
    public func reloadFromDisk() {
        load()
    }

    /// 增加修为（未满圆满时自动晋升小境界；圆满则封顶并等待渡劫）。
    /// 待劫期间改为写入积蓄，破境后带入下一境。
    public func gainSpirit(_ amount: Double) {
        guard amount > 0 else { return }
        if awaitingTribulation {
            tribulationCarrySpirit += amount
            save()
            return
        }
        var exp = experience + amount

        while minor < 4 {
            let need = CultivationCurve.expRequired(major: major, minor: minor)
            if exp >= need {
                exp -= need
                minor += 1
            } else {
                experience = exp
                save()
                return
            }
        }

        let cap = CultivationCurve.expRequired(major: major, minor: 4)
        if exp >= cap {
            experience = cap
            // 证道成仙已是终点，不再开劫
            if major < CultivationCurve.maxMajor {
                markAwaitingTribulation()
            } else {
                awaitingTribulation = false
                tribulationStartedAt = nil
            }
        } else {
            experience = exp
        }
        save()
    }

    public func markAwaitingTribulation() {
        guard major < CultivationCurve.maxMajor, minor >= 4 else {
            awaitingTribulation = false
            tribulationStartedAt = nil
            return
        }
        awaitingTribulation = true
        if tribulationStartedAt == nil {
            tribulationStartedAt = Date()
        }
    }

    public func resolveTribulationSuccess() {
        guard awaitingTribulation, minor == 4, major < CultivationCurve.maxMajor else {
            awaitingTribulation = false
            tribulationStartedAt = nil
            save()
            return
        }
        let carry = tribulationCarrySpirit
        major += 1
        minor = 1
        let nextNeed = CultivationCurve.expRequired(major: major, minor: 1)
        experience = min(
            carry,
            nextNeed * CultivationRetentionRules.tribulationCarryIntoNextFraction
        )
        tribulationCarrySpirit = 0
        lastTribulationMilestoneTier = 0
        awaitingTribulation = false
        tribulationStartedAt = nil
        save()
    }

    public func resolveTribulationFailure() {
        guard awaitingTribulation else { return }
        experience = CultivationTribulationRules.experienceAfterFailure(experience)
        // 失败保留一半待劫积蓄，降低「白干感」
        tribulationCarrySpirit *= 0.5
        lastTribulationMilestoneTier = 0
        awaitingTribulation = false
        tribulationStartedAt = nil
        tribulationLockoutUntil = CultivationTribulationRules.lockoutUntil()
        save()
    }

    /// 渡劫进度里程碑：达到 50% / 75% 时向积蓄发放垫脚石奖励（每段只发一次）。
    public func applyTribulationProgressMilestone(progress: Double) {
        guard awaitingTribulation else { return }
        let cap = CultivationCurve.expRequired(major: major, minor: 4)
        var granted = false
        for (index, milestone) in CultivationRetentionRules.tribulationProgressMilestones.enumerated() {
            let tier = index + 1
            guard progress + 0.001 >= milestone.progress, lastTribulationMilestoneTier < tier else { continue }
            lastTribulationMilestoneTier = tier
            tribulationCarrySpirit += cap * milestone.carryFraction
            lastRetentionMessage = "雷劫进度 \(Int(milestone.progress * 100))%，积蓄 +\(Int(cap * milestone.carryFraction))"
            granted = true
        }
        if granted { save() }
    }

    /// 测试：直接增加修为（渡劫等待中则先清等待以便加经验）。
    public func debugAddExperience(_ amount: Double = 300) {
        if awaitingTribulation {
            awaitingTribulation = false
            tribulationStartedAt = nil
        }
        tribulationLockoutUntil = nil
        gainSpirit(amount)
    }

    /// 测试：拉满当前大境至圆满待劫，并准备跳过（由 UI 触发成功动画）。
    /// 证道成仙无下一劫，仅拉满修为。
    public func debugPrepareSkipTribulation() {
        tribulationLockoutUntil = nil
        if major >= CultivationCurve.maxMajor {
            minor = 4
            experience = CultivationCurve.expRequired(major: major, minor: 4)
            awaitingTribulation = false
            tribulationStartedAt = nil
            save()
            return
        }
        if !awaitingTribulation || minor < 4 {
            minor = 4
            experience = CultivationCurve.expRequired(major: major, minor: 4)
            markAwaitingTribulation()
            save()
        }
    }

    /// 从 HealthKit 当日指标增量结算灵力；返回实际增加的修为。
    @discardableResult
    public func applyHealthMetrics(_ metrics: CultivationDayMetrics) -> Double {
        rollSyncDayIfNeeded()
        applyDebuffsIfNeeded(metrics: metrics)
        let rhrBase = updatedRHRBaseline(today: metrics.restingHeartRate)
        updateHRVBaseline(today: metrics.hrvSDNN)

        mentalMultiplier = CultivationSpiritFormulas.combinedMultiplier(
            sleepHours: metrics.lastNightSleepHours,
            todayRHR: metrics.restingHeartRate,
            rhrBaseline: rhrBase
        )
        constitutionMultiplier = CultivationSpiritFormulas.constitutionMultiplier(
            todayRHR: metrics.restingHeartRate,
            rhrBaseline: rhrBase,
            todayHRV: metrics.hrvSDNN,
            hrvBaseline: hrvBaseline
        )

        var totalGain = grantDailyBaseSpiritIfNeeded()

        let deltaKcal = max(0, metrics.activeKcal - creditedActiveKcal)
        let deltaSteps = max(0, metrics.steps - creditedSteps)
        let deltaExercise = max(0, metrics.exerciseMinutes - creditedExerciseMinutes)

        creditedActiveKcal = metrics.activeKcal
        creditedSteps = metrics.steps
        creditedExerciseMinutes = metrics.exerciseMinutes

        let raw = CultivationSpiritFormulas.rawActiveSpirit(from: ActiveSpiritInputs(
            activeKcal: deltaKcal,
            exerciseMinutes: deltaExercise,
            steps: deltaSteps
        ))

        if raw > 0 {
            let outdoor = CultivationSpiritFormulas.outdoorBlessingMultiplier(hasOutdoorWorkout: metrics.hasOutdoorWorkoutToday)
            let meridianMul = hasMeridianBlock ? 0.9 : 1.0
            totalGain += creditAndGainSpirit(
                raw: raw,
                multiplier: mentalMultiplier * spiritGainPenalty * outdoor * meridianMul * constitutionMultiplier
            )
        }

        if CultivationSpiritFormulas.rollSleepInsight(deepSleepFraction: metrics.deepSleepFraction) {
            applySleepInsightSkip()
        }

        save()
        return totalGain
    }

    /// 每日固定修为：随境界缩放；待劫期间仍发 50% 入积蓄。
    @discardableResult
    private func grantDailyBaseSpiritIfNeeded() -> Double {
        guard !dailyBaseGrantedToday else { return 0 }
        let base = CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: major, minorLevel: minor)
        let awaitingFactor = awaitingTribulation
            ? CultivationRetentionRules.dailyBaseWhileAwaitingFactor
            : 1.0
        let gained = creditAndGainSpirit(
            raw: base * awaitingFactor,
            multiplier: constitutionMultiplier * spiritGainPenalty
        )
        dailyBaseGrantedToday = true
        return gained
    }

    /// 闭关实时增量：同步更新 credited 计数，避免收功后每日同步重复结算。
    @discardableResult
    public func applyRetreatIncremental(kcalDelta: Double, exerciseMinutesDelta: Double) -> Double {
        rollSyncDayIfNeeded()

        let kcal = max(0, kcalDelta)
        let minutes = max(0, exerciseMinutesDelta)
        guard kcal > 0 || minutes > 0 else { return 0 }

        creditedActiveKcal += kcal
        creditedExerciseMinutes += minutes

        let raw = CultivationSpiritFormulas.rawActiveSpirit(from: ActiveSpiritInputs(
            activeKcal: kcal,
            exerciseMinutes: minutes,
            steps: 0
        ))
        guard raw > 0 else { return 0 }
        return creditAndGainSpirit(raw: raw, multiplier: mentalMultiplier * spiritGainPenalty)
    }

    /// 将原始灵力乘心境后计入今日累计并写入修为。
    @discardableResult
    private func creditAndGainSpirit(raw: Double, multiplier: Double) -> Double {
        guard raw > 0 else { return 0 }
        let bonus = max(0, raw * (multiplier - 1))
        let totalGain = raw * multiplier
        todayActiveSpirit += raw
        todaySleepSpirit += bonus
        gainSpirit(totalGain)
        return totalGain
    }

    public func resetProgress() {
        major = 1
        minor = 1
        experience = 0
        awaitingTribulation = false
        syncDayKey = nil
        creditedActiveKcal = 0
        creditedSteps = 0
        creditedExerciseMinutes = 0
        todayActiveSpirit = 0
        todaySleepSpirit = 0
        restingHRBaseline = nil
        tribulationLockoutUntil = nil
        hasInnerDemonDebuff = false
        hasMeridianBlock = false
        spiritGainPenalty = 1
        mentalMultiplier = 1
        constitutionMultiplier = 1
        sleepPenaltyAppliedToday = false
        tribulationStartedAt = nil
        consecutiveNoRingDays = 0
        ringStreakDayKey = nil
        hrvBaseline = nil
        meridianPenaltyAppliedToday = false
        demotionAppliedForStreakKey = nil
        dailyBaseGrantedToday = false
        tribulationCarrySpirit = 0
        consecutiveRingDays = 0
        lastStreakRewardTier = 0
        positiveRingDayKey = nil
        lastTribulationMilestoneTier = 0
        breakCultivationWarning = false
        lastRetentionMessage = nil
        CultivationOnboardingFlags.resetForDebug()
        save()
    }

    private func rollSyncDayIfNeeded() {
        let key = CultivationPersistence.dayKey()
        guard syncDayKey != key else { return }
        syncDayKey = key
        creditedActiveKcal = 0
        creditedSteps = 0
        creditedExerciseMinutes = 0
        todayActiveSpirit = 0
        todaySleepSpirit = 0
        hasMeridianBlock = false
        sleepPenaltyAppliedToday = false
        meridianPenaltyAppliedToday = false
        dailyBaseGrantedToday = false
        constitutionMultiplier = 1
        if hasInnerDemonDebuff {
            spiritGainPenalty = 0.5
            hasInnerDemonDebuff = false
        } else {
            spiritGainPenalty = 1
        }
    }

    private func applyDebuffsIfNeeded(metrics: CultivationDayMetrics) {
        applySleepPenaltiesIfNeeded(metrics: metrics)
        applySedentaryIfNeeded(metrics: metrics)
        applyStreaksIfNeeded(metrics: metrics)
    }

    private func applySleepPenaltiesIfNeeded(metrics: CultivationDayMetrics) {
        guard !sleepPenaltyAppliedToday else { return }
        let lateNight = metrics.sleptAfter2AM
        let shortSleep = (metrics.lastNightSleepHours ?? 99) < 6
        guard lateNight || shortSleep else { return }

        sleepPenaltyAppliedToday = true
        let penalty = experience * 0.02
        experience = max(0, experience - penalty)
        hasInnerDemonDebuff = true
        spiritGainPenalty = 0.5
        save()
    }

    private func applySedentaryIfNeeded(metrics: CultivationDayMetrics) {
        guard metrics.sedentaryOverTwoHours else {
            if !meridianPenaltyAppliedToday {
                hasMeridianBlock = false
            }
            return
        }
        hasMeridianBlock = true
        guard !meridianPenaltyAppliedToday else { return }
        meridianPenaltyAppliedToday = true
        // 扣少量灵力（今日动能优先）
        let deduct = min(15, max(5, experience * 0.005))
        experience = max(0, experience - deduct)
        save()
    }

    private func applyStreaksIfNeeded(metrics: CultivationDayMetrics) {
        let todayKey = CultivationPersistence.dayKey()
        if ringStreakDayKey != todayKey {
            ringStreakDayKey = todayKey
            if metrics.anyRingClosedYesterday {
                consecutiveNoRingDays = 0
            } else {
                consecutiveNoRingDays += 1
                if !metrics.anyRingClosedToday {
                    consecutiveRingDays = 0
                    lastStreakRewardTier = 0
                }
            }
        }

        if metrics.anyRingClosedToday {
            consecutiveNoRingDays = 0
            breakCultivationWarning = false
            if positiveRingDayKey != todayKey {
                positiveRingDayKey = todayKey
                consecutiveRingDays += 1
                grantPositiveStreakRewardIfNeeded()
            }
        }

        if consecutiveNoRingDays >= CultivationRetentionRules.breakCultivationWarningDays {
            breakCultivationWarning = true
        }

        guard consecutiveNoRingDays >= CultivationRetentionRules.breakCultivationDemotionDays else { return }
        guard demotionAppliedForStreakKey != todayKey else { return }
        demotionAppliedForStreakKey = todayKey
        // 大境界内从圆满掉到后期（或小境界回退一档）
        if minor >= 4 {
            minor = 3
            awaitingTribulation = false
            tribulationStartedAt = nil
            experience = min(experience, CultivationCurve.expRequired(major: major, minor: 3) * 0.5)
        } else if minor > 1 {
            minor -= 1
            experience = min(experience, CultivationCurve.expRequired(major: major, minor: minor) * 0.5)
        }
        consecutiveNoRingDays = 0
        breakCultivationWarning = false
        lastRetentionMessage = "断修多日，境界回落"
        save()
    }

    private func grantPositiveStreakRewardIfNeeded() {
        let need = CultivationCurve.expRequired(major: major, minor: minor)
        for milestone in CultivationRetentionRules.streakMilestones {
            guard consecutiveRingDays >= milestone.days, lastStreakRewardTier < milestone.days else { continue }
            lastStreakRewardTier = milestone.days
            let reward = need * milestone.progressFraction
            gainSpirit(reward)
            lastRetentionMessage = "连修 \(milestone.days) 日，修为 +\(Int(reward))"
            save()
        }
    }

    @discardableResult
    private func updatedRHRBaseline(today: Double?) -> Double? {
        guard let today else { return restingHRBaseline }
        if let base = restingHRBaseline {
            restingHRBaseline = base * 0.9 + today * 0.1
        } else {
            restingHRBaseline = today
        }
        return restingHRBaseline
    }

    private func updateHRVBaseline(today: Double?) {
        guard let today else { return }
        if let base = hrvBaseline {
            hrvBaseline = base * 0.9 + today * 0.1
        } else {
            hrvBaseline = today
        }
    }

    private func applySleepInsightSkip() {
        guard minor < 4, !awaitingTribulation else { return }
        let need = CultivationCurve.expRequired(major: major, minor: minor)
        experience = min(need, experience + need * 0.35)
        if experience >= need {
            experience -= need
            minor += 1
            experience = max(0, experience)
        }
        save()
    }

    private func load() {
        guard let data = CultivationPersistence.loadStateData() else { return }
        guard let snap = try? decoder.decode(Snapshot.self, from: data) else { return }
        major = max(1, min(CultivationCurve.maxMajor, snap.major))
        minor = max(1, min(CultivationCurve.maxMinor, snap.minor))
        experience = max(0, snap.experience)
        awaitingTribulation = snap.awaitingTribulation
        syncDayKey = snap.syncDayKey
        creditedActiveKcal = snap.creditedActiveKcal
        creditedSteps = snap.creditedSteps
        creditedExerciseMinutes = snap.creditedExerciseMinutes
        todayActiveSpirit = snap.todayActiveSpirit
        todaySleepSpirit = snap.todaySleepSpirit
        restingHRBaseline = snap.restingHRBaseline
        tribulationLockoutUntil = snap.tribulationLockoutUntil
        hasInnerDemonDebuff = snap.hasInnerDemonDebuff
        hasMeridianBlock = snap.hasMeridianBlock
        spiritGainPenalty = snap.spiritGainPenalty
        sleepPenaltyAppliedToday = snap.sleepPenaltyAppliedToday
        tribulationStartedAt = snap.tribulationStartedAt
        consecutiveNoRingDays = snap.consecutiveNoRingDays
        ringStreakDayKey = snap.ringStreakDayKey
        hrvBaseline = snap.hrvBaseline
        meridianPenaltyAppliedToday = snap.meridianPenaltyAppliedToday
        demotionAppliedForStreakKey = snap.demotionAppliedForStreakKey
        dailyBaseGrantedToday = snap.dailyBaseGrantedToday
        tribulationCarrySpirit = max(0, snap.tribulationCarrySpirit)
        consecutiveRingDays = max(0, snap.consecutiveRingDays)
        lastStreakRewardTier = max(0, snap.lastStreakRewardTier)
        positiveRingDayKey = snap.positiveRingDayKey
        lastTribulationMilestoneTier = max(0, snap.lastTribulationMilestoneTier)
        breakCultivationWarning = snap.breakCultivationWarning
        mentalMultiplier = CultivationSpiritFormulas.sleepMultiplier(hours: nil)

        rollSyncDayIfNeeded()

        if major >= CultivationCurve.maxMajor {
            awaitingTribulation = false
            tribulationStartedAt = nil
            if minor >= 4 {
                experience = min(experience, CultivationCurve.expRequired(major: major, minor: 4))
            }
        } else if minor < 4 {
            awaitingTribulation = false
        } else {
            let cap = CultivationCurve.expRequired(major: major, minor: 4)
            if experience >= cap {
                experience = cap
                markAwaitingTribulation()
            } else {
                awaitingTribulation = false
            }
        }
    }

    private func save() {
        let snap = Snapshot(
            major: major,
            minor: minor,
            experience: experience,
            awaitingTribulation: awaitingTribulation,
            syncDayKey: syncDayKey,
            creditedActiveKcal: creditedActiveKcal,
            creditedSteps: creditedSteps,
            creditedExerciseMinutes: creditedExerciseMinutes,
            todayActiveSpirit: todayActiveSpirit,
            todaySleepSpirit: todaySleepSpirit,
            restingHRBaseline: restingHRBaseline,
            tribulationLockoutUntil: tribulationLockoutUntil,
            hasInnerDemonDebuff: hasInnerDemonDebuff,
            hasMeridianBlock: hasMeridianBlock,
            spiritGainPenalty: spiritGainPenalty,
            sleepPenaltyAppliedToday: sleepPenaltyAppliedToday,
            tribulationStartedAt: tribulationStartedAt,
            consecutiveNoRingDays: consecutiveNoRingDays,
            ringStreakDayKey: ringStreakDayKey,
            hrvBaseline: hrvBaseline,
            meridianPenaltyAppliedToday: meridianPenaltyAppliedToday,
            demotionAppliedForStreakKey: demotionAppliedForStreakKey,
            dailyBaseGrantedToday: dailyBaseGrantedToday,
            tribulationCarrySpirit: tribulationCarrySpirit,
            consecutiveRingDays: consecutiveRingDays,
            lastStreakRewardTier: lastStreakRewardTier,
            positiveRingDayKey: positiveRingDayKey,
            lastTribulationMilestoneTier: lastTribulationMilestoneTier,
            breakCultivationWarning: breakCultivationWarning
        )
        do {
            let data = try encoder.encode(snap)
            try CultivationPersistence.writeStateData(data)
            CultivationWidgetReloader.reloadComplications()
        } catch {
            // 纯前端：失败时仅保持内存态；上架前可在 Xcode 确认 App Group 已开启。
        }
    }
}
