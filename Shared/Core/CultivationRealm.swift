import Foundation

// MARK: - 境界领域模型（Core：无 SwiftUI，Complications / 单测可安全依赖）

/// 小境界：初期…圆满。
public enum MinorRealmStage: Int, CaseIterable, Sendable {
    case early = 1
    case mid = 2
    case late = 3
    case peak = 4

    public var title: String {
        switch self {
        case .early: "初期"
        case .mid: "中期"
        case .late: "后期"
        case .peak: "圆满"
        }
    }

    /// 0...1，用于统一微调发光强度。
    public var auraStrength: Double {
        switch self {
        case .early: 0.72
        case .mid: 0.82
        case .late: 0.92
        case .peak: 1.0
        }
    }
}

/// 大境界阶梯（rawValue 与 `CultivationCurve.maxMajor` 对齐）。
public enum MajorRealm: Int, CaseIterable, Sendable {
    case qiIntroduction = 1
    case foundation = 2
    case aperture = 3
    case tranquility = 4
    case goldenCore = 5
    case nascentSoul = 6
    case union = 7
    case tribulation = 8
    case ascension = 9
    case voidRefinement = 10
    case trueCave = 11
    case immortalDao = 12

    public var title: String {
        switch self {
        case .qiIntroduction: "引气入体"
        case .foundation: "筑基培元"
        case .aperture: "开光通窍"
        case .tranquility: "灵寂虚度"
        case .goldenCore: "金丹凝练"
        case .nascentSoul: "元神出窍"
        case .union: "合体期"
        case .tribulation: "渡劫期"
        case .ascension: "大乘飞升"
        case .voidRefinement: "炼虚合道"
        case .trueCave: "洞真通玄"
        case .immortalDao: "证道成仙"
        }
    }

    /// SF Symbol 名（表盘 / 印玺共用）。
    public var symbolName: String {
        switch self {
        case .qiIntroduction: "wind"
        case .foundation: "leaf.circle"
        case .aperture: "sun.max.circle"
        case .tranquility: "moon.stars.circle"
        case .goldenCore: "circle.circle"
        case .nascentSoul: "sparkles"
        case .union: "person.2.circle"
        case .tribulation: "cloud.bolt.circle"
        case .ascension: "crown.fill"
        case .voidRefinement: "tornado"
        case .trueCave: "triangle.circle.fill"
        case .immortalDao: "star.circle.fill"
        }
    }

    /// 大境界法相 Asset 名（一小境只改印玺角标，不换立绘）。
    public var fashiImageName: String {
        switch self {
        case .qiIntroduction: "FashiQiIntroduction"
        case .foundation: "FashiFoundation"
        case .aperture: "FashiAperture"
        case .tranquility: "FashiTranquility"
        case .goldenCore: "FashiGoldenCore"
        case .nascentSoul: "FashiNascentSoul"
        case .union: "FashiUnion"
        case .tribulation: "FashiTribulation"
        case .ascension: "FashiAscension"
        case .voidRefinement: "FashiVoidRefinement"
        case .trueCave: "FashiTrueCave"
        case .immortalDao: "FashiImmortalDao"
        }
    }

    /// 主色 RGB（0…1），供 UI / Widget 转 `Color`，避免 Core 依赖 SwiftUI。
    public var primaryRGB: (Double, Double, Double) {
        switch self {
        case .qiIntroduction: (0.55, 0.92, 0.78)
        case .foundation: (0.35, 0.78, 0.72)
        case .aperture: (0.98, 0.82, 0.45)
        case .tranquility: (0.72, 0.62, 0.95)
        case .goldenCore: (0.98, 0.62, 0.28)
        case .nascentSoul: (0.45, 0.92, 0.98)
        case .union: (0.98, 0.72, 0.82)
        case .tribulation: (0.62, 0.48, 0.98)
        case .ascension: (0.95, 0.94, 0.88)
        case .voidRefinement: (0.78, 0.88, 0.98)
        case .trueCave: (0.55, 0.72, 0.92)
        case .immortalDao: (0.98, 0.95, 0.72)
        }
    }

    public var secondaryRGB: (Double, Double, Double) {
        switch self {
        case .qiIntroduction: (0.82, 0.98, 0.95)
        case .foundation: (0.55, 0.92, 0.85)
        case .aperture: (0.98, 0.94, 0.62)
        case .tranquility: (0.88, 0.78, 0.98)
        case .goldenCore: (0.98, 0.88, 0.42)
        case .nascentSoul: (0.72, 0.55, 0.98)
        case .union: (0.98, 0.85, 0.72)
        case .tribulation: (0.42, 0.78, 0.98)
        case .ascension: (0.98, 0.92, 0.72)
        case .voidRefinement: (0.92, 0.95, 1.0)
        case .trueCave: (0.72, 0.85, 0.98)
        case .immortalDao: (1.0, 0.98, 0.88)
        }
    }

    public static func clampedMajor(_ raw: Int) -> MajorRealm {
        let v = min(max(raw, 1), CultivationCurve.maxMajor)
        return MajorRealm(rawValue: v) ?? .qiIntroduction
    }

    public static func clampedMinor(_ raw: Int) -> MinorRealmStage {
        let v = min(max(raw, 1), CultivationCurve.maxMinor)
        return MinorRealmStage(rawValue: v) ?? .early
    }
}
