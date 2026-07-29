import Foundation

/// 页面天气氛围（真实天气或随机）。
public enum WeatherBackdropKind: String, Sendable, CaseIterable, Codable {
    case clear
    case cloudy
    case rain
    case snow
    case storm
    case fog
    case night

    public var title: String {
        switch self {
        case .clear: "晴空"
        case .cloudy: "多云"
        case .rain: "细雨"
        case .snow: "瑞雪"
        case .storm: "雷雨"
        case .fog: "云雾"
        case .night: "夜色"
        }
    }

    /// 修仙异象名（导航展示）。
    public var omenTitle: String {
        switch self {
        case .clear: "灵日照顶"
        case .cloudy: "祥云护脉"
        case .rain: "灵雨洗尘"
        case .snow: "霜华凝气"
        case .storm: "劫云将临"
        case .fog: "山岚隐脉"
        case .night: "星斗垂芒"
        }
    }

    /// Open-Meteo WMO weather_code → 氛围。
    public static func from(wmoCode: Int, isDay: Bool) -> WeatherBackdropKind {
        if !isDay {
            switch wmoCode {
            case 0, 1: return .night
            case 71...77, 85, 86: return .snow
            case 95...99: return .storm
            case 51...67, 80...82: return .rain
            case 45, 48: return .fog
            default: return .night
            }
        }
        switch wmoCode {
        case 0, 1: return .clear
        case 2, 3: return .cloudy
        case 45, 48: return .fog
        case 51...67, 80...82: return .rain
        case 71...77, 85, 86: return .snow
        case 95...99: return .storm
        default: return .cloudy
        }
    }

    public static func random(excludingNightAtDaytime: Bool = true) -> WeatherBackdropKind {
        var pool = WeatherBackdropKind.allCases
        if excludingNightAtDaytime {
            let hour = Calendar.current.component(.hour, from: Date())
            if hour >= 6, hour < 19 {
                pool.removeAll { $0 == .night }
            }
        }
        return pool.randomElement() ?? .clear
    }

    /// 是否偏暗（用于 scrim / chrome 决策）。
    public var isDark: Bool {
        switch self {
        case .storm, .night, .rain: true
        case .clear, .cloudy, .snow, .fog: false
        }
    }
}
