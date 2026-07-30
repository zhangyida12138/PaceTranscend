import SwiftUI

@main
struct PaceTranscendApp: App {
    // 单例勿用 @StateObject（会错误接管生命周期，模拟器上易启动失败）
    @ObservedObject private var store = CultivationLocalStore.shared
    @ObservedObject private var sync = CultivationSyncCoordinator.shared

    init() {
        CultivationAppWiring.installDefaultFeatureBridges()
        CultivationBackgroundRefresh.registerIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(sync)
        }
    }
}
