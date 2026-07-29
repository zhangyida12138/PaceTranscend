import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @EnvironmentObject private var sync: CultivationSyncCoordinator
    @Environment(\.scenePhase) private var scenePhase

    @State private var tribulationVisible = false
    @State private var tribulationKind: TribulationOutcome = .success
    @State private var showRetreat = false
    @State private var confirmReset = false
    @State private var sideHallExpanded = false
    @ObservedObject private var adventure = AdventureCoordinator.shared
    @ObservedObject private var weather = WeatherBackdropController.shared

    private var isXcodePreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private var accent: Color { store.majorRealm.primary }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    CultivationHomeHeroView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        sealSize: 112,
                        showMist: !isXcodePreview,
                        statusTags: sync.activeStatusTags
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
                            }()
                        )
                    }
                    .cultivationContentShell(mist: accent)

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

                    sideHallSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollContentBackground(.hidden)
            .background {
                CultivationWeatherBackdrop(kind: weather.kind, accent: accent)
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text("步履飞升")
                            .cultivationDisplayFont(.headline, weight: .semibold)
                        Text(weather.kind.omenTitle)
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
            .confirmationDialog(
                "确认重开仙途？",
                isPresented: $confirmReset,
                titleVisibility: .visible
            ) {
                Button("清空存档并重来", role: .destructive) {
                    store.resetProgress()
                    sync.clearLastSyncMessage()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将清除当前境界与灵力进度，此操作无法撤销。")
            }
        }
        .task { await onAppearBootstrap() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await onBecomeActive() } }
        }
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
                withAnimation(.easeOut(duration: 0.22)) { sideHallExpanded.toggle() }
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

            if sideHallExpanded || store.awaitingTribulation || adventure.inviteVisible {
                VStack(spacing: 12) {
                    AdventureInvitePanel(adventure: adventure, tint: accent)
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
                    Button("重开仙途", role: .destructive) { confirmReset = true }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    Text("修为仅存于本机")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
                .cultivationContentShell(mist: accent)
            }
        }
    }

    @MainActor
    private func onAppearBootstrap() async {
        #if DEBUG
        if isXcodePreview { return }
        #endif
        try? await Task.sleep(nanoseconds: 300_000_000)
        sync.refreshAuthorizationState()
        adventure.refreshQuestIdentity()
        let notified = await AdventureNotificationScheduler.requestAuthorization()
        if notified { await AdventureNotificationScheduler.scheduleWeeklyInvite() }
        CultivationBackgroundRefresh.schedule()
        await sync.requestHealthAccessOnFirstLaunchIfNeeded()
        await weather.refresh()
    }

    @MainActor
    private func onBecomeActive() async {
        #if DEBUG
        if isXcodePreview { return }
        #endif
        store.reloadFromDisk()
        adventure.refreshQuestIdentity()
        CultivationBackgroundRefresh.schedule()
        sync.refreshAuthorizationState()
        if sync.healthAuthorized { await sync.syncTodayFromHealthKit() }
        await weather.refresh()
    }
}

#if DEBUG
#Preview {
    ContentView()
        .environmentObject(CultivationLocalStore.shared)
        .environmentObject(CultivationSyncCoordinator.shared)
}
#endif
