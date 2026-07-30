import SwiftUI
import UserNotifications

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
        .onChange(of: hasCompletedOnboarding) { _, done in
            if done {
                Task { await onAppearBootstrap() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: CultivationOnboardingFlags.didResetNotification)) { _ in
            hasCompletedOnboarding = false
        }
    }

    private var homeStack: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 112,
                        showMist: !isXcodePreview,
                        statusTags: sync.activeStatusTags,
                        showDebuffReasons: true,
                        entrance: entrance,
                        reduceMotion: reduceMotion
                    )

                    VStack(spacing: 14) {
                        CultivationSpiritProgressCard(store: store, accent: accent)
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
                            locationOmen: weather.omenCaption
                        )
                    }
                    .cultivationContentShell(mist: accent, major: store.majorRealm)
                    .cultivationEntranceContent(entrance)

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

                    sideHallSection
                        .opacity(entrance.contentReady ? 1 : 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherCrossfadeBackdrop(kind: weather.kind, accent: accent)
            }
            .allowsHitTesting(entrance.allowsInteraction)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text("步履飞升")
                            .cultivationDisplayFont(.headline, weight: .semibold)
                        Text(weather.omenCaption ?? weather.kind.omenTitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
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
        .task { await onAppearBootstrap() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await onBecomeActive() }
            case .background, .inactive:
                entrance.noteBackground()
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

    private var sideHallSection: some View {
        VStack(spacing: 12) {
            Button {
                withAnimation(.easeOut(duration: 0.22)) {
                    sideHallExpanded.toggle()
                    userCollapsedSideHallThisSession = !sideHallExpanded
                }
            } label: {
                HStack {
                    Text("侧殿")
                        .cultivationDisplayFont(.subheadline, weight: .medium)
                        .foregroundStyle(CultivationChrome.solidLabel.opacity(0.9))
                    Spacer()
                    Image(systemName: sideHallExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CultivationChrome.gold)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background {
                    RoundedRectangle(cornerRadius: CultivationChrome.contentCorner, style: .continuous)
                        .fill(CultivationChrome.jadeFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: CultivationChrome.contentCorner, style: .continuous)
                                .strokeBorder(CultivationChrome.gold.opacity(0.35), lineWidth: 1)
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
                    Button("关于步履飞升") { showAbout = true }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    Divider().opacity(0.35)
                    Button("重开仙途", role: .destructive) { confirmReset = true }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    Text("修为仅存于本机")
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
            withAnimation(.easeOut(duration: 0.22)) {
                sideHallExpanded = shouldExpand
            }
        }
    }

    @MainActor
    private func onAppearBootstrap() async {
        #if DEBUG
        if isXcodePreview { return }
        #endif
        guard hasCompletedOnboarding else { return }
        applySideHallPolicy()
        entrance.playIfNeeded(reduceMotion: reduceMotion)
        try? await Task.sleep(nanoseconds: 300_000_000)
        let notified = await CultivationHomeBootstrap.runActive(
            sync: sync,
            weather: weather,
            options: .iPhone
        )
        notificationAuthorized = notified
        await refreshNotificationFlag()
    }

    @MainActor
    private func onBecomeActive() async {
        #if DEBUG
        if isXcodePreview { return }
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
        await refreshNotificationFlag()
    }

    private func refreshNotificationFlag() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationAuthorized = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
            || settings.authorizationStatus == .ephemeral
    }
}

#if DEBUG
#Preview {
    ContentView()
        .environmentObject(CultivationLocalStore.shared)
        .environmentObject(CultivationSyncCoordinator.shared)
}
#endif
