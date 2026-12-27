import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @EnvironmentObject private var sync: CultivationSyncCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tribulationVisible = false
    @State private var tribulationKind: TribulationOutcome = .success
    @AppStorage("weather.live") private var liveWeather = false
    @AppStorage("adventure.reminders") private var reminders = false
    @State private var requestingReminder = false
    @State private var reminderFailed = false
    @State private var confirmReset = false
    @AppStorage("home.static") private var staticHome = false
    @State private var showSettings = false
    private var still: Bool { staticHome || reduceMotion }
    @State private var hasCompletedOnboarding = CultivationOnboardingFlags.hasCompletedOnboarding
    @State private var notificationAuthorized = true
    @State private var didInitialBootstrap = false
    @StateObject private var entrance = CultivationEntranceController()
    @ObservedObject private var adventure = AdventureCoordinator.shared
    @ObservedObject private var weather = WeatherBackdropController.shared

    private var isXcodePreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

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
                homeStack
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: CultivationOnboardingFlags.didResetNotification)) { _ in
            hasCompletedOnboarding = false
            didInitialBootstrap = false
        }
    }

    private var homeStack: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 112,
                        showMist: !isXcodePreview && !still,
                        omenTitle: weather.omenCaption ?? weather.kind.omenTitle,
                        statusTags: sync.activeStatusTags,
                        showDebuffReasons: true,
                        entrance: entrance,
                        reduceMotion: still
                    )

                    CultivationSpiritProgressCard(store: store, accent: accent)
                        .cultivationEntranceContent(entrance)

                    if store.awaitingTribulation, let challenge = store.currentTribulationChallenge {
                        TribulationProgressView(
                            challenge: challenge,
                            evaluation: sync.tribulationEvaluation,
                            isLockedOut: store.isInTribulationLockout,
                            lockoutDaysRemaining: store.tribulationLockoutDaysRemaining,
                            isEvaluating: sync.isEvaluatingTribulation,
                            onEvaluate: { Task { await sync.evaluateTribulationIfNeeded() } }
                        )
                        .cultivationContentShell(mist: accent, major: store.majorRealm)
                    }

                    if sync.healthAuthorized {
                        PracticePanel(metrics: sync.todayMetrics, accent: accent)
                        NavigationLink {
                            MountainJourneyView()
                        } label: {
                            HStack(spacing: 12) {
                                JourneyLandscape(journey: MountainJourney(days: []), showTrail: false)
                                    .frame(width: 76, height: 60)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("山海行纪").font(.headline)
                                    Text("用每月步数收集八枚山河印").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .cultivationInsetCard()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    DailySealPanel()
                        .cultivationEntranceContent(entrance)

                    CultivationQiPulseCard(sync: sync, accent: accent)
                        .cultivationEntranceContent(entrance)

                    if sync.healthAuthorized {
                        AdventureInvitePanel(adventure: adventure, tint: accent)
                    }
                    NavigationLink {
                        RealmAtlas(store: store)
                    } label: {
                        HStack {
                            Label("十二境图鉴", systemImage: "book.closed.fill")
                            Spacer()
                            Text("已解锁 \(store.major) / \(CultivationCurve.maxMajor)").font(.footnote)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .frame(minHeight: 44)
                        .cultivationInsetCard()
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .refreshable {
                guard sync.healthAuthorized else {
                    await sync.requestHealthAccess()
                    return
                }
                await sync.syncTodayFromHealthKit()
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherCrossfadeBackdrop(
                    kind: weather.kind,
                    accent: accent,
                    animate: entrance.contentReady && !still && !showSettings
                )
            }
            .allowsHitTesting(entrance.allowsInteraction)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Label("设置", systemImage: "gearshape") }
                }
                ToolbarItem(placement: .principal) {
                    Text("步履飞升")
                        .cultivationDisplayFont(.headline, weight: .semibold)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .navigationDestination(isPresented: $showSettings) {
                settings
            }
        }
        .environment(\.colorScheme, .dark)
        .task { await onAppearBootstrap() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            guard scenePhase == .active, hasCompletedOnboarding, didInitialBootstrap else { return }
            Task {
                await CultivationHomeBootstrap.refreshNewDay(
                    store: store, sync: sync, weather: weather, options: .iPhone
                )
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // 冷启动由 `.task` 负责；此处仅处理回前台
                guard didInitialBootstrap else { return }
                Task { await onBecomeActive() }
            case .background, .inactive:
                entrance.noteBackground()
                CultivationHomeBootstrap.runResignActive()
            @unknown default:
                break
            }
        }
        .onChange(of: liveWeather) { _, _ in Task { await weather.refresh() } }
        .cultivationTribulationOverlay(
            sync: sync,
            store: store,
            isPresented: $tribulationVisible,
            outcome: $tribulationKind
        )
    }

    private var settings: some View {
        Form {
            Section("洞府外观") {
                Toggle("静态首页", isOn: $staticHome)
                Toggle("按所在地天气显示背景", isOn: $liveWeather)
                Text(liveWeather && weather.locationAccessDenied ? "定位未开启，当前使用随机背景。" : "开启后会向 Open-Meteo 发送约略坐标。关闭时使用每日随机背景。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("奇遇提醒") {
                Toggle("每周六 10 点提醒奇遇", isOn: Binding(
                    get: { reminders && notificationAuthorized },
                    set: { enabled in
                        reminderFailed = false
                        requestingReminder = true
                        Task {
                            if enabled {
                                notificationAuthorized = await AdventureNotificationScheduler.requestAuthorization()
                                if notificationAuthorized {
                                    do {
                                        try await AdventureNotificationScheduler.scheduleWeeklyInvite()
                                        reminders = true
                                    } catch {
                                        reminders = false
                                        reminderFailed = true
                                    }
                                } else {
                                    reminders = false
                                }
                            } else {
                                reminders = false
                                AdventureNotificationScheduler.cancel()
                            }
                            requestingReminder = false
                        }
                    }
                ))
                .disabled(requestingReminder)
                if reminderFailed {
                    Text("未能设置提醒，请稍后重试。").font(.footnote).foregroundStyle(.orange)
                } else if !notificationAuthorized {
                    Text(CultivationUserFacingMessage.notificationSoftHint)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Section("设备与训练") {
                CultivationSyncStatusBanner()
                Label("在 Apple Watch 上打开「闭关修炼」记录训练，完成后回到手机查看修为。", systemImage: "applewatch")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                NavigationLink("关于与隐私") { CultivationAboutView() }
            }
            #if DEBUG
            Section("开发调试") {
                Button("增加 300 灵力") { store.debugAddExperience(300) }
                Button("跳过渡劫") {
                    store.debugPrepareSkipTribulation()
                    if store.major < CultivationCurve.maxMajor { sync.pendingTribulationOutcome = .success }
                }
                Button("直达终境") { store.debugJumpToMaxRealm() }
                Button("重新查看引导") { CultivationOnboardingFlags.resetForDebug() }
            }
            #endif
            Section {
                Button("重开仙途", role: .destructive) { confirmReset = true }
            } footer: {
                Text("修为保存在本机，可与配对手表同步。")
            }
        }
        .navigationTitle("设置")
        .tint(accent)
        .confirmationDialog(
            "确认重开仙途？",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("清空存档并重来", role: .destructive) {
                showSettings = false
                store.resetProgress()
                sync.clearLastSyncMessage()
                hasCompletedOnboarding = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空本机及配对手表的修为进度，保留健康记录与本周领奖记录。此操作无法撤销。")
        }
    }

    @MainActor
    private func onAppearBootstrap() async {
        #if DEBUG
        if isXcodePreview {
            entrance.playIfNeeded(reduceMotion: true)
            return
        }
        #endif
        guard hasCompletedOnboarding else { return }
        entrance.playIfNeeded(reduceMotion: still)
        notificationAuthorized = await CultivationHomeBootstrap.runActive(
            sync: sync,
            weather: weather,
            options: .iPhone
        )
        didInitialBootstrap = true
    }

    @MainActor
    private func onBecomeActive() async {
        #if DEBUG
        if isXcodePreview {
            entrance.playIfNeeded(reduceMotion: true)
            return
        }
        #endif
        guard hasCompletedOnboarding else { return }
        entrance.playIfNeeded(reduceMotion: still)
        await CultivationHomeBootstrap.runBecomeActive(
            store: store,
            sync: sync,
            weather: weather,
            options: .iPhone
        )
        notificationAuthorized = await AdventureNotificationScheduler.isAuthorized()
    }
}

#if DEBUG
#Preview {
    ContentView()
        .environmentObject(CultivationLocalStore.shared)
        .environmentObject(CultivationSyncCoordinator.shared)
}
#endif
