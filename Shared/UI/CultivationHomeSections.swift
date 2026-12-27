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
    @State private var selectedTag: CultivationStatusTag?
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

    @Environment(\.dynamicTypeSize) private var textSize
    private var heroLayout: AnyLayout {
        #if os(iOS)
        if !textSize.isAccessibilitySize { return AnyLayout(HStackLayout(spacing: 16)) }
        #endif
        return AnyLayout(VStackLayout(spacing: 8))
    }

    private var fashiHeight: CGFloat {
        #if os(watchOS)
        // 表上裁上半身（顶对齐），高度略增以容纳头肩
        100
        #else
        sealSize * 1.55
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
            heroLayout {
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
                    #elseif os(iOS)
                    CultivationFashiHeroImage(
                        name: major.fashiImageName,
                        height: fashiHeight,
                        aura: minor.auraStrength,
                        major: major,
                        reduceMotion: reduceMotion
                    )
                    .frame(width: fashiHeight * 2 / 3)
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
                .accessibilityHidden(true)
                .modifier(OptionalEntranceSeal(entrance: entrance, reduceMotion: reduceMotion))

                VStack(spacing: 4) {
                    #if os(iOS)
                    Text(minor.title).font(.subheadline).foregroundStyle(CultivationChrome.gold)
                    Text(major.title)
                        .cultivationDisplayFont(sealSize > 80 ? .title2 : .headline, weight: .semibold)
                        .foregroundStyle(CultivationChrome.solidLabel)
                    #endif
                    if let omenTitle {
                        Text(omenTitle)
                            .font(.caption)
                            .foregroundStyle(CultivationChrome.gold)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .modifier(OptionalEntranceTitle(entrance: entrance, reduceMotion: reduceMotion))
            }

            if !statusTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(statusTags, id: \.rawValue) { tag in
                            statusChip(tag)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                if let selectedTag, statusTags.contains(selectedTag),
                   let reason = CultivationUserFacingMessage.debuffReason(for: selectedTag) {
                    Text(reason)
                        .font(.footnote)
                        .foregroundStyle(CultivationChrome.solidLabel)
                        .multilineTextAlignment(.center)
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
            .background(selectedTag == tag ? major.primary.opacity(0.25) : CultivationChrome.jadeBottom.opacity(0.85), in: Capsule())
            .overlay(Capsule().strokeBorder(selectedTag == tag ? major.primary : CultivationChrome.gold.opacity(0.4), lineWidth: 1))

        if showDebuffReasons, let reason = CultivationUserFacingMessage.debuffReason(for: tag) {
            Button {
                selectedTag = selectedTag == tag ? nil : tag
            } label: {
                chip.frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(reason)
            .accessibilityValue(selectedTag == tag ? "已展开" : "已折叠")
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
#if os(iOS)
public struct CultivationSpiritProgressCard: View {
    @ObservedObject var store: CultivationLocalStore
    var accent: Color

    public init(store: CultivationLocalStore, accent: Color) {
        self.store = store
        self.accent = accent
    }

    @State private var expanded = false

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("灵力修为")
                    .cultivationDisplayFont(.headline, weight: .medium)
                Spacer()
                Text(store.spiritScore)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: store.progressUnit)
                .tint(accent)
                .accessibilityLabel("当前境界进度")
            if let warning = store.persistenceWarning {
                Text(warning).font(.footnote).foregroundStyle(.orange)
            }
            Text(store.nextRealmHint)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(CultivationChrome.mentalBoost)
            if store.isInTribulationLockout, let days = store.tribulationLockoutDaysRemaining {
                Text("渡劫恢复中，约 \(days) 天后可再次挑战。")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            if store.breakCultivationWarning {
                Label("断修预警 · 今日闭合任一圆环可续修", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Divider()
            DisclosureGroup(isExpanded: $expanded) {
                VStack(spacing: 10) {
                    LabeledContent("心境倍率", value: String(format: "×%.2f", store.mentalMultiplier))
                    LabeledContent("体质倍率", value: String(format: "×%.2f", store.constitutionMultiplier))
                    if store.spiritGainPenalty < 1 {
                        LabeledContent("心魔影响", value: String(format: "×%.2f", store.spiritGainPenalty))
                    }
                    if store.hasMeridianBlock {
                        LabeledContent("经脉阻滞 · 活动收益", value: "×0.90")
                    }
                    Text("每 1 千卡活动能量、1 分钟锻炼、累计满 1000 步，分别获得 1、5、20 点基础灵力。")
                        .foregroundStyle(.secondary)
                    if let tier = CultivationRetentionRules.streakMilestones.first(where: { $0.days > store.consecutiveRingDays }) {
                        Text("每日闭合任一圆环，连修 \(tier.days) 日可获当前小境所需灵力的 \(Int(tier.progressFraction * 100))%。")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.footnote)
                .padding(.vertical, 8)
            } label: {
                Text("连修 \(store.consecutiveRingDays) 日 · 收益说明")
                    .font(.subheadline)
                    .frame(minHeight: 44)
            }
            .tint(CultivationChrome.gold)
        }
        .cultivationContentShell(mist: accent, major: store.majorRealm)
    }
}

#endif

extension CultivationLocalStore {
    var spiritScore: String {
        let goal = Int(ceil(expRequiredNow()))
        let remaining = Int(ceil(max(0, expRequiredNow() - experience)))
        return "\(awaitingTribulation ? goal : goal - remaining) / \(goal)"
    }

    var nextRealmHint: String {
        if awaitingTribulation {
            return "待渡劫 · 已积蓄 \(Int(tribulationCarrySpirit)) 灵力"
        }
        let remaining = Int(ceil(max(0, expRequiredNow() - experience)))
        if major == CultivationCurve.maxMajor && minor == CultivationCurve.maxMinor && remaining == 0 {
            return "证道成仙 · 功德圆满"
        }
        let target = MinorRealmStage(rawValue: minor + 1)?.title
            ?? (major == CultivationCurve.maxMajor ? "证道圆满" : "渡劫")
        return "距\(target)还差 \(remaining) 灵力"
    }
}

/// 两端共用读数与计量单位，手表以紧凑列表展示。
struct CultivationDailyReadings: View {
    let metrics: CultivationDayMetrics
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            #if os(iOS)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                metric("步数", "figure.walk", .steps)
                metric("活动", "flame", .energy)
                metric("锻炼", "timer", .exercise)
            }
            Divider()
            #else
            LabeledContent("步数", value: reading(.steps))
            LabeledContent("活动", value: reading(.energy))
            LabeledContent("锻炼", value: reading(.exercise))
            #endif
            if metrics.standHoursToday > 0 {
                LabeledContent("站立", value: "\(Int(metrics.standHoursToday)) 小时")
            }
            if let hours = metrics.lastNightSleepHours {
                LabeledContent("昨夜睡眠", value: String(format: "%.1f 小时", hours))
            }
            if let vo2 = metrics.vo2Max {
                LabeledContent("VO₂ Max", value: String(format: "%.1f", vo2))
            }
        }
        .font(.caption.monospacedDigit())
    }

    private func reading(_ item: PracticeMetric) -> String {
        guard let value = item.reading(metrics) else { return "暂无记录" }
        return "\(value.formatted()) \(item.unit)"
    }

    private func metric(_ title: String, _ icon: String, _ item: PracticeMetric) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon).foregroundStyle(CultivationChrome.gold)
            Text(reading(item)).font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if os(iOS)
/// 今日气机：HealthKit 授权与摘要（「沟通灵脉」= 授权读取健康数据以转化修为）。
struct CultivationQiPulseCard: View {
    @ObservedObject var sync: CultivationSyncCoordinator
    var accent: Color

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("今日气机")
                    .cultivationDisplayFont(.headline, weight: .medium)
                Spacer()
                if sync.isSyncing || sync.isRequestingHealthAccess {
                    ProgressView().accessibilityLabel("正在同步健康数据")
                } else if sync.healthAuthorized {
                    Button {
                        Task { await sync.syncTodayFromHealthKit() }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise").frame(minHeight: 44)
                    }
                    .font(.subheadline)
                    .foregroundStyle(CultivationChrome.gold)
                }
            }
            if sync.healthAuthorized, let metrics = sync.todayMetrics, metrics.hasDisplayReadings {
                CultivationDailyReadings(metrics: metrics)
            } else if sync.healthAuthorized, sync.todayMetrics != nil {
                Button("检查健康数据权限") { openHealthSettings() }
                    .frame(minHeight: 44)
            } else if !sync.healthAuthorized && !sync.isRequestingHealthAccess {
                healthDeniedBlock
            } else if !sync.isSyncing && !sync.isRequestingHealthAccess && sync.lastSyncMessage == nil {
                Text("暂无今日数据，轻点刷新以读取健康记录。").font(.footnote)
            }
            if let msg = sync.lastSyncMessage {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                        Text("连接健康数据")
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
                        Text("连接健康数据")
                    } icon: {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(CultivationChrome.gold)
                    }
                }
                .buttonStyle(CultivationSecondaryButtonStyle(accent: accent))

                Text("读取步数、活动与睡眠，计算每日灵力和心境。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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

}

#endif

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
                LinearGradient(colors: [major.primary.opacity(0.08), major.secondary.opacity(0.22), major.primary.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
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
            guard !Task.isCancelled else { return }
            image = loaded
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                appeared = true
            }
        }
    }
}

private enum CultivationFashiDecoder {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 4 * 1024 * 1024
        return cache
    }()

    static func downsample(named name: String, maxPixelHeight: CGFloat) -> UIImage? {
        let key = "\(name)-\(Int(maxPixelHeight))" as NSString
        if let image = cache.object(forKey: key) { return image }
        guard let raw = UIImage(named: name) else { return nil }
        let image = resize(raw, maxPixelHeight: maxPixelHeight)
        if let cg = image.cgImage { cache.setObject(image, forKey: key, cost: cg.bytesPerRow * cg.height) }
        return image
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
