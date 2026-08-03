import Foundation

/// App 启动时安装跨模块默认接线（Composition 唯一入口）。
@MainActor
public enum CultivationAppWiring {
    private static var didInstall = false

    public static func installDefaultFeatureBridges() {
        guard !didInstall else { return }
        didInstall = true
        CultivationSyncCoordinator.shared.onMetricsApplied = { metrics in
            AdventureCoordinator.shared.updateProgress(with: metrics)
        }
        CultivationCompanionSync.shared.activate()
        CultivationLocalStore.shared.onDidSave = {
            CultivationCompanionSync.shared.pushLocalStateIfNeeded()
        }
    }
}
