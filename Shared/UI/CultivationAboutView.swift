import SwiftUI

/// 关于 / 数据与隐私 / 健康声明（应用内可读，不依赖外链）。
public struct CultivationAboutView: View {
    #if os(iOS)
    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }
    #else
    private var appVersion: String { "1.0" }
    #endif

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                aboutSection
                privacySection
                healthDisclaimer
                #if os(iOS)
                if let url = URL(string: "https://example.com/pacetranscend-privacy") {
                    Link("网页版隐私政策（占位）", destination: url)
                        .font(.footnote)
                        .foregroundStyle(CultivationChrome.gold)
                }
                #endif
            }
            .padding(16)
        }
        .navigationTitle("关于步履飞升")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .environment(\.colorScheme, .dark)
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("关于")
                .cultivationDisplayFont(.headline, weight: .semibold)
            Text("把自律变成仙力——用 Apple Watch 健康数据驱动的修仙养成。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("版本 \(appVersion)")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Text("本软件以 MIT 许可证开源发布。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .cultivationInsetCard()
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("数据与隐私")
                .cultivationDisplayFont(.headline, weight: .semibold)
            bullet("沟通灵脉：读取活动能量、步数、锻炼、睡眠、静息心率、HRV 等，仅用于计算本机修为与渡劫判定。")
            bullet("定位：可选，仅用于天气异象背景；拒绝后使用随机异象，不反复索取。")
            bullet("天气：开启后，向 Open-Meteo 发送保留一位小数的经纬度以获取天气码，不绑定账号。")
            bullet("无账号、无广告追踪、不上传修为存档；进度及结算所需的活动计数、心率基线可同步至配对设备。")
        }
        .cultivationInsetCard()
    }

    private var healthDisclaimer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("健康声明")
                .cultivationDisplayFont(.headline, weight: .semibold)
            Text("步履飞升为娱乐与健康激励类应用，不是医疗器械，不提供诊断、治疗或医学建议。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .cultivationInsetCard()
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .foregroundStyle(CultivationChrome.gold)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if os(watchOS)
/// Watch 极简关于一行入口内容。
public struct CultivationAboutCompactView: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("步履飞升")
                .font(.headline)
            Text("娱乐养成 · 非医疗。修为可与手机同步。详情请在 iPhone 的「设置 › 关于与隐私」查看。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
#endif
