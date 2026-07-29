import SwiftUI

@main
struct PaceTranscendWatchApp: App {
    @ObservedObject private var store = CultivationLocalStore.shared
    @ObservedObject private var sync = CultivationSyncCoordinator.shared

    var body: some Scene {
        WindowGroup {
            WatchContentView()
                .environmentObject(store)
                .environmentObject(sync)
        }
    }
}
