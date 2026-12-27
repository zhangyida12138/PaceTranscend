import Foundation

/// 时间均取自 HealthKit 有效时长。暂停、收功和最终保存可以重复提交同一份累计读数。
struct RetreatProgress {
    static let choices = [0, 5, 10, 15, 20, 30, 45, 60, 90]
    let targetMinutes: Int
    private(set) var reached = false
    private var creditedSeconds: TimeInterval = 0
    private var creditedEnergy: Double = 0

    init(targetMinutes: Int = 0) {
        self.targetMinutes = Self.choices.contains(targetMinutes) ? targetMinutes : 0
    }

    mutating func updateGoal(elapsed: TimeInterval) -> Bool {
        guard !reached, targetMinutes > 0, elapsed.isFinite,
              elapsed >= Double(targetMinutes * 60) else { return false }
        reached = true
        return true
    }

    mutating func takeDelta(elapsed: TimeInterval, energy: Double, flush: Bool) -> (kcal: Double, minutes: Double)? {
        guard elapsed.isFinite, energy.isFinite else { return nil }
        let seconds = max(0, elapsed - creditedSeconds)
        let kcal = max(0, energy - creditedEnergy)
        guard seconds >= 15 || (flush && (seconds > 0 || kcal > 0)) else { return nil }
        creditedSeconds = max(creditedSeconds, elapsed)
        creditedEnergy = max(creditedEnergy, energy)
        return (kcal, seconds / 60)
    }
}
