import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @EnvironmentObject private var sync: CultivationSyncCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tribulationVisible = false
    @State private var tribulationKind: TribulationOutcome = .success
    @State private var showRetreat = false
    @State private var confirmReset = false
    @State private var sideHallExpanded = false
    @State private var userCollapsedSideHallThisSession = false
    @State private var showAbout = false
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
                        showMist: !isXcodePreview,
                        omenTitle: weather.omenCaption ?? weather.kind.omenTitle,
                        statusTags: sync.activeStatusTags,
                        showDebuffReasons: true,
                        entrance: entrance,
                        reduceMotion: reduceMotion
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

                    if sync.healthAuthorized { retreatButton }

                    DailySealPanel()
                        .cultivationEntranceContent(entrance)

                    CultivationQiPulseCard(
                        store: store,
                        sync: sync,
                        accent: accent,
                        showDebugTools: {
                            #if DEBUG
                            true
                            #else
                            false
                            #endif
                        }(),
                        locationOmen: nil
                    )
                    .cultivationEntranceContent(entrance)

                    if !sync.healthAuthorized { retreatButton }

                    sideHallSection
                        .opacity(entrance.contentReady ? 1 : 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .refreshable {
                guard sync.healthAuthorized else { return }
                await sync.syncTodayFromHealthKit()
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
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("步履飞升")
                        .cultivationDisplayFont(.headline, weight: .semibold)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .navigationDestination(isPresented: $showRetreat) {
                RetreatSessionView()
            }
            .navigationDestination(isPresented: $showAbout) {
                CultivationAboutView()
            }
            .confirmationDialog(
                "确认重开仙途？",
                isPresented: $confirmReset,
                titleVisibility: .visible
            ) {
                Button("清空存档并重来", role: .destructive) {
                    store.resetProgress()
                    sync.clearLastSyncMessage()
                    hasCompletedOnboarding = false
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将清除当前境界与灵力进度，此操作无法撤销。")
            }
        }
        .environment(\.colorScheme, .dark)
        .task { await onAppearBootstrap() }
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
        .onChange(of: store.awaitingTribulation) { _, _ in applySideHallPolicy() }
        .onChange(of: adventure.inviteVisible) { _, _ in applySideHallPolicy() }
        .cultivationTribulationOverlay(
            sync: sync,
            store: store,
            isPresented: $tribulationVisible,
            outcome: $tribulationKind
        )
    }

    private var retreatButton: some View {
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
        .buttonStyle(CultivationPrimaryButtonStyle(accent: accent))
        .accessibilityHint("进入闭关修炼")
        .opacity(entrance.contentReady ? 1 : 0)
    }

    private var sideHallSection: some View {
        VStack(spacing: 12) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                    sideHallExpanded.toggle()
                    userCollapsedSideHallThisSession = !sideHallExpanded
                }
            } label: {
                HStack {
                    Text(adventure.inviteVisible ? "侧殿 · 有新奇遇" : "侧殿 · 奇遇与设置")
                        .cultivationDisplayFont(.subheadline, weight: .medium)
                        .foregroundStyle(CultivationChrome.solidLabel.opacity(0.9))
                    Spacer()
                    Image(systemName: sideHallExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CultivationChrome.gold)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .background {
                    RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                        .fill(CultivationChrome.insetFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                                .strokeBorder(CultivationChrome.gold.opacity(0.28), lineWidth: 1)
                        }
                }
            }
            .buttonStyle(.plain)

            if sideHallExpanded {
                VStack(spacing: 12) {
                    AdventureInvitePanel(adventure: adventure, tint: accent)
                    if !notificationAuthorized {
                        Text(CultivationUserFacingMessage.notificationSoftHint)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    CultivationSyncStatusBanner()
                    Button("关于步履飞升") { showAbout = true }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    Divider().opacity(0.35)
                    Button("重开仙途", role: .destructive) { confirmReset = true }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    Text("修为保存在本机，可与配对手表同步")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
                .cultivationContentShell(mist: accent, major: store.majorRealm)
            }
        }
    }

    private func applySideHallPolicy() {
        guard !userCollapsedSideHallThisSession else { return }
        let shouldExpand = store.awaitingTribulation || adventure.inviteVisible
        if sideHallExpanded != shouldExpand {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                sideHallExpanded = shouldExpand
            }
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
        applySideHallPolicy()
        entrance.playIfNeeded(reduceMotion: reduceMotion)
        notificationAuthorized = await CultivationHomeBootstrap.runActive(
            sync: sync,
            weather: weather,
            options: .iPhone
        )
        didInitialBootstrap = true
        // 通知授权已延后申请，稍后再读一次状态
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            notificationAuthorized = await AdventureNotificationScheduler.isAuthorized()
        }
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
        entrance.playIfNeeded(reduceMotion: reduceMotion)
        await CultivationHomeBootstrap.runBecomeActive(
            store: store,
            sync: sync,
            weather: weather,
            options: .iPhone
        )
        applySideHallPolicy()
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
