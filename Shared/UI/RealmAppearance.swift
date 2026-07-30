import SwiftUI

// MARK: - 境界色板与动效（UI 层：仅视觉，领域枚举见 Core/CultivationRealm）

public extension MajorRealm {
    var primary: Color {
        let c = primaryRGB
        return Color(red: c.0, green: c.1, blue: c.2)
    }

    var secondary: Color {
        let c = secondaryRGB
        return Color(red: c.0, green: c.1, blue: c.2)
    }

    var mist: Color {
        primary.opacity(0.35)
    }
}

/// 全局动效 token（雷劫与光环共用节奏）。
public enum XiuxianMotion: Sendable {
    public static let sealPulse = Animation.easeInOut(duration: 2.8).repeatForever(autoreverses: true)
    public static let tribulationIntro = Animation.easeOut(duration: 0.35)
    public static let tribulationPeak = Animation.spring(response: 0.55, dampingFraction: 0.72)
    public static let tribulationOutro = Animation.easeInOut(duration: 0.45)
}
