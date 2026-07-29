import Foundation

// MARK: - 升级曲线（与 docs/DESIGN.md 公式一致，Base 可调）

public enum CultivationCurve: Sendable {
    public static var base: Double = 100

    /// 当前小境界升满所需 EXP（未满圆满时用于进度条；圆满时亦为渡劫前容量上限）。
    public static func expRequired(major: Int, minor: Int) -> Double {
        let m = max(1, min(major, 9))
        let n = max(1, min(minor, 4))
        return base * pow(Double(m), 3) * (Double(n) * 1.2)
    }
}
