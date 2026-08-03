import SwiftUI
#if os(iOS)
import UIKit
#endif

/// 洞府首页：英雄法相区（大境界换立绘；小境界只改印玺角标）。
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

    private var fashiHeight: CGFloat {
        #if os(watchOS)
        // 表上裁上半身（顶对齐），高度略增以容纳头肩
        124
        #else
        sealSize * 2.55
        #endif
    }

    private var badgeSealSize: CGFloat {
        #if os(watchOS)
        36
        #else
        max(40, sealSize * 0.36)
        #endif
    }

    public var body: some View {
        VStack(spacing: sealSize > 80 ? 12 : 6) {
            ZStack(alignment: .bottomTrailing) {
                #if os(watchOS)
                // 竖图：顶对齐裁切，优先保住头脸（居中会切掉头只剩胸口）
                GeometryReader { geo in
                    Image(major.fashiImageName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                        .clipped()
                }
                .frame(height: fashiHeight)
                .frame(maxWidth: .infinity)
                .background(CultivationChrome.ink)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            CultivationChrome.gold.opacity(0.28 + 0.35 * minor.auraStrength),
                            lineWidth: 1
                        )
                }
                #else
                CultivationFashiHeroImage(
                    name: major.fashiImageName,
                    height: fashiHeight,
                    aura: minor.auraStrength,
                    major: major,
                    reduceMotion: reduceMotion
                )
                #endif

                RealmSealIconView(
                    major: major,
                    minor: minor,
                    size: badgeSealSize,
                    showMistParticles: showMist && !reduceMotion
                )
                .padding(6)
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("\(major.title)，\(minor.title)，法相")
            .modifier(OptionalEntranceSeal(entrance: entrance, reduceMotion: reduceMotion))

            VStack(spacing: 2) {
                Text(major.title)
                    .cultivationDisplayFont(sealSize > 80 ? .title2 : .headline, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Text(minor.title)
                    .font(sealSize > 80 ? .subheadline : .caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                if let omenTitle {
                    Text(omenTitle)
                        .font(.caption2)
                        .foregroundStyle(CultivationChrome.gold.opacity(0.85))
                        .lineLimit(1)
                }
            }
            #if os(watchOS)
            .padding(.horizontal, 4)
            #else
            .cultivationHeroCaptionChrome()
            #endif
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
                    .cultivationDisplayFont(.subheadline, weight: .medium)
                Spacer()
                Text("\(Int(store.experience)) / \(Int(need))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            DualToneProgressView(
                progress: store.progressUnit,
                activeFraction: store.todayActiveSpiritFraction,
                activeTint: accent,
                sleepTint: CultivationChrome.qiSleep
            )
            HStack(spacing: 12) {
                legendDot(color: accent, title: "摄气")
                legendDot(color: CultivationChrome.qiSleep, title: "心境")
                Spacer(minLength: 0)
            }
            HStack {
                Label("摄气", systemImage: "wind")
                    .font(.caption2)
                    .foregroundStyle(accent)
                Spacer()
                Label("心境 ×\(String(format: "%.1f", store.mentalMultiplier))", systemImage: "moon.stars")
                    .font(.caption2)
                    .foregroundStyle(CultivationChrome.mentalBoost)
            }
            HStack {
                Label("日修 \(Int(CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: store.major, minorLevel: store.minor)))", systemImage: "leaf")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Label("体质 ×\(String(format: "%.2f", store.constitutionMultiplier))", systemImage: "drop.fill")
                    .font(.caption2)
                    .foregroundStyle(CultivationChrome.constitution)
            }
            if store.awaitingTribulation {
                Text("圆满待劫：需渡雷劫方可突破。")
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
                    .foregroundStyle(CultivationChrome.mentalBoost)
            }
            if let msg = store.lastRetentionMessage {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .cultivationInsetCard()
    }

    private func legendDot(color: Color, title: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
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
                .cultivationDisplayFont(.subheadline, weight: .medium)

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
                if let vo2 = m.vo2Max {
                    Text(String(format: "元神吐纳 VO₂ Max %.1f", vo2))
                        .font(.caption2)
                        .foregroundStyle(CultivationChrome.gold.opacity(0.9))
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
                    // 终境是证道成仙(12)，不是大乘飞升(9)
                    if store.major < CultivationCurve.maxMajor {
                        sync.pendingTribulationOutcome = .success
                    }
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
            }
            .font(.caption)
            Button("直达证道") {
                store.debugJumpToMaxRealm()
            }
            .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))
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

#if os(iOS)
/// iPhone 法相：后台降采样解码，避免首帧主线程解大 PNG。
struct CultivationFashiHeroImage: View {
    let name: String
    let height: CGFloat
    let aura: Double
    let major: MajorRealm
    let reduceMotion: Bool

    @State private var image: UIImage?
    @State private var appeared = false

    var body: some View {
        ZStack {
            CultivationChrome.ink
                .opacity(image == nil ? 1 : 0)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .opacity(appeared ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    CultivationChrome.gold.opacity(0.22 + 0.38 * aura),
                    lineWidth: 1
                )
        }
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [.clear, CultivationChrome.ink.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height * 0.28)
            .allowsHitTesting(false)
        }
        .shadow(
            color: major.primary.opacity(0.18 + 0.22 * aura),
            radius: reduceMotion ? 0 : 10
        )
        .task(id: name) {
            appeared = false
            let targetHeight = height * UIScreen.main.scale
            let assetName = name
            let loaded = await Task.detached(priority: .userInitiated) {
                CultivationFashiDecoder.downsample(named: assetName, maxPixelHeight: targetHeight)
            }.value
            image = loaded
            withAnimation(.easeOut(duration: 0.22)) {
                appeared = true
            }
        }
    }
}

private enum CultivationFashiDecoder {
    static func downsample(named name: String, maxPixelHeight: CGFloat) -> UIImage? {
        guard let raw = UIImage(named: name) else { return nil }
        return resize(raw, maxPixelHeight: maxPixelHeight)
    }

    static func resize(_ image: UIImage, maxPixelHeight: CGFloat) -> UIImage {
        let pixelH = image.size.height * image.scale
        guard pixelH > maxPixelHeight, maxPixelHeight > 0 else { return image }
        let scale = maxPixelHeight / pixelH
        let newSize = CGSize(width: image.size.width * image.scale * scale, height: maxPixelHeight)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
#endif
