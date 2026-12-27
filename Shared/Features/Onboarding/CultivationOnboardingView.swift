import SwiftUI

/// 首次引导：iPhone 最多三屏；Watch 单页精简。
public struct CultivationOnboardingView: View {
    var onConnectVein: () async -> Void
    var onSkip: () -> Void
    @EnvironmentObject private var sync: CultivationSyncCoordinator

    #if os(watchOS)
    public var body: some View {
        watchSinglePage
    }
    #else
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        ZStack {
            CultivationChrome.ink.ignoresSafeArea()
            TabView(selection: $page) {
                scrollablePage(brandPage).tag(0)
                scrollablePage(mappingPage).tag(1)
                scrollablePage(pledgePage).tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .environment(\.colorScheme, .dark)
        }
        .accessibilityElement(children: .contain)
    }
    #endif

    public init(
        onConnectVein: @escaping () async -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.onConnectVein = onConnectVein
        self.onSkip = onSkip
    }

    #if os(watchOS)
    private var watchSinglePage: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("步履飞升")
                    .cultivationDisplayFont(.headline, weight: .semibold)
                    .foregroundStyle(CultivationChrome.solidLabel)
                Text("连接健康数据，以步履和睡眠修行。跳过也可挑战每日灵阵。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if sync.isRequestingHealthAccess {
                    ProgressView("沟通灵脉…")
                } else {
                    Button {
                        Task {
                            await onConnectVein()
                            CultivationOnboardingFlags.markCompleted()
                        }
                    } label: {
                        Text("沟通灵脉")
                    }
                    .buttonStyle(CultivationPrimaryButtonStyle(accent: MajorRealm.qiIntroduction.primary, compact: true))
                }
                if let msg = sync.lastSyncMessage {
                    Text(msg)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Button("稍后再说") {
                    CultivationOnboardingFlags.markCompleted()
                    onSkip()
                }
                .disabled(sync.isRequestingHealthAccess)
                .font(.caption)
                .foregroundStyle(CultivationChrome.gold)
            }
            .padding(8)
        }
        .environment(\.colorScheme, .dark)
    }
    #else
    private func scrollablePage<Content: View>(_ content: Content) -> some View {
        GeometryReader { geometry in
            ScrollView {
                content.frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var brandPage: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 20)
            ZStack(alignment: .bottomTrailing) {
                Image(MajorRealm.qiIntroduction.fashiImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(CultivationChrome.gold.opacity(0.4), lineWidth: 1)
                    }
                RealmSealIconView(
                    major: .qiIntroduction,
                    minor: .early,
                    size: 44,
                    showMistParticles: false
                )
                .padding(8)
            }
            .padding(.horizontal, 28)

            Text("步履飞升")
                .cultivationDisplayFont(.largeTitle, weight: .semibold)
                .foregroundStyle(CultivationChrome.solidLabel)
                .multilineTextAlignment(.center)
            Text("把自律变成仙力")
                .font(.title3)
                .foregroundStyle(CultivationChrome.gold)
                .multilineTextAlignment(.center)
            Text("每一次步履与入定，都是洞府中积蓄的修为。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            Spacer()
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut) { page = 1 }
            } label: {
                Text("了解修行方式")
            }
            .buttonStyle(CultivationPrimaryButtonStyle(accent: MajorRealm.qiIntroduction.primary))
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
        }
        .padding(.horizontal, 20)
        .accessibilityElement(children: .contain)
    }

    private var mappingPage: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 24)
            Text("功课三途")
                .cultivationDisplayFont(.largeTitle, weight: .semibold)
                .foregroundStyle(CultivationChrome.solidLabel)
                .multilineTextAlignment(.center)
            Text("健康习惯，化为仙途进境")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 16) {
                mappingRow(symbol: "figure.walk", title: "步履摄气", body: "每满 1000 步，获得 20 点基础灵力")
                mappingRow(symbol: "moon.zzz", title: "每日灵阵", body: "四印选三，解阵可获灵力，无需授权")
                mappingRow(symbol: "cloud.bolt", title: "圆满渡劫", body: "完成境界挑战，突破至下一境")
            }
            .padding(.horizontal, 8)

            Spacer()
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut) { page = 2 }
            } label: {
                Text("选择健康数据权限")
            }
            .buttonStyle(CultivationPrimaryButtonStyle(accent: MajorRealm.qiIntroduction.primary))
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
        }
        .padding(.horizontal, 20)
        .accessibilityElement(children: .contain)
    }

    private var pledgePage: some View {
        onboardingPage(
            title: "仅本机计算",
            subtitle: "不上传服务器，无账号追踪",
            detail: "沟通灵脉将读取活动、步数与睡眠，转化为灵力与境界进度。跳过授权也可推演每日灵阵，之后可在洞府连接。",
            primaryTitle: "沟通灵脉",
            primaryAction: {
                Task {
                    await onConnectVein()
                    CultivationOnboardingFlags.markCompleted()
                }
            },
            secondaryTitle: "稍后再说",
            secondaryAction: {
                CultivationOnboardingFlags.markCompleted()
                onSkip()
            }
        )
    }

    private func onboardingPage(
        title: String,
        subtitle: String,
        detail: String,
        primaryTitle: String,
        primaryAction: @escaping () -> Void,
        secondaryTitle: String?,
        secondaryAction: (() -> Void)?
    ) -> some View {
        VStack(spacing: 20) {
            Spacer(minLength: 40)
            Text(title)
                .cultivationDisplayFont(.largeTitle, weight: .semibold)
                .foregroundStyle(CultivationChrome.solidLabel)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(CultivationChrome.gold)
                .multilineTextAlignment(.center)
            Text(detail)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
            Spacer()
            VStack(spacing: 12) {
                Button(action: primaryAction) {
                    Text(primaryTitle)
                }
                .buttonStyle(CultivationPrimaryButtonStyle(accent: MajorRealm.qiIntroduction.primary))
                .disabled(sync.isRequestingHealthAccess)
                if let secondaryTitle, let secondaryAction {
                    Button(secondaryTitle, action: secondaryAction)
                        .disabled(sync.isRequestingHealthAccess)
                        .frame(minHeight: 44)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CultivationChrome.gold)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
        }
        .padding(.horizontal, 20)
        .accessibilityElement(children: .contain)
    }

    private func mappingRow(symbol: String, title: String, body: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(CultivationChrome.gold)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(CultivationChrome.solidLabel)
                Text(body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
    #endif
}
