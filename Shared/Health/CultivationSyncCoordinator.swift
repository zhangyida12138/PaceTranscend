import Combine
import Foundation
import HealthKit
#if os(iOS)
import UIKit
#endif

/// 协调 HealthKit 拉取与本地修为写入（主线程）。
@MainActor
public final class CultivationSyncCoordinator: ObservableObject {
    public static let shared = CultivationSyncCoordinator()

    @Published public private(set) var isSyncing = false
    @Published public private(set) var isRequestingHealthAccess = false
    @Published public private(set) var isEvaluatingTribulation = false
    @Published public private(set) var healthAuthorized = false
    @Published public private(set) var lastSyncMessage: String?
    @Published public private(set) var todayMetrics: CultivationDayMetrics?
    @Published public private(set) var activeStatusTags: [CultivationStatusTag] = []
    @Published public private(set) var tribulationEvaluation: TribulationEvaluation?
    @Published public var pendingTribulationOutcome: TribulationOutcome?
    /// 用户已走过授权流程（HealthKit 读权限状态常仍为 notDetermined）。
    @Published public private(set) var didPromptHealthAuth = false

    /// 日指标写入 Store 后的旁路钩子（由 Composition 接线到 Adventure 等 Feature，避免 Health→Features）。
    public var onMetricsApplied: ((CultivationDayMetrics) -> Void)?

    private var displayDay = CultivationPersistence.dayKey()
    private var refreshAfterRollover = false

    /// 过午夜不再展示昨日读数。若旧查询尚未返回，等它退出后再发起一次。
    func invalidateYesterday() {
        let day = CultivationPersistence.dayKey()
        guard day != displayDay else { return }
        displayDay = day
        todayMetrics = nil
        activeStatusTags = []
        lastSyncMessage = nil
        if isSyncing { refreshAfterRollover = true }
    }

    private let healthStore = HKHealthStore()
    private let cultivationStore: CultivationLocalStore
    private static let didPromptKey = "cultivation.didPromptHealthAuth"

    private init() {
        cultivationStore = CultivationLocalStore.shared
        didPromptHealthAuth = UserDefaults.standard.bool(forKey: Self.didPromptKey)
        refreshAuthorizationState()
    }

    public func refreshAuthorizationState() {
        guard HealthKitCultivationService.isAvailable else {
            healthAuthorized = false
            return
        }
        let workoutStatus = healthStore.authorizationStatus(for: HKObjectType.workoutType())
        // 读类型的 authorizationStatus 几乎总是 notDetermined，不能据此判定拒绝。
        // 写入 Workout 已授权 → 一定走过弹窗，可读。
        if workoutStatus == .sharingAuthorized {
            healthAuthorized = true
            markHealthPrompted()
            return
        }
        // 已弹过授权窗：即使拒绝「写入锻炼」，读取仍可能可用；UI 视为已沟通灵脉并允许尝试同步。
        if didPromptHealthAuth {
            healthAuthorized = true
            return
        }
        healthAuthorized = false
    }

    public func requestHealthAccess() async {
        await requestHealthAccess(userInitiated: true)
    }

    /// - Parameter userInitiated: 用户点击「沟通灵脉」时为 true；系统若不再弹窗则尝试同步并给出引导。
    private func requestHealthAccess(userInitiated: Bool) async {
        guard HealthKitCultivationService.isAvailable else {
            lastSyncMessage = "此设备暂不支持健康数据"
            return
        }

        if isRequestingHealthAccess { return }
        isRequestingHealthAccess = true
        defer { isRequestingHealthAccess = false }

        let canShowSheet = canPresentHealthAuthorizationSheet()

        // 系统不再弹窗：仍标记已询问，并尝试读取（拒绝写入 ≠ 拒绝读取）。
        if userInitiated && !canShowSheet {
            markHealthPrompted()
            healthAuthorized = true
            await syncTodayFromHealthKit()
            if lastSyncMessage == nil {
                #if os(watchOS)
                lastSyncMessage = "请在 iPhone「健康 › 头像 › App」中允许本应用"
                #else
                lastSyncMessage = "请在「健康 › 右上角头像 › App」中打开本应用的数据权限"
                #endif
                openHealthPermissionHelp()
            }
            return
        }

        do {
            #if os(watchOS)
            lastSyncMessage = "请看手表或 iPhone 上的健康授权弹窗"
            #else
            lastSyncMessage = "请在弹窗中允许健康数据"
            #endif
            try await HealthKitCultivationService.requestAuthorization(healthStore: healthStore)
            markHealthPrompted()
            // 弹窗结束后：读权限 API 不可靠；只要未抛错即视为已沟通，再以同步结果纠偏。
            healthAuthorized = true
            lastSyncMessage = "灵脉已通"
            await syncTodayFromHealthKit()
        } catch {
            healthAuthorized = false
            lastSyncMessage = CultivationUserFacingMessage.authFailure(error)
            // 配置/签名错误时不要记「已询问」，否则会误以为授权过且健康列表里永远没有本 App
            if CultivationUserFacingMessage.isHealthKitConfigurationError(error) {
                clearHealthPromptFlag()
                #if os(watchOS)
                lastSyncMessage = CultivationUserFacingMessage.healthMissingFromHealthAppGuidance
                #endif
            } else {
                markHealthPrompted()
            }
            if userInitiated {
                openHealthPermissionHelp()
            }
        }
    }

    /// 系统是否还可能弹出 HealthKit 授权窗（仅未决定过写入权限时）。
    private func canPresentHealthAuthorizationSheet() -> Bool {
        healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .notDetermined
    }

    /// 读权限无法可靠查询；仅当数量类型显式 sharingDenied 时视为拒绝（极少见）。
    private func isHealthShareDenied() -> Bool {
        if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
           healthStore.authorizationStatus(for: energy) == .sharingDenied {
            return true
        }
        return false
    }

    private func openHealthPermissionHelp() {
        #if os(iOS)
        if let healthURL = URL(string: "x-apple-health://") {
            UIApplication.shared.open(healthURL) { opened in
                if !opened, let settings = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settings)
                }
            }
        } else if let settings = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settings)
        }
        #elseif os(watchOS)
        // watchOS 无法打开「健康」URL；仅依赖界面提示，引导用户去 iPhone 操作
        #endif
    }

    public func syncTodayFromHealthKit() async {
        _ = await refreshHealthData()
    }

    /// Report the actual fetch and persistence result to the background scheduler.
    func refreshHealthData() async -> Bool {
        guard !Task.isCancelled else { return false }
        if cultivationStore.persistenceWarning != nil {
            cultivationStore.reloadFromDisk()
            if let warning = cultivationStore.persistenceWarning {
                lastSyncMessage = warning
                return false
            }
        }
        guard HealthKitCultivationService.isAvailable else { return false }
        invalidateYesterday()
        guard !isSyncing else { return false }
        let requestedDay = CultivationPersistence.dayKey()

        refreshAuthorizationState()
        // 已弹过授权且未明确拒绝时，允许拉取（读权限无法可靠查询）
        let mayRead = healthAuthorized || (didPromptHealthAuth && !isHealthShareDenied())
        guard mayRead else {
            if !didPromptHealthAuth {
                lastSyncMessage = "请先连接健康数据"
            }
            return false
        }
        if !healthAuthorized && mayRead {
            healthAuthorized = true
        }

        isSyncing = true
        defer {
            isSyncing = false
            if refreshAfterRollover {
                refreshAfterRollover = false
                Task { await self.syncTodayFromHealthKit() }
            }
        }

        do {
            let generation = cultivationStore.resetGeneration
            let metrics = try await HealthKitCultivationService.fetchTodayMetrics(healthStore: healthStore)
            guard generation == cultivationStore.resetGeneration, requestedDay == CultivationPersistence.dayKey(), !Task.isCancelled else { return false }
            todayMetrics = metrics
            guard metrics.hasReadings else {
                activeStatusTags = []
                lastSyncMessage = metrics.hasDisplayReadings
                    ? "已同步，今日活动读数为零。"
                    : "暂未读到今日活动或昨夜睡眠。请稍后刷新，或在健康中检查读取权限。"
                return true
            }
            let gained = cultivationStore.applyHealthMetrics(metrics)
            if let warning = cultivationStore.persistenceWarning {
                lastSyncMessage = warning
                return false
            }
            onMetricsApplied?(metrics)
            NotificationCenter.default.post(
                name: CultivationSessionEvents.healthMetricsDidApply,
                object: metrics
            )

            rebuildStatusTags(metrics: metrics)
            if let retention = cultivationStore.lastRetentionMessage {
                lastSyncMessage = retention
            } else if gained > 0 {
                lastSyncMessage = String(format: "吸纳灵力 +%.0f", gained)
            } else {
                lastSyncMessage = "已与健康数据同步"
            }
            await evaluateTribulationIfNeeded()
            return !Task.isCancelled && cultivationStore.persistenceWarning == nil
        } catch {
            guard requestedDay == CultivationPersistence.dayKey(), !Task.isCancelled else { return false }
            todayMetrics = nil
            activeStatusTags = []
            lastSyncMessage = CultivationUserFacingMessage.syncFailure(error)
            let text = error.localizedDescription.lowercased()
            let ns = error as NSError
            let authBlocked = text.contains("denied")
                || text.contains("not authorized")
                || (ns.domain == "com.apple.healthkit" && ns.code == 5 && !didPromptHealthAuth)
            // 已弹过授权后，读类型仍常报 notDetermined，不应把「已沟通」打回未授权（Watch 会像点了没反应）。
            if authBlocked {
                healthAuthorized = false
            }
            return false
        }
    }

    /// 读取 HealthKit 并自动判定当前雷劫（成功 / 超时失败）。
    public func evaluateTribulationIfNeeded() async {
        guard cultivationStore.awaitingTribulation,
              cultivationStore.minor == 4,
              !cultivationStore.isInTribulationLockout
        else {
            tribulationEvaluation = nil
            return
        }

        guard HealthKitCultivationService.isAvailable else { return }
        guard !isEvaluatingTribulation else { return }
        isEvaluatingTribulation = true
        defer { isEvaluatingTribulation = false }

        cultivationStore.markAwaitingTribulation()

        do {
            let started = cultivationStore.tribulationStartedAt
            let level = cultivationStore.major
            let eval = try await TribulationHealthEvaluator.evaluate(
                breakingFromMajor: cultivationStore.major,
                tribulationStartedAt: cultivationStore.tribulationStartedAt,
                healthStore: healthStore
            )
            guard !Task.isCancelled, cultivationStore.awaitingTribulation,
                  cultivationStore.major == level, cultivationStore.tribulationStartedAt == started else { return }
            tribulationEvaluation = eval

            if eval.isFulfilled {
                outcomeLevel = level
                cultivationStore.resolveTribulationSuccess()
                pendingTribulationOutcome = .success
                lastSyncMessage = "\(eval.challenge.name)已通过，境界已提升"
            } else if eval.didTimeOut {
                outcomeLevel = level
                cultivationStore.resolveTribulationFailure()
                pendingTribulationOutcome = .timeoutFailure
                lastSyncMessage = "雷劫未应，元气散逸"
            } else {
                cultivationStore.applyTribulationProgressMilestone(progress: eval.progress)
                if let retention = cultivationStore.lastRetentionMessage {
                    lastSyncMessage = retention
                }
            }
        } catch {
            lastSyncMessage = CultivationUserFacingMessage.tribulationFailure(error)
        }
    }

    public private(set) var outcomeLevel: Int?

    public func clearPendingTribulationOutcome() {
        outcomeLevel = nil
        pendingTribulationOutcome = nil
    }

    public func clearLastSyncMessage() {
        todayMetrics = nil
        activeStatusTags = []
        tribulationEvaluation = nil
        clearPendingTribulationOutcome()
        lastSyncMessage = nil
    }

    private func markHealthPrompted() {
        didPromptHealthAuth = true
        UserDefaults.standard.set(true, forKey: Self.didPromptKey)
    }

    private func clearHealthPromptFlag() {
        didPromptHealthAuth = false
        UserDefaults.standard.set(false, forKey: Self.didPromptKey)
    }

    private func rebuildStatusTags(metrics: CultivationDayMetrics) {
        var tags: [CultivationStatusTag] = []
        if metrics.isExercisingRecently {
            tags.append(.refining)
        }
        if cultivationStore.spiritGainPenalty < 1 {
            tags.append(.innerDemon)
        }
        if cultivationStore.hasMeridianBlock || metrics.sedentaryOverTwoHours {
            tags.append(.meridianBlock)
        }
        if metrics.hasOutdoorWorkoutToday {
            tags.append(.blessedRealm)
        }
        if let h = metrics.lastNightSleepHours, h >= 7, h <= 9 {
            tags.append(.clearMind)
        }
        if cultivationStore.constitutionMultiplier >= 1.25 {
            tags.append(.strongBody)
        }
        if cultivationStore.consecutiveRingDays >= 3 {
            tags.append(.continuousCultivation)
        }
        if cultivationStore.breakCultivationWarning {
            tags.append(.breakWarning)
        }
        if metrics.vo2Max != nil {
            tags.append(.nascentBreath)
        }
        activeStatusTags = tags
    }
}
