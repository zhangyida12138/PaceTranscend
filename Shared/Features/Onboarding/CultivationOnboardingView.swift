import SwiftUI

/// 首次引导：两端单页介绍，保留跳过选项。
public struct CultivationOnboardingView: View {
    var onConnectVein: () async -> Void
    var onSkip: () -> Void
    @EnvironmentObject private var sync: CultivationSyncCoordinator

    public var body: some View {
        ZStack {
            CultivationChrome.ink.ignoresSafeArea()
            #if os(watchOS)
            watchSinglePage
            #else
            phonePage
            #endif
        }
        .environment(\.colorScheme, .dark)
    }

    public init(
        onConnectVein: @escaping () async -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.onConnectVein = onConnectVein
        self.onSkip = onSkip
    }

    private var actions: some View {
        VStack(spacing: 4) {
            if sync.isRequestingHealthAccess {
                ProgressView("正在连接…")
            } else {
                Button {
                    Task {
                        await onConnectVein()
                        CultivationOnboardingFlags.markCompleted()
                    }
                } label: {
                    Text("连接健康数据")
                }
                .buttonStyle(CultivationPrimaryButtonStyle(accent: MajorRealm.qiIntroduction.primary, compact: true))
                Button("稍后再说") {
                    CultivationOnboardingFlags.markCompleted()
                    onSkip()
                }
                .buttonStyle(.plain)
                .font(.footnote)
                .foregroundStyle(CultivationChrome.gold)
                .frame(minHeight: 36)
            }
        }
    }

    #if os(watchOS)
    private var watchSinglePage: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text("步履飞升").font(.headline)
                Text("活动与睡眠转为修为。闭关会写入训练。跳过授权也能挑战每日灵阵。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                actions
            }
            .padding(.horizontal, 4)
        }
    }
    #else
    private var phonePage: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 4)
                    ZStack(alignment: .bottomTrailing) {
                        Image(MajorRealm.qiIntroduction.fashiImageName)
                            .resizable().scaledToFit()
                            .frame(height: min(230, geometry.size.height * 0.27))
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        RealmSealIconView(major: .qiIntroduction, minor: .early, size: 40, showMistParticles: false)
                            .padding(4)
                    }
                    .accessibilityHidden(true)
                    Text("步履飞升")
                        .cultivationDisplayFont(.largeTitle, weight: .semibold)
                    VStack(spacing: 12) {
                        mappingRow(symbol: "figure.walk", title: "积累灵力", body: "步数、活动和锻炼推动境界提升。")
                        mappingRow(symbol: "moon.stars", title: "调养心境", body: "睡眠与心率会影响每日修炼收益。")
                        mappingRow(symbol: "applewatch", title: "闭关修炼", body: "在手表上开始训练，结束后保存到健康。")
                    }
                    .cultivationInsetCard()
                    Text("健康数据在本机计算，修为与结算数据可同步至配对设备。跳过授权也能挑战每日灵阵，稍后可从首页连接。")
                        .font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    actions
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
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
