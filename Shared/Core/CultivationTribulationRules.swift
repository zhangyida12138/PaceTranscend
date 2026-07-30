import Foundation

/// 渡劫纯规则（单测友好，与 LocalStore / Evaluator 保持一致）。
public enum CultivationTribulationRules: Sendable {
    /// 失败保留修为比例（留存向：由 0.8 调整为 0.9，即 −10%）。
    public static let failureExperienceFactor = 0.9
    /// 失败后冷却天数（由 7 调整为 3）。
    public static let lockoutDays = 3
    public static let timeoutDays = 14

    public static func experienceAfterFailure(_ experience: Double) -> Double {
        max(0, experience * failureExperienceFactor)
    }

    public static func isTimedOut(startedAt: Date?, now: Date = Date(), fulfilled: Bool) -> Bool {
        guard let started = startedAt, !fulfilled else { return false }
        return now.timeIntervalSince(started) > Double(timeoutDays) * 86_400
    }

    public static func lockoutUntil(from date: Date = Date(), calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: lockoutDays, to: date)
    }
}
