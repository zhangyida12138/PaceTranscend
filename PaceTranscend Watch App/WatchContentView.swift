import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @EnvironmentObject private var sync: CultivationSyncCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tribulationVisible = false
    @State private var tribulationKind: TribulationOutcome = .success
    @State private var showRetreat = false
    @State private var showAbout = false
    @State private var hasCompletedOnboarding = CultivationOnboardingFlags.hasCompletedOnboarding
    @State private var metricsExpanded = false
    @State private var didInitialBootstrap = false
    #if DEBUG
    @State private var debugExpanded = false
    #endif
    @StateObject private var entrance = CultivationEntranceController()
    @ObservedObject private var weather = WeatherBackdropController.shared

    private var accent: Color { store.majorRealm.primary }

    var body: some View {
        Group {
            if !hasCompletedOnboarding {
                CultivationOnboardingView(
                    onConnectVein: {
                        await sync.requestHealthAccess()
                        hasCompletedOnboarding = true
                    },
                    onSkip: {
                        hasCompletedOnboarding = true
                    }
                )
            } else {
                inkHome
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: CultivationOnboardingFlags.didResetNotification)) { _ in
            hasCompletedOnboarding = false
            didInitialBootstrap = false
        }
    }

    private var inkHome: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    // 印玺 + 境界名
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 76,
                        showMist: true,
                        omenTitle: weather.omenCaption ?? weather.kind.omenTitle,
                        statusTags: Array(sync.activeStatusTags.prefix(2)),
                        entrance: entrance,
                        reduceMotion: reduceMotion
                    )
                    #if DEBUG
                    .onLongPressGesture {
                        debugExpanded.toggle()
                    }
                    #endif

                    VStack(spacing: 8) {
                        ProgressView(value: store.progressUnit)
                            .progressViewStyle(.linear)
                            .tint(accent)
                            .accessibilityLabel("当前境界进度")
                        Text(store.nextRealmHint)
                            .font(.caption.weight(.medium))
                            .multilineTextAlignment(.center)
                        Text(store.spiritScore)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)

                        // 条件块：待劫（高于闭关）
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

                        // 未授权：主 CTA = 沟通灵脉
                        if !sync.healthAuthorized {
                            if sync.isRequestingHealthAccess {
                                ProgressView("沟通灵脉…")
                                    .font(.caption2)
                            } else {
                                Button {
                                    Task { await sync.requestHealthAccess() }
                                } label: {
                                    Text("沟通灵脉")
                                }
                                .buttonStyle(CultivationPrimaryButtonStyle(accent: accent, compact: true))
                            }
                            if let msg = sync.lastSyncMessage {
                                Text(msg)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            } else {
                                Text("建议在 iPhone 洞府点「沟通灵脉」；成功后健康 App 才会出现本应用")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .multilineTextAlignment(.center)
                            }
                        } else {
                            // 已授权：主 CTA = 闭关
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
                            if let msg = sync.lastSyncMessage {
                                Text(msg)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }

                        if sync.healthAuthorized {
                            Button {
                                metricsExpanded.toggle()
                            } label: {
                                HStack {
                                    Text("今日气机")
                                    Spacer()
                                    Image(systemName: metricsExpanded ? "chevron.up" : "chevron.down")
                                }
                                .font(.caption)
                            }
                            .accessibilityValue(metricsExpanded ? "已展开" : "已折叠")
                            if metricsExpanded {
                                if let metrics = sync.todayMetrics {
                                    CultivationDailyReadings(metrics: metrics)
                                }
                                if sync.isSyncing {
                                    ProgressView()
                                } else {
                                    Button("刷新健康数据") {
                                        Task { await sync.syncTodayFromHealthKit() }
                                    }
                                    .font(.caption)
                                }
                            }
                        }

                        #if DEBUG
                        if debugExpanded {
                            if let note = CultivationCompanionSync.shared.lastSyncNote {
                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                    .multilineTextAlignment(.center)
                            }
                            Button("强制同步") {
                                Task {
                                    await CultivationCompanionSync.shared.reconcileWithCompanion()
                                }
                            }
                            .font(.caption2)
                            HStack(spacing: 6) {
                                Button("+经验") { store.debugAddExperience(200) }.font(.caption2)
                                Button("跳劫") {
                                    store.debugPrepareSkipTribulation()
                                    if store.major < CultivationCurve.maxMajor {
                                        sync.pendingTribulationOutcome = .success
                                    }
                                }
                                .font(.caption2)
                                Button("重置引导") {
                                    CultivationOnboardingFlags.resetForDebug()
                                    hasCompletedOnboarding = false
                                }
                                .font(.caption2)
                            }
                        }
                        #endif
                    }
                    .cultivationContentShell(mist: accent, major: store.majorRealm)
                    .cultivationEntranceContent(entrance)
                    DailySealPanel()
                        .cultivationEntranceContent(entrance)
                    CultivationSyncStatusBanner(compact: true)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherCrossfadeBackdrop(
                    kind: weather.kind,
                    accent: accent,
                    animate: entrance.contentReady && !reduceMotion
                )
            }
            .allowsHitTesting(entrance.allowsInteraction)
            .navigationTitle("步履飞升")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关于") { showAbout = true }
                        .font(.caption2)
                }
            }
            .navigationDestination(isPresented: $showRetreat) {
                RetreatSessionView()
            }
            .navigationDestination(isPresented: $showAbout) {
                CultivationAboutCompactView()
            }
        }
        .task { await bootstrap() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                #if DEBUG
                if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
                #endif
                guard hasCompletedOnboarding, didInitialBootstrap else { return }
                entrance.playIfNeeded(reduceMotion: reduceMotion)
                Task {
                    await CultivationHomeBootstrap.runBecomeActive(
                        store: store,
                        sync: sync,
                        weather: weather,
                        options: .watch
                    )
                }
            case .background, .inactive:
                entrance.noteBackground()
                CultivationHomeBootstrap.runResignActive()
            @unknown default:
                break
            }
        }
        .cultivationTribulationOverlay(
            sync: sync,
            store: store,
            isPresented: $tribulationVisible,
            outcome: $tribulationKind
        )
    }

    @MainActor
    private func bootstrap() async {
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            entrance.playIfNeeded(reduceMotion: true)
            return
        }
        #endif
        guard hasCompletedOnboarding else { return }
        entrance.playIfNeeded(reduceMotion: reduceMotion)
        _ = await CultivationHomeBootstrap.runActive(
            sync: sync,
            weather: weather,
            options: .watch
        )
        didInitialBootstrap = true
    }
}

#if DEBUG
#Preview {
    WatchContentView()
        .environmentObject(CultivationLocalStore.shared)
        .environmentObject(CultivationSyncCoordinator.shared)
}
#endif
