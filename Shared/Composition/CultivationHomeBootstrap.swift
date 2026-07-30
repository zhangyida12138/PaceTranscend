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

    /// - Returns: 通知是否已授权（含 provisional / ephemeral）。
    @discardableResult
    public static func runActive(
        sync: CultivationSyncCoordinator,
        weather: WeatherBackdropController,
        options: Options
    ) async -> Bool {
        sync.refreshAuthorizationState()
        if options.refreshAdventure {
            AdventureCoordinator.shared.refreshQuestIdentity()
        }
        if options.scheduleBackgroundRefresh {
            CultivationBackgroundRefresh.schedule()
        }

        var notified = false
        if options.requestNotifications {
            notified = await AdventureNotificationScheduler.requestAuthorization()
            if notified {
                await AdventureNotificationScheduler.scheduleWeeklyInvite()
            }
        }

        if sync.healthAuthorized {
            await sync.syncTodayFromHealthKit()
        }
        await weather.refresh()
        return notified
    }

    public static func runBecomeActive(
        store: CultivationLocalStore,
        sync: CultivationSyncCoordinator,
        weather: WeatherBackdropController,
        options: Options
    ) async {
        store.reloadFromDisk()
        if options.refreshAdventure {
            AdventureCoordinator.shared.refreshQuestIdentity()
        }
        if options.scheduleBackgroundRefresh {
            CultivationBackgroundRefresh.schedule()
        }
        sync.refreshAuthorizationState()
        if sync.healthAuthorized {
            await sync.syncTodayFromHealthKit()
        }
        await weather.refresh()
    }
}
