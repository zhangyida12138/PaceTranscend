import SwiftUI

// MARK: - CultivationChrome（玉简壳 / 启阵按钮 · 独立文件，保证 iPhone / Watch 都能编到）

/// 清冷玉简：墨、玉、金。对比度锁死，气质换皮。
public enum CultivationChrome {
    public static let contentCorner: CGFloat = 12
    public static let insetCorner: CGFloat = 10
    public static let buttonCorner: CGFloat = 11

    public static let ink = Color(red: 0.10, green: 0.12, blue: 0.15)
    public static let inkPressed = Color(red: 0.15, green: 0.17, blue: 0.21)
    public static let solidLabel = Color(red: 0.96, green: 0.95, blue: 0.90)

    public static let gold = Color(red: 0.78, green: 0.68, blue: 0.42)
    public static let goldSoft = Color(red: 0.78, green: 0.68, blue: 0.42).opacity(0.55)

    public static let jadeTop = Color(red: 0.16, green: 0.22, blue: 0.24)
    public static let jadeBottom = Color(red: 0.11, green: 0.15, blue: 0.18)

    /// 心境加成 / 睡眠段（进度条绿）
    public static let qiSleep = Color(red: 0.45, green: 0.88, blue: 0.55)
    /// 心境倍率高亮
    public static let mentalBoost = Color(red: 0.55, green: 0.90, blue: 0.72)
    /// 体质倍率
    public static let constitution = Color(red: 0.92, green: 0.55, blue: 0.55)

    public static var jadeFill: LinearGradient {
        LinearGradient(
            colors: [jadeTop.opacity(0.88), jadeBottom.opacity(0.92)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var insetFill: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.07), Color.white.opacity(0.03)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// 启阵主钮：方中带圆、哑金描边、四角符饰。
public struct CultivationPrimaryButtonStyle: ButtonStyle {
    var accent: Color
    var compact: Bool = false

    public init(accent: Color, compact: Bool = false) {
        self.accent = accent
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        let r = CultivationChrome.buttonCorner
        return configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .headline)
            .foregroundStyle(CultivationChrome.solidLabel)
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 10 : 13)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(configuration.isPressed ? CultivationChrome.inkPressed : CultivationChrome.ink)
            )
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(CultivationChrome.gold.opacity(0.7), lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(accent.opacity(0.35), lineWidth: 0.5)
                    .padding(2)
            )
            .overlay(alignment: .topLeading) {
                cornerMark(size: compact ? 5 : 6).padding(5)
            }
            .overlay(alignment: .topTrailing) {
                cornerMark(size: compact ? 5 : 6).rotationEffect(.degrees(90)).padding(5)
            }
            .overlay(alignment: .bottomTrailing) {
                cornerMark(size: compact ? 5 : 6).rotationEffect(.degrees(180)).padding(5)
            }
            .overlay(alignment: .bottomLeading) {
                cornerMark(size: compact ? 5 : 6).rotationEffect(.degrees(270)).padding(5)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }

    private func cornerMark(size: CGFloat) -> some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: size))
            p.addLine(to: .zero)
            p.addLine(to: CGPoint(x: size, y: 0))
        }
        .stroke(CultivationChrome.goldSoft, lineWidth: 1)
        .frame(width: size, height: size)
    }
}

/// 次要：玉面浅纹 + 金边。
public struct CultivationSecondaryButtonStyle: ButtonStyle {
    var accent: Color

    public init(accent: Color) {
        self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(CultivationChrome.solidLabel.opacity(0.92))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: CultivationChrome.buttonCorner, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.12 : 0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: CultivationChrome.buttonCorner, style: .continuous)
                    .strokeBorder(CultivationChrome.gold.opacity(0.4), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// 十二境壳纹三档：入门薄边、中段完整角饰、高段雾色更显。
public enum CultivationShellTier: Sendable {
    case early   // 1–4
    case middle  // 5–8
    case late    // 9–12

    public static func forMajor(_ major: MajorRealm) -> CultivationShellTier {
        switch major.rawValue {
        case 1...4: return .early
        case 5...8: return .middle
        default: return .late
        }
    }

    public var goldStrokeOpacity: Double {
        switch self {
        case .early: 0.32
        case .middle: 0.48
        case .late: 0.62
        }
    }

    public var mistOverlayOpacity: Double {
        switch self {
        case .early: 0.06
        case .middle: 0.12
        case .late: 0.18
        }
    }

    public var cornerMarkSize: CGFloat {
        switch self {
        case .early: 4
        case .middle: 6
        case .late: 7
        }
    }

    public var showsCornerMarks: Bool {
        self != .early
    }
}

private struct CultivationShellCornerMarks: View {
    var size: CGFloat

    var body: some View {
        GeometryReader { _ in
            ZStack {
                corner.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                corner.rotationEffect(.degrees(90)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                corner.rotationEffect(.degrees(180)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                corner.rotationEffect(.degrees(270)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            .padding(6)
        }
        .allowsHitTesting(false)
    }

    private var corner: some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: size))
            p.addLine(to: .zero)
            p.addLine(to: CGPoint(x: size, y: 0))
        }
        .stroke(CultivationChrome.goldSoft, lineWidth: 1)
        .frame(width: size, height: size)
    }
}

public extension View {
    /// 玉简主壳：墨青底 + 哑金边；可按大境界加深壳纹。
    func cultivationContentShell(mist: Color = .clear, major: MajorRealm = .qiIntroduction) -> some View {
        let tier = CultivationShellTier.forMajor(major)
        return padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: CultivationChrome.contentCorner, style: .continuous)
                    .fill(CultivationChrome.jadeFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: CultivationChrome.contentCorner, style: .continuous)
                            .fill(mist.opacity(tier.mistOverlayOpacity))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: CultivationChrome.contentCorner, style: .continuous)
                            .strokeBorder(CultivationChrome.gold.opacity(tier.goldStrokeOpacity), lineWidth: 1)
                    }
                    .overlay {
                        if tier.showsCornerMarks {
                            CultivationShellCornerMarks(size: tier.cornerMarkSize)
                        }
                    }
            }
            .environment(\.colorScheme, .dark)
    }

    func cultivationInsetCard() -> some View {
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                    .fill(CultivationChrome.insetFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                            .strokeBorder(CultivationChrome.gold.opacity(0.22), lineWidth: 0.8)
                    }
            }
    }

    func cultivationHeroCaptionChrome() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(CultivationChrome.jadeFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(CultivationChrome.gold.opacity(0.4), lineWidth: 1)
                    }
            }
            .environment(\.colorScheme, .dark)
    }

    func cultivationDisplayFont(_ style: Font.TextStyle = .title2, weight: Font.Weight = .semibold) -> some View {
        font(.system(style, design: .serif).weight(weight))
    }
}

struct PracticeBar: View {
    let ratio: Double
    let accent: Color

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(accent.opacity(0.14))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: [accent.opacity(0.7), accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * CGFloat(ratio))
                }
        }
    }
}
