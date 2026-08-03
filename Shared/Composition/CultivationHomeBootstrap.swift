import Foundation

/// 组合根辅助：唯一允许同时触达 Health / Weather / Features 的编排层。
/// 入口 View 只调用此处，避免 iPhone / Watch 复制 bootstrap。
@MainActor
public enum CultivationHomeBootstrap {
    public struct Options: Sendable {
        public var requestNotifications: Bool
        public var scheduleBackgroundRefresh: Bool
        public var refreshAdventure: Bool

        public init(
            requestNotifications: Bool = true,
            scheduleBackgroundRefresh: Bool = false,
            refreshAdventure: Bool = false
        ) {
            self.requestNotifications = requestNotifications
            self.scheduleBackgroundRefresh = scheduleBackgroundRefresh
            self.refreshAdventure = refreshAdventure
        }

        public static let iPhone = Options(
            requestNotifications: true,
            scheduleBackgroundRefresh: true,
            refreshAdventure: true
        )

        public static let watch = Options(
            requestNotifications: true,
            scheduleBackgroundRefresh: false,
            refreshAdventure: false
        )
    }

    /// 合并并发的冷启动 / 回前台，避免 `.task` 与 `scenePhase` 双触发。
    private static var inFlight: Task<Bool, Never>?
    private static var lastCompletedAt: Date?

    /// - Returns: 通知是否已授权（含 provisional / ephemeral）；通知请求本身延后，不挡首屏。
    @discardableResult
    public static func runActive(
        sync: CultivationSyncCoordinator,
        weather: WeatherBackdropController,
        options: Options
    ) async -> Bool {
        await coalesce {
            await performRefresh(
                store: nil,
                sync: sync,
                weather: weather,
                options: options,
                reloadDisk: false,
                companionTimeout: 800_000_000
            )
        }
    }

    public static func runBecomeActive(
        store: CultivationLocalStore,
        sync: CultivationSyncCoordinator,
        weather: WeatherBackdropController,
        options: Options
    ) async {
        // 冷启动后立刻再跑一遍无收益（`.task` 与 `.active` 几乎同时）
        if let last = lastCompletedAt, Date().timeIntervalSince(last) < 2.0 {
            return
        }
        _ = await coalesce {
            await performRefresh(
                store: store,
                sync: sync,
                weather: weather,
                options: options,
                reloadDisk: true,
                companionTimeout: 900_000_000
            )
        }
    }

    public static func runResignActive() {
        CultivationCompanionSync.shared.stopForegroundHeartbeat()
        CultivationCompanionSync.shared.pushLocalStateIfNeeded()
    }

    private static func coalesce(_ body: @escaping @MainActor () async -> Bool) async -> Bool {
        if let existing = inFlight {
            return await existing.value
        }
        let task = Task { @MainActor in
            await body()
        }
        inFlight = task
        let result = await task.value
        if inFlight == task {
            inFlight = nil
        }
        lastCompletedAt = Date()
        return result
    }

    private static func performRefresh(
        store: CultivationLocalStore?,
        sync: CultivationSyncCoordinator,
        weather: WeatherBackdropController,
        options: Options,
        reloadDisk: Bool,
        companionTimeout: UInt64
    ) async -> Bool {
        if reloadDisk {
            store?.reloadFromDisk()
        }

        sync.refreshAuthorizationState()
        if options.refreshAdventure {
            AdventureCoordinator.shared.refreshQuestIdentity()
        }
        if options.scheduleBackgroundRefresh {
            CultivationBackgroundRefresh.schedule()
        }

        // 伴侣 / Health / 天气并行，缩短关键路径墙钟时间
        let needsHealth = sync.healthAuthorized
        async let companionDone: Void = CultivationCompanionSync.shared.reconcileWithCompanion(
            timeoutNanoseconds: companionTimeout
        )
        async let weatherDone: Void = weather.refresh()
        if needsHealth {
            async let healthDone: Void = sync.syncTodayFromHealthKit()
            _ = await (companionDone, healthDone, weatherDone)
        } else {
            _ = await (companionDone, weatherDone)
        }

        CultivationCompanionSync.shared.pushLocalStateIfNeeded()
        // 心跳延后，避免与刚结束的 reconcile 叠第三轮
        CultivationCompanionSync.shared.startForegroundHeartbeat(initialDelayNanoseconds: 3_000_000_000)

        // 通知授权不挡首屏；后台申请后由入口自行刷新 flag 亦可
        if options.requestNotifications {
            Task { @MainActor in
                let ok = await AdventureNotificationScheduler.requestAuthorization()
                if ok {
                    await AdventureNotificationScheduler.scheduleWeeklyInvite()
                }
            }
        }

        return await currentNotificationAuthorized()
    }

    private static func currentNotificationAuthorized() async -> Bool {
        await AdventureNotificationScheduler.isAuthorized()
    }
}
