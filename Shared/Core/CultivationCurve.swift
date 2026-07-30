import Foundation

// MARK: - 升级曲线（Base / 指数可调；maxMajor 为境界上限单一来源）

public enum CultivationCurve: Sendable {
    /// 基础系数（略低于旧版 100，整体再降一档）。
    public static var base: Double = 80

    /// 大境界上限（与 `MajorRealm` 终境 rawValue 一致）。
    public static let maxMajor: Int = 12

    public static let maxMinor: Int = 4

    /// 当前小境界升满所需 EXP。
    ///
    /// 软化公式（相对旧版 Major³）：
    /// `Base × Major² × (1 + 0.12 × Major) × (Minor × 1.2)`
    ///
    /// 中后期增速明显低于立方，同时保留「越高越难」的修仙感。
    public static func expRequired(major: Int, minor: Int) -> Double {
        let m = Double(max(1, min(major, maxMajor)))
        let n = Double(max(1, min(minor, maxMinor)))
        return base * m * m * (1.0 + 0.12 * m) * (n * 1.2)
    }
}
