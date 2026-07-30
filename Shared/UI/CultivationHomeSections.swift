import SwiftUI
#if os(iOS)
import UIKit
#endif

/// 洞府首页：英雄印玺区（与 ContentView / Watch 共用叙事）。
public struct CultivationHomeHeroView: View {
    let major: MajorRealm
    let minor: MinorRealmStage
    let sealSize: CGFloat
    let showMist: Bool
    var omenTitle: String? = nil
    var statusTags: [CultivationStatusTag] = []
    var showDebuffReasons: Bool = false
    var entrance: CultivationEntranceController? = nil
    var reduceMotion: Bool = false

    public init(
        major: MajorRealm,
        minor: MinorRealmStage,
        sealSize: CGFloat,
        showMist: Bool,
        omenTitle: String? = nil,
        statusTags: [CultivationStatusTag] = [],
        showDebuffReasons: Bool = false,
        entrance: CultivationEntranceController? = nil,
        reduceMotion: Bool = false
    ) {
        self.major = major
        self.minor = minor
        self.sealSize = sealSize
        self.showMist = showMist
        self.omenTitle = omenTitle
        self.statusTags = statusTags
        self.showDebuffReasons = showDebuffReasons
        self.entrance = entrance
        self.reduceMotion = reduceMotion
    }

    public var body: some View {
        VStack(spacing: sealSize > 80 ? 14 : 8) {
            RealmSealIconView(major: major, minor: minor, size: sealSize, showMistParticles: showMist)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("\(major.title)，\(minor.title)")
                .modifier(OptionalEntranceSeal(entrance: entrance, reduceMotion: reduceMotion))

            VStack(spacing: 4) {
                Text(major.title)
                    .cultivationDisplayFont(sealSize > 80 ? .title2 : .headline, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Text(minor.title)
                    .font(sealSize > 80 ? .subheadline : .caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                if let omenTitle {
                    Text(omenTitle)
                        .font(.caption2)
                        .foregroundStyle(CultivationChrome.gold.opacity(0.85))
                }
            }
            .cultivationHeroCaptionChrome()
            .accessibilityElement(children: .combine)
            .modifier(OptionalEntranceTitle(entrance: entrance, reduceMotion: reduceMotion))

            if !statusTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(statusTags, id: \.rawValue) { tag in
                            statusChip(tag)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func statusChip(_ tag: CultivationStatusTag) -> some View {
        let chip = Label(tag.rawValue, systemImage: tag.systemImage)
            .font(.caption.weight(.medium))
            .foregroundStyle(CultivationChrome.solidLabel.opacity(0.9))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(CultivationChrome.jadeBottom.opacity(0.85), in: Capsule())
            .overlay(Capsule().strokeBorder(CultivationChrome.gold.opacity(0.4), lineWidth: 1))

        if showDebuffReasons, let reason = CultivationUserFacingMessage.debuffReason(for: tag) {
            chip.accessibilityHint(reason)
                .help(reason)
        } else {
            chip
        }
    }
}

private struct OptionalEntranceSeal: ViewModifier {
    var entrance: CultivationEntranceController?
    var reduceMotion: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let entrance {
            content.cultivationEntranceSeal(entrance, reduceMotion: reduceMotion)
        } else {
            content
        }
    }
}

private struct OptionalEntranceTitle: ViewModifier {
    var entrance: CultivationEntranceController?
    var reduceMotion: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let entrance {
            content.cultivationEntranceTitle(entrance, reduceMotion: reduceMotion)
        } else {
            content
        }
    }
}

/// 玉简：灵力修为进度。
public struct CultivationSpiritProgressCard: View {
    @ObservedObject var store: CultivationLocalStore
    var accent: Color

    public init(store: CultivationLocalStore, accent: Color) {
        self.store = store
        self.accent = accent
    }

    public var body: some View {
        let need = store.expRequiredNow()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("灵力修为")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int(store.experience)) / \(Int(need))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            DualToneProgressView(
                progress: store.progressUnit,
                activeFraction: store.todayActiveSpiritFraction,
                activeTint: accent
            )
            HStack {
                Label("摄气", systemImage: "wind")
                    .font(.caption2)
                    .foregroundStyle(accent)
                Spacer()
                Label("心境 ×\(String(format: "%.1f", store.mentalMultiplier))", systemImage: "moon.stars")
                    .font(.caption2)
                    .foregroundStyle(Color(red: 0.55, green: 0.90, blue: 0.72))
            }
            HStack {
                Label("日修 \(Int(CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: store.major, minorLevel: store.minor)))", systemImage: "leaf")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Label("体质 ×\(String(format: "%.2f", store.constitutionMultiplier))", systemImage: "drop.fill")
                    .font(.caption2)
                    .foregroundStyle(Color(red: 0.92, green: 0.55, blue: 0.55))
            }
            if store.awaitingTribulation {
                Text("圆满待劫：需渡雷劫方可突破。日修半额入积蓄，破境后可带入。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if store.tribulationCarrySpirit > 0 {
                    Text("待劫积蓄 \(Int(store.tribulationCarrySpirit))")
                        .font(.caption2)
                        .foregroundStyle(accent)
                }
            }
            if store.consecutiveRingDays >= 3 {
                Text("连修 \(store.consecutiveRingDays) 日")
                    .font(.caption2)
                    .foregroundStyle(Color(red: 0.55, green: 0.90, blue: 0.72))
            }
            if let msg = store.lastRetentionMessage {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .cultivationInsetCard()
    }
}

/// 今日气机：HealthKit 授权与摘要（「沟通灵脉」= 授权读取健康数据以转化修为）。
public struct CultivationQiPulseCard: View {
    @ObservedObject var store: CultivationLocalStore
    @ObservedObject var sync: CultivationSyncCoordinator
    var accent: Color
    var showDebugTools: Bool = false
    var locationOmen: String? = nil

    public init(
        store: CultivationLocalStore,
        sync: CultivationSyncCoordinator,
        accent: Color,
        showDebugTools: Bool = false,
        locationOmen: String? = nil
    ) {
        self.store = store
        self.sync = sync
        self.accent = accent
        self.showDebugTools = showDebugTools
        self.locationOmen = locationOmen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日气机")
                .font(.subheadline.weight(.medium))

            if let msg = sync.lastSyncMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if sync.isSyncing {
                ProgressView("感应天地灵气…")
            } else if !sync.healthAuthorized {
                healthDeniedBlock
            } else if let m = sync.todayMetrics {
                Text(String(format: "摄气 %.0f · 步履 %.0f · 运功 %.0f 息", m.activeKcal, m.steps, m.exerciseMinutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let sleep = m.lastNightSleepHours {
                    Text(String(format: "昨夜入定 %.1f 时辰", sleep))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            if let locationOmen {
                Text(locationOmen)
                    .font(.caption2)
                    .foregroundStyle(CultivationChrome.gold.opacity(0.85))
            }

            if showDebugTools {
                debugTools
            }
        }
        .cultivationInsetCard()
    }

    private var healthDeniedBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if sync.didPromptHealthAuth {
                Text(CultivationUserFacingMessage.healthDeniedGuidance)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #if os(iOS)
                Button {
                    openHealthSettings()
                } label: {
                    Label("前往健康设置", systemImage: "heart.text.square")
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
                #endif
                Button {
                    Task { await sync.requestHealthAccess() }
                } label: {
                    Label {
                        Text("沟通灵脉")
                    } icon: {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(CultivationChrome.gold)
                    }
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
            } else {
                Button {
                    Task { await sync.requestHealthAccess() }
                } label: {
                    Label {
                        Text("沟通灵脉")
                    } icon: {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(CultivationChrome.gold)
                    }
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))

                Text("读取步数、活动与睡眠，转化为灵力与体质倍率。数据仅存本机。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    #if os(iOS)
    private func openHealthSettings() {
        if let healthURL = URL(string: "x-apple-health://") {
            UIApplication.shared.open(healthURL) { opened in
                if !opened, let settings = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settings)
                }
            }
        }
    }
    #endif

    private var debugTools: some View {
        VStack(spacing: 8) {
            Text("测试阵法")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button("加经验 +300") { store.debugAddExperience(300) }
                    .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
                Button("跳过渡劫") {
                    store.debugPrepareSkipTribulation()
                    if store.majorRealm != .ascension {
                        sync.pendingTribulationOutcome = .success
                    }
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
            }
            .font(.caption)
            Button("重置入门引导") {
                CultivationOnboardingFlags.resetForDebug()
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .padding(.top, 4)
    }
}
