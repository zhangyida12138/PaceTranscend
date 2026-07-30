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

    private let healthStore = HKHealthStore()
    private let cultivationStore: CultivationLocalStore
    private static let didPromptKey = "cultivation.didPromptHealthAuth"

    private init() {
        cultivationStore = CultivationLocalStore.shared
        didPromptHealthAuth = UserDefaults.standard.bool(forKey: Self.didPromptKey)
        refreshAuthorizationState()
    }

    public func refreshAuthorizationState() {
        guard HealthKitCultivationService.isAvailable,
              let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
        else {
            healthAuthorized = false
            return
        }
        let energyStatus = healthStore.authorizationStatus(for: energy)
        let workoutStatus = healthStore.authorizationStatus(for: HKObjectType.workoutType())

        // 用户点过「不允许」→ 未授权，但不再自动弹窗（didPrompt 已持久化）
        if energyStatus == .sharingDenied || workoutStatus == .sharingDenied {
            healthAuthorized = false
            return
        }
        if energyStatus == .sharingAuthorized || workoutStatus == .sharingAuthorized {
            healthAuthorized = true
            markHealthPrompted()
            return
        }
        // 读权限常为 notDetermined：仅在已走过授权流程且未拒绝写入时，才允许尝试同步
        // 若曾拒绝过系统弹窗，workout 会是 denied（上面已处理）；此处避免「仅点过询问」就当成已授权
        healthAuthorized = false
    }

    /// 仅首次启动自动弹健康授权；拒绝或已询问过后不再主动弹出。
    public func requestHealthAccessOnFirstLaunchIfNeeded() async {
        refreshAuthorizationState()
        if !didPromptHealthAuth && canPresentHealthAuthorizationSheet() {
            await requestHealthAccess(userInitiated: false)
            return
        }
        if healthAuthorized {
            await syncTodayFromHealthKit()
        }
    }

    public func requestHealthAccess() async {
        await requestHealthAccess(userInitiated: true)
    }

    /// - Parameter userInitiated: 用户点击「连接健康数据」时为 true；系统若不再弹窗则引导去设置/健康。
    private func requestHealthAccess(userInitiated: Bool) async {
        guard HealthKitCultivationService.isAvailable else {
            lastSyncMessage = "此设备暂不支持健康数据"
            return
        }

        let canShowSheet = canPresentHealthAuthorizationSheet()

        // 用户再次点击且系统不会再弹授权窗 → 直接引导去「健康 / 设置」
        if userInitiated && !canShowSheet {
            #if os(watchOS)
            lastSyncMessage = "请在 iPhone「健康 › 头像 › App」中允许本应用"
            #else
            lastSyncMessage = "请在「健康 › 右上角头像 › App」中打开本应用的数据权限"
            #endif
            openHealthPermissionHelp()
            return
        }

        do {
            try await HealthKitCultivationService.requestAuthorization(healthStore: healthStore)
            markHealthPrompted()
            refreshAuthorizationState()
            // 授权弹窗关闭后，写入类状态可判定；读类型仍可能是 notDetermined，允许尝试同步
            if isHealthShareDenied() {
                healthAuthorized = false
                lastSyncMessage = "未开启健康权限，可点按钮前往「健康」中允许"
                if userInitiated {
                    openHealthPermissionHelp()
                }
            } else {
                healthAuthorized = true
                lastSyncMessage = "灵脉已通"
                await syncTodayFromHealthKit()
            }
        } catch {
            markHealthPrompted()
            healthAuthorized = false
            lastSyncMessage = CultivationUserFacingMessage.authFailure(error)
            if userInitiated {
                openHealthPermissionHelp()
            }
        }
    }

    /// 系统是否还可能弹出 HealthKit 授权窗（仅未决定过写入权限时）。
    private func canPresentHealthAuthorizationSheet() -> Bool {
        healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .notDetermined
    }

    private func isHealthShareDenied() -> Bool {
        if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
           healthStore.authorizationStatus(for: energy) == .sharingDenied {
            return true
        }
        return healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingDenied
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
        guard HealthKitCultivationService.isAvailable else { return }
        guard !isSyncing else { return }

        refreshAuthorizationState()
        // 已弹过授权且未明确拒绝时，允许拉取（读权限无法可靠查询）
        let mayRead = healthAuthorized || (didPromptHealthAuth && !isHealthShareDenied())
        guard mayRead else {
            if !didPromptHealthAuth {
                lastSyncMessage = "请先沟通灵脉"
            }
            return
        }
        if !healthAuthorized && mayRead {
            healthAuthorized = true
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            let metrics = try await HealthKitCultivationService.fetchTodayMetrics(healthStore: healthStore)
            todayMetrics = metrics
            let gained = cultivationStore.applyHealthMetrics(metrics)
            rebuildStatusTags(metrics: metrics)
            onMetricsApplied?(metrics)
            NotificationCenter.default.post(
                name: CultivationSessionEvents.healthMetricsDidApply,
                object: metrics
            )
            if let retention = cultivationStore.lastRetentionMessage {
                lastSyncMessage = retention
            } else if gained > 0 {
                lastSyncMessage = String(format: "吸纳灵力 +%.0f", gained)
            } else {
                lastSyncMessage = "已与健康数据同步"
            }
            await evaluateTribulationIfNeeded()
        } catch {
            lastSyncMessage = CultivationUserFacingMessage.syncFailure(error)
            let text = error.localizedDescription.lowercased()
            if text.contains("authorization") || text.contains("not determined") || text.contains("denied") {
                // 保持 didPrompt，避免再次自动弹窗
                healthAuthorized = false
            }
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
            let eval = try await TribulationHealthEvaluator.evaluate(
                breakingFromMajor: cultivationStore.major,
                tribulationStartedAt: cultivationStore.tribulationStartedAt,
                healthStore: healthStore
            )
            tribulationEvaluation = eval

            if eval.isFulfilled {
                pendingTribulationOutcome = .success
                lastSyncMessage = "\(eval.challenge.name)条件圆满，雷劫可破！"
            } else if eval.didTimeOut {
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

    public func clearPendingTribulationOutcome() {
        pendingTribulationOutcome = nil
    }

    public func clearLastSyncMessage() {
        lastSyncMessage = nil
    }

    private func markHealthPrompted() {
        didPromptHealthAuth = true
        UserDefaults.standard.set(true, forKey: Self.didPromptKey)
    }

    private func rebuildStatusTags(metrics: CultivationDayMetrics) {
        var tags: [CultivationStatusTag] = []
        if metrics.isExercisingRecently {
            tags.append(.refining)
        }
        if cultivationStore.hasInnerDemonDebuff || metrics.sleptAfter2AM || metrics.steps < 1000 {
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
        activeStatusTags = tags
    }
}
