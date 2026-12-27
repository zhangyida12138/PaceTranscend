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
                VStack(spacing: 5) {
                    Text("\(store.majorRealm.title) · \(store.minorStage.title)")
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    VStack(spacing: 6) {
                        ProgressView(value: store.progressUnit)
                            .progressViewStyle(.linear)
                            .tint(accent)
                            .accessibilityLabel("当前境界进度")
                        if let warning = store.persistenceWarning { Text(warning).font(.caption).foregroundStyle(.orange) }
                        Text(store.spiritScore)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(accent)
                        // 未授权：主 CTA = 沟通灵脉
                        if !sync.healthAuthorized {
                            if sync.isRequestingHealthAccess {
                                ProgressView("沟通灵脉…")
                                    .font(.caption2)
                            } else {
                                Button {
                                    Task { await sync.requestHealthAccess() }
                                } label: {
                                    Text("连接健康数据")
                                }
                                .buttonStyle(CultivationPrimaryButtonStyle(accent: accent, compact: true))
                            }
                            if let msg = sync.lastSyncMessage {
                                Text(msg)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            } else {
                                Text("连接后，活动可转为灵力")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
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

                        Text(store.nextRealmHint)
                            .font(.caption)
                            .multilineTextAlignment(.center)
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

                        if sync.healthAuthorized {
                            if let metrics = sync.todayMetrics, metrics.steps > 0 {
                                let steps = Int(metrics.steps)
                                let remaining = ActivitySpiritBreakdown.stepsRemaining(steps)
                                VStack(spacing: 4) {
                                    Label("今日 \(steps) 步", systemImage: "figure.walk")
                                        .font(.caption.monospacedDigit())
                                    ProgressView(value: 1 - Double(remaining) / Double(ActivitySpiritBreakdown.stepInterval))
                                        .tint(CultivationChrome.gold)
                                        .accessibilityLabel("下一千步进度")
                                    Text("再走 \(remaining) 步 · 基础灵力 +\(ActivitySpiritBreakdown.stepReward)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                            }
                            NavigationLink {
                                MountainJourneyView()
                            } label: {
                                Label("山海行纪", systemImage: "mountain.2.fill")
                            }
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
                                if let metrics = sync.todayMetrics, metrics.hasDisplayReadings {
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
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .cultivationEntranceContent(entrance)
                    DailySealPanel()
                        .cultivationEntranceContent(entrance)
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 64,
                        showMist: false,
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

                    CultivationSyncStatusBanner(compact: true)
                    Button("关于与隐私") { showAbout = true }.font(.caption)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherCrossfadeBackdrop(
                    kind: weather.kind,
                    accent: accent,
                    animate: false
                )
            }
            .allowsHitTesting(entrance.allowsInteraction)
            .navigationDestination(isPresented: $showRetreat) {
                RetreatSessionView()
            }
            .navigationDestination(isPresented: $showAbout) {
                CultivationAboutCompactView()
            }
        }
        .task { await bootstrap() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            guard scenePhase == .active, hasCompletedOnboarding, didInitialBootstrap else { return }
            Task {
                await CultivationHomeBootstrap.refreshNewDay(
                    store: store, sync: sync, weather: weather, options: .watch
                )
            }
        }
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
