import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @EnvironmentObject private var sync: CultivationSyncCoordinator
    @Environment(\.scenePhase) private var scenePhase

    @State private var tribulationVisible = false
    @State private var tribulationKind: TribulationOutcome = .success
    @State private var showRetreat = false
    @ObservedObject private var weather = WeatherBackdropController.shared

    private var accent: Color { store.majorRealm.primary }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 56,
                        showMist: true,
                        omenTitle: weather.kind.omenTitle
                    )

                    VStack(spacing: 8) {
                        DualToneProgressView(
                            progress: store.progressUnit,
                            activeFraction: store.todayActiveSpiritFraction,
                            activeTint: accent
                        )
                        Text("\(Int(store.experience))/\(Int(store.expRequiredNow()))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)

                        if sync.isSyncing {
                            ProgressView()
                        } else if !sync.healthAuthorized {
                            Button {
                                Task { await sync.requestHealthAccess() }
                            } label: {
                                Text("沟通灵脉")
                            }
                            .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
                        } else if let m = sync.todayMetrics {
                            Text(String(format: "摄气%.0f·步%.0f", m.activeKcal, m.steps))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Button {
                            showRetreat = true
                        } label: {
                            Label {
                                Text("闭关修炼")
                            } icon: {
                                Image(systemName: "wind")
                                    .foregroundStyle(CultivationChrome.gold)
                            }
                        }
                        .buttonStyle(CultivationPrimaryButtonStyle(accent: accent, compact: true))

                        if store.awaitingTribulation, let challenge = store.currentTribulationChallenge {
                            TribulationProgressView(
                                challenge: challenge,
                                evaluation: sync.tribulationEvaluation,
                                isLockedOut: store.isInTribulationLockout,
                                lockoutDaysRemaining: store.tribulationLockoutDaysRemaining,
                                isEvaluating: sync.isEvaluatingTribulation,
                                onEvaluate: { Task { await sync.evaluateTribulationIfNeeded() } }
                            )
                        }

                        #if DEBUG
                        HStack(spacing: 6) {
                            Button("+经验") { store.debugAddExperience(200) }.font(.caption2)
                            Button("跳劫") {
                                store.debugPrepareSkipTribulation()
                                if store.majorRealm != .ascension {
                                    sync.pendingTribulationOutcome = .success
                                }
                            }
                            .font(.caption2)
                        }
                        #endif
                    }
                    .cultivationContentShell(mist: accent)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherBackdrop(kind: weather.kind, accent: accent)
            }
            .navigationTitle("步履飞升")
            .navigationDestination(isPresented: $showRetreat) {
                RetreatSessionView()
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
            #endif
            sync.refreshAuthorizationState()
            let ok = await AdventureNotificationScheduler.requestAuthorization()
            if ok { await AdventureNotificationScheduler.scheduleWeeklyInvite() }
            await sync.requestHealthAccessOnFirstLaunchIfNeeded()
            await weather.refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                #if DEBUG
                if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
                #endif
                store.reloadFromDisk()
                Task {
                    sync.refreshAuthorizationState()
                    if sync.healthAuthorized { await sync.syncTodayFromHealthKit() }
                    await weather.refresh()
                }
            }
        }
        .cultivationTribulationOverlay(
            sync: sync,
            store: store,
            isPresented: $tribulationVisible,
            outcome: $tribulationKind
        )
    }
}

#if DEBUG
#Preview {
    WatchContentView()
        .environmentObject(CultivationLocalStore.shared)
        .environmentObject(CultivationSyncCoordinator.shared)
}
#endif
