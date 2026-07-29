import Foundation

#if os(iOS)
import BackgroundTasks
#endif

/// App 级后台刷新：拉取 HealthKit 并写入修为（表盘 Timeline 之外）。
public enum CultivationBackgroundRefresh {
    public static let taskIdentifier = "com.pacetranscend.PaceTranscend.refresh"

    public static func registerIfNeeded() {
        #if os(iOS)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refresh)
        }
        #endif
    }

    public static func schedule() {
        #if os(iOS)
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
        #endif
    }

    #if os(iOS)
    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let work = Task { @MainActor in
            await CultivationSyncCoordinator.shared.syncTodayFromHealthKit()
            AdventureCoordinator.shared.updateProgress(
                with: CultivationSyncCoordinator.shared.todayMetrics ?? CultivationDayMetrics()
            )
        }
        task.expirationHandler = { work.cancel() }
        Task {
            _ = await work.result
            task.setTaskCompleted(success: true)
        }
    }
    #endif
}
