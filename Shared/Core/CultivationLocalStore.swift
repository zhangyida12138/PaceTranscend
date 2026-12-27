import Combine
import Foundation

// MARK: - 纯前端持久化（App Group 容器内 JSON，无服务端）

@MainActor
public final class CultivationLocalStore: ObservableObject {
    public static let shared = CultivationLocalStore(
        archiveURL: CultivationPersistence.stateFileURL(),
        reloadWidget: CultivationWidgetReloader.reloadComplications,
        resetOnboarding: CultivationOnboardingFlags.resetForDebug
    )
    public static let appGroupIdentifier = CultivationPersistence.appGroupIdentifier

    @Published public private(set) var persistenceWarning: String?
    private var unreadableArchive = false
    var resetGeneration: Int { syncEpoch }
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

    /// 本地存档保存成功后的旁路钩子（由 Composition 接到伴侣同步，Core 不依赖 WatchConnectivity）。
    public var onDidSave: (() -> Void)?

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    private let decoder = JSONDecoder()

    /// 保存当日首次结算前的基线。反复刷新只替换今天的样本，不增加今天的权重。
    private struct DayBaseline: Codable, Equatable {
        let rhr: Double?
        let hrv: Double?
    }
    private var dayBaseline: DayBaseline?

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
        var sleepInsightRolledToday: Bool
        var dayBaseline: DayBaseline?
        var tribulationCarrySpirit: Double
        var consecutiveRingDays: Int
        var lastStreakRewardTier: Int
        var positiveRingDayKey: String?
        var lastTribulationMilestoneTier: Int
        var breakCultivationWarning: Bool
        /// 已结算过的 VO2 Max 峰值（不随日界清零）。
        var creditedVO2Max: Double
        /// 伴侣同步 LWW 时间戳；旧存档缺省为 distantPast。
        var updatedAt: Date
        /// 重开仙途等显式重置世代；更高者整包覆盖（避免被对端旧高境界盖回）。
        var syncEpoch: Int
        var sealReceipt: SealReceipt?
        var claimedWeek: String?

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
            sleepInsightRolledToday: Bool = false,
            dayBaseline: DayBaseline? = nil,
            tribulationCarrySpirit: Double = 0,
            consecutiveRingDays: Int = 0,
            lastStreakRewardTier: Int = 0,
            positiveRingDayKey: String? = nil,
            lastTribulationMilestoneTier: Int = 0,
            breakCultivationWarning: Bool = false,
            creditedVO2Max: Double = 0,
            updatedAt: Date = .distantPast,
            sealReceipt: SealReceipt? = nil,
            claimedWeek: String? = nil,
            syncEpoch: Int = 0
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
            self.sleepInsightRolledToday = sleepInsightRolledToday
            self.dayBaseline = dayBaseline
            self.tribulationCarrySpirit = tribulationCarrySpirit
            self.consecutiveRingDays = consecutiveRingDays
            self.lastStreakRewardTier = lastStreakRewardTier
            self.positiveRingDayKey = positiveRingDayKey
            self.lastTribulationMilestoneTier = lastTribulationMilestoneTier
            self.breakCultivationWarning = breakCultivationWarning
            self.creditedVO2Max = creditedVO2Max
            self.updatedAt = updatedAt
            self.sealReceipt = sealReceipt
            self.claimedWeek = claimedWeek
            self.syncEpoch = syncEpoch
        }

        var validProgress: Bool {
            (1...CultivationCurve.maxMajor).contains(major) &&
            (1...CultivationCurve.maxMinor).contains(minor) &&
            experience >= 0 && experience <= CultivationCurve.expRequired(major: major, minor: minor) + 0.001 &&
            syncEpoch >= 0 && syncEpoch < Int.max &&
            creditedSteps >= 0 && creditedActiveKcal >= 0 && creditedExerciseMinutes >= 0 &&
            tribulationCarrySpirit >= 0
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
            dayBaseline = try c.decodeIfPresent(DayBaseline.self, forKey: .dayBaseline)
            sleepInsightRolledToday = try c.decodeIfPresent(Bool.self, forKey: .sleepInsightRolledToday) ?? false
            tribulationCarrySpirit = try c.decodeIfPresent(Double.self, forKey: .tribulationCarrySpirit) ?? 0
            consecutiveRingDays = try c.decodeIfPresent(Int.self, forKey: .consecutiveRingDays) ?? 0
            lastStreakRewardTier = try c.decodeIfPresent(Int.self, forKey: .lastStreakRewardTier) ?? 0
            positiveRingDayKey = try c.decodeIfPresent(String.self, forKey: .positiveRingDayKey)
            lastTribulationMilestoneTier = try c.decodeIfPresent(Int.self, forKey: .lastTribulationMilestoneTier) ?? 0
            breakCultivationWarning = try c.decodeIfPresent(Bool.self, forKey: .breakCultivationWarning) ?? false
            creditedVO2Max = try c.decodeIfPresent(Double.self, forKey: .creditedVO2Max) ?? 0
            updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
            sealReceipt = try c.decodeIfPresent(SealReceipt.self, forKey: .sealReceipt)
            claimedWeek = try c.decodeIfPresent(String.self, forKey: .claimedWeek)
            syncEpoch = try c.decodeIfPresent(Int.self, forKey: .syncEpoch) ?? 0
        }
    }

    private var syncDayKey: String?
    private var sleepPenaltyAppliedToday: Bool = false
    private var meridianPenaltyAppliedToday: Bool = false
    private var dailyBaseGrantedToday: Bool = false
    private var sleepInsightRolledToday: Bool = false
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
    private var stateUpdatedAt: Date = .distantPast
    /// 显式重置世代（重开仙途 +1）；跨端同步时优先于境界高低。
    private var lastWritten: Snapshot?
    @Published private(set) var sealReceipt: SealReceipt?
    private(set) var claimedWeek: String?

    func claimAdventure(week: String, reward: Double) -> Bool {
        guard reward.isFinite, reward > 0, claimedWeek != week, !unreadableArchive else { return false }
        claimedWeek = week
        gainSpirit(reward)
        return true
    }

    private var syncEpoch: Int = 0
    /// 已发放 VO2 提升奖励的峰值（跨日保留）。
    private var creditedVO2Max: Double = 0
    /// 导入远端快照时抑制中间 save，避免 LWW 时间戳被冲掉或回推伴侣。
    private var suppressPersistence = false

    /// 供雷劫判定读取 HRV 加成。
    public var currentHRVBaseline: Double? { hrvBaseline }

    /// 当前存档 LWW 时间戳（伴侣同步用）。
    public var stateUpdatedAtForSync: Date { stateUpdatedAt }

    private let archiveURL: URL?
    private let reloadWidget: () -> Void
    private let resetOnboarding: () -> Void

    init(archiveURL: URL?, reloadWidget: @escaping () -> Void = {}, resetOnboarding: @escaping () -> Void = {}) {
        self.archiveURL = archiveURL
        self.reloadWidget = reloadWidget
        self.resetOnboarding = resetOnboarding
        load()
    }

    /// 伴侣导入结果：用于决定是否回推本机更高修为。
    public enum CompanionImportResult: Sendable {
        case applied
        case rejectedStaleOrEqual
        case rejectedLocalAhead
        case decodeFailed
        case storageUnavailable
    }

    /// 导出当前内存态为 JSON（含 updatedAt），供伴侣同步。
    public func exportStateData() -> Data? {
        guard persistenceWarning == nil else { return nil }
        return try? encoder.encode(makeSnapshot(updatedAt: stateUpdatedAt))
    }

    /// 导入对端存档：
    /// 1) `syncEpoch` 更高者整包覆盖（重开仙途不会被旧高境界盖回）
    /// 2) 同世代：修为更高优先；同进度再比 `updatedAt`
    /// 不触发 `onDidSave`。
    @discardableResult
    public func applyImportedStateData(_ data: Data) -> CompanionImportResult {
        guard persistenceWarning == nil else { return .storageUnavailable }
        guard let snap = try? decoder.decode(Snapshot.self, from: data),
              snap.validProgress else { return .decodeFailed }

        if snap.syncEpoch < syncEpoch {
            return .rejectedLocalAhead
        }
        if snap.syncEpoch == syncEpoch {
            let progress = Self.compareCultivationProgress(remote: snap, local: makeSnapshot(updatedAt: stateUpdatedAt))
            if progress < 0 { return .rejectedLocalAhead }
            if progress == 0, snap.updatedAt <= stateUpdatedAt { return .rejectedStaleOrEqual }
        }
        suppressPersistence = true
        applySnapshot(snap, rollDay: true)
        suppressPersistence = false
        persistSnapshot(makeSnapshot(updatedAt: stateUpdatedAt), notifyCompanion: false)
        return persistenceWarning == nil ? .applied : .storageUnavailable
    }

    /// >0 远端更高；<0 本地更高；0 同进度。
    private static func compareCultivationProgress(remote: Snapshot, local: Snapshot) -> Int {
        if remote.major != local.major { return remote.major > local.major ? 1 : -1 }
        let remoteDrop = remote.demotionAppliedForStreakKey ?? ""
        let localDrop = local.demotionAppliedForStreakKey ?? ""
        if remoteDrop != localDrop { return remoteDrop > localDrop ? 1 : -1 }
        if remote.minor != local.minor { return remote.minor > local.minor ? 1 : -1 }
        // 同一大境界内，已经发生的失败或降境不能被旧的高分覆盖。
        let remoteLock = remote.tribulationLockoutUntil ?? .distantPast
        let localLock = local.tribulationLockoutUntil ?? .distantPast
        if remoteLock != localLock { return remoteLock > localLock ? 1 : -1 }
        let remoteExp = remote.experience + remote.tribulationCarrySpirit
        let localExp = local.experience + local.tribulationCarrySpirit
        if abs(remoteExp - localExp) < 0.5 { return 0 }
        return remoteExp > localExp ? 1 : -1
    }

    public var majorRealm: MajorRealm { MajorRealm.clampedMajor(major) }
    public var minorStage: MinorRealmStage { MajorRealm.clampedMinor(minor) }

    public func expRequiredNow() -> Double {
        CultivationCurve.expRequired(major: major, minor: minor)
    }

    public var progressUnit: Double {
        let need = expRequiredNow()
        return CultivationProgressResolver.progressFraction(
            experience: experience, expRequired: need, awaitingTribulation: awaitingTribulation
        )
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
        let days = Int(ceil(until.timeIntervalSinceNow / 86_400))
        return max(1, days)
    }

    public var currentTribulationChallenge: TribulationChallenge? {
        TribulationChallenge.whenBreakingFrom(major: major)
    }

    /// 从磁盘重新读取（手表与手机切换前台时调用，便于共享容器写入后刷新）。
    public func reloadFromDisk() {
        if persistenceWarning != nil && !unreadableArchive { save() } else { load() }
    }

    /// 增加修为（未满圆满时自动晋升小境界；圆满则封顶并等待渡劫）。
    /// 待劫期间改为写入积蓄，破境后带入下一境。
    public func gainSpirit(_ amount: Double) {
        guard !unreadableArchive, amount.isFinite, amount > 0 else { return }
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
                tribulationCarrySpirit += exp - cap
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

    /// 测试：一键升到终境证道成仙 · 圆满。
    public func debugJumpToMaxRealm() {
        tribulationLockoutUntil = nil
        major = CultivationCurve.maxMajor
        minor = CultivationCurve.maxMinor
        experience = CultivationCurve.expRequired(major: major, minor: minor)
        awaitingTribulation = false
        tribulationStartedAt = nil
        tribulationCarrySpirit = 0
        save()
    }

    /// 从 HealthKit 当日指标增量结算灵力；返回实际增加的修为。
    @discardableResult
    public func applyHealthMetrics(_ metrics: CultivationDayMetrics) -> Double {
        guard !unreadableArchive, metrics.hasReadings else { return 0 }
        // 一次同步只提交完整快照，避免伴侣收到奖励已入账、标记尚未更新的中间状态。
        let wasSuppressed = suppressPersistence
        suppressPersistence = true
        defer {
            suppressPersistence = wasSuppressed
            save()
        }
        lastRetentionMessage = nil
        rollSyncDayIfNeeded()
        applyDebuffsIfNeeded(metrics: metrics)
        if dayBaseline == nil {
            dayBaseline = DayBaseline(rhr: restingHRBaseline, hrv: hrvBaseline)
        }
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

        var credited = ActiveSpiritInputs(
            activeKcal: creditedActiveKcal, exerciseMinutes: creditedExerciseMinutes, steps: creditedSteps
        )
        let raw = CultivationSpiritFormulas.settleActivity(
            ActiveSpiritInputs(activeKcal: metrics.activeKcal, exerciseMinutes: metrics.exerciseMinutes, steps: metrics.steps),
            credited: &credited
        )
        creditedActiveKcal = credited.activeKcal
        creditedSteps = credited.steps
        creditedExerciseMinutes = credited.exerciseMinutes

        if raw > 0 {
            let outdoor = CultivationSpiritFormulas.outdoorBlessingMultiplier(hasOutdoorWorkout: metrics.hasOutdoorWorkoutToday)
            let meridianMul = hasMeridianBlock ? 0.9 : 1.0
            totalGain += creditAndGainSpirit(
                raw: raw,
                multiplier: mentalMultiplier * spiritGainPenalty * outdoor * meridianMul * constitutionMultiplier
            )
        }

        let vo2Raw = CultivationSpiritFormulas.vo2ImprovementSpirit(
            current: metrics.vo2Max,
            creditedPeak: creditedVO2Max
        )
        if let vo2 = metrics.vo2Max, vo2 > 0 {
            let nascent = CultivationSpiritFormulas.nascentSoulVO2Multiplier(
                majorLevel: major,
                hasVO2Reading: true
            )
            if creditedVO2Max <= 0 {
                // 首次感应：记下基线并发放少量开悟，避免一次发放大额
                creditedVO2Max = vo2
                totalGain += creditAndGainSpirit(
                    raw: CultivationSpiritFormulas.vo2FirstSightSpirit,
                    multiplier: mentalMultiplier * spiritGainPenalty * constitutionMultiplier * nascent
                )
            } else if vo2Raw > 0 {
                totalGain += creditAndGainSpirit(
                    raw: vo2Raw,
                    multiplier: mentalMultiplier * spiritGainPenalty * constitutionMultiplier * nascent
                )
                creditedVO2Max = max(creditedVO2Max, vo2)
            }
        }

        if !sleepInsightRolledToday, minor < 4, let fraction = metrics.deepSleepFraction, fraction > 0.2 {
            sleepInsightRolledToday = true
            if CultivationSpiritFormulas.rollSleepInsight(deepSleepFraction: fraction) {
                applySleepInsightSkip()
                lastRetentionMessage = "夜有所悟，修为精进"
            }
        }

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
        guard !unreadableArchive, kcalDelta.isFinite, exerciseMinutesDelta.isFinite else { return 0 }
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

    var isAtSummit: Bool {
        major == CultivationCurve.maxMajor && minor == CultivationCurve.maxMinor && progressUnit >= 1
    }

    func solveSeal(day: String, path: [DailySealPuzzle.Seal]) {
        guard !unreadableArchive, day == CultivationPersistence.dayKey(),
              (sealReceipt?.day ?? "") < day, DailySealPuzzle(day: day).solves(path) else { return }
        let amount = isAtSummit ? 0 : DailySealPuzzle.reward(need: expRequiredNow())
        sealReceipt = SealReceipt(day: day, amount: Int(amount))
        if amount > 0 { gainSpirit(amount) } else { save() }
    }

    public func resetProgress() {
        unreadableArchive = false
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
        sleepInsightRolledToday = false
        dayBaseline = nil
        tribulationCarrySpirit = 0
        consecutiveRingDays = 0
        lastStreakRewardTier = 0
        positiveRingDayKey = nil
        lastTribulationMilestoneTier = 0
        breakCultivationWarning = false
        lastRetentionMessage = nil
        creditedVO2Max = 0
        // 提升世代，强制对端接受重置后的低境界，避免「重开仙途又被同步回满级」
        syncEpoch += 1
        resetOnboarding()
        save()
    }

    private func rollSyncDayIfNeeded() {
        let key = CultivationPersistence.dayKey()
        guard syncDayKey != key else { return }
        mentalMultiplier = 1
        lastRetentionMessage = nil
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
        sleepInsightRolledToday = false
        dayBaseline = nil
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
        if metrics.yesterdayKnown && ringStreakDayKey != todayKey {
            ringStreakDayKey = todayKey
            if metrics.anyRingClosedYesterday {
                consecutiveNoRingDays = 0
                breakCultivationWarning = false
            } else {
                consecutiveNoRingDays += 1
                // Yesterday can arrive after today's first closed ring.
                consecutiveRingDays = positiveRingDayKey == todayKey ? 1 : 0
                lastStreakRewardTier = 0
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

        guard metrics.yesterdayKnown, consecutiveNoRingDays >= CultivationRetentionRules.breakCultivationDemotionDays else { return }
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
        if let base = dayBaseline?.rhr {
            restingHRBaseline = base * 0.9 + today * 0.1
        } else {
            restingHRBaseline = today
        }
        return restingHRBaseline
    }

    private func updateHRVBaseline(today: Double?) {
        guard let today else { return }
        if let base = dayBaseline?.hrv {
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
        guard let url = archiveURL else {
            persistenceWarning = "暂时无法访问存档位置。"
            unreadableArchive = true
            return
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as NSError where
            (error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError) ||
            (error.domain == NSPOSIXErrorDomain && error.code == Int(ENOENT)) {
            return
        } catch {
            persistenceWarning = "存档暂不可读，已暂停覆盖。解锁设备后请重试。"
            unreadableArchive = true
            return
        }
        guard let snap = try? decoder.decode(Snapshot.self, from: data), snap.validProgress else {
            unreadableArchive = true
            persistenceWarning = "无法读取存档，已暂停覆盖。请保留应用并重试。"
            return
        }
        unreadableArchive = false
        persistenceWarning = nil
        if lastWritten == snap {
            rollSyncDayIfNeeded()
            return
        }
        lastWritten = snap
        applySnapshot(snap, rollDay: true)
    }

    private func applySnapshot(_ snap: Snapshot, rollDay: Bool) {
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
        sleepInsightRolledToday = snap.sleepInsightRolledToday
        dayBaseline = snap.dayBaseline
        tribulationCarrySpirit = max(0, snap.tribulationCarrySpirit)
        consecutiveRingDays = max(0, snap.consecutiveRingDays)
        lastStreakRewardTier = max(0, snap.lastStreakRewardTier)
        positiveRingDayKey = snap.positiveRingDayKey
        lastTribulationMilestoneTier = max(0, snap.lastTribulationMilestoneTier)
        breakCultivationWarning = snap.breakCultivationWarning
        creditedVO2Max = max(0, snap.creditedVO2Max)
        stateUpdatedAt = snap.updatedAt
        if (snap.sealReceipt?.day ?? "") > (sealReceipt?.day ?? "") {
            sealReceipt = snap.sealReceipt
        }
        claimedWeek = [snap.claimedWeek, claimedWeek].compactMap { $0 }.max()
        syncEpoch = max(0, snap.syncEpoch)
        mentalMultiplier = CultivationSpiritFormulas.sleepMultiplier(hours: nil)

        if rollDay {
            rollSyncDayIfNeeded()
        }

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
            if awaitingTribulation || experience >= cap {
                experience = min(experience, cap)
                markAwaitingTribulation()
            } else {
                awaitingTribulation = false
            }
        }
    }

    private func makeSnapshot(updatedAt: Date) -> Snapshot {
        Snapshot(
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
            sleepInsightRolledToday: sleepInsightRolledToday,
            dayBaseline: dayBaseline,
            tribulationCarrySpirit: tribulationCarrySpirit,
            consecutiveRingDays: consecutiveRingDays,
            lastStreakRewardTier: lastStreakRewardTier,
            positiveRingDayKey: positiveRingDayKey,
            lastTribulationMilestoneTier: lastTribulationMilestoneTier,
            breakCultivationWarning: breakCultivationWarning,
            creditedVO2Max: creditedVO2Max,
            updatedAt: updatedAt,
            sealReceipt: sealReceipt,
            claimedWeek: claimedWeek,
            syncEpoch: syncEpoch
        )
    }

    private func save() {
        guard !suppressPersistence, !unreadableArchive else { return }
        if persistenceWarning == nil, lastWritten == makeSnapshot(updatedAt: stateUpdatedAt) { return }
        stateUpdatedAt = Date()
        persistSnapshot(makeSnapshot(updatedAt: stateUpdatedAt), notifyCompanion: true)
    }

    private func persistSnapshot(_ snap: Snapshot, notifyCompanion: Bool) {
        guard !unreadableArchive else { return }
        do {
            let data = try encoder.encode(snap)
            try CultivationPersistence.writeStateData(data, to: archiveURL)
            if persistenceWarning != nil { persistenceWarning = nil }
            let previous = lastWritten
            lastWritten = snap
            if previous?.major != snap.major || previous?.minor != snap.minor ||
                previous?.awaitingTribulation != snap.awaitingTribulation ||
                previous.map({ ($0.experience / expRequiredNow() * 100).rounded() }) != (progressUnit * 100).rounded() {
                reloadWidget()
            }
            if notifyCompanion {
                onDidSave?()
            }
        } catch {
            persistenceWarning = "进度尚未保存，请检查可用空间并重新打开首页。"
        }
    }
}
