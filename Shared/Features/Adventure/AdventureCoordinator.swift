import Foundation

/// 本周奇遇：绑定 HealthKit 圆环 / 运动目标。
public struct AdventureQuest: Identifiable, Sendable, Equatable {
    public enum Goal: String, Sendable, Codable, CaseIterable {
        case closeMoveRing
        case exerciseMinutes
        case standHours
        case sleepHours

        public var title: String {
            switch self {
            case .closeMoveRing: "闭合活动环"
            case .exerciseMinutes: "锻炼达标"
            case .standHours: "站立达标"
            case .sleepHours: "安眠滋元"
            }
        }

        public var subtitle: String {
            switch self {
            case .closeMoveRing: "今日闭合活动能量环（或 ≥300 千卡）"
            case .exerciseMinutes: "今日锻炼 ≥ 30 分钟"
            case .standHours: "今日站立 ≥ 10 小时"
            case .sleepHours: "昨夜睡眠 ≥ 7 小时"
            }
        }
    }

    public var id: String
    public var weekKey: String
    public var goal: Goal
    public var progress: Double
    public var isComplete: Bool
    public var rewardClaimed: Bool

    public var title: String { "本周奇遇 · \(goal.title)" }
    public var subtitle: String { goal.subtitle }
}

@MainActor
public final class AdventureCoordinator: ObservableObject {
    public static let shared = AdventureCoordinator()

    @Published public private(set) var currentQuest: AdventureQuest?
    @Published public private(set) var inviteVisible = false
    @Published public private(set) var lastMessage: String?

    private let defaultsKey = "adventure.quest.v1"

    private struct Persisted: Codable {
        var weekKey: String
        var goalRaw: String
        var rewardClaimed: Bool
        var inviteDismissedWeek: String?
    }

    private init() {
        refreshQuestIdentity()
    }

    public func refreshQuestIdentity() {
        let week = Self.weekKey()
        var p = load() ?? Persisted(weekKey: week, goalRaw: Self.goal(for: week).rawValue, rewardClaimed: false, inviteDismissedWeek: nil)
        if p.weekKey != week {
            p = Persisted(weekKey: week, goalRaw: Self.goal(for: week).rawValue, rewardClaimed: false, inviteDismissedWeek: p.inviteDismissedWeek)
            save(p)
        }
        let goal = AdventureQuest.Goal(rawValue: p.goalRaw) ?? Self.goal(for: week)
        currentQuest = AdventureQuest(
            id: week,
            weekKey: week,
            goal: goal,
            progress: 0,
            isComplete: false,
            rewardClaimed: p.rewardClaimed
        )
        inviteVisible = p.inviteDismissedWeek != week
    }

    public func updateProgress(with metrics: CultivationDayMetrics) {
        refreshQuestIdentity()
        guard var quest = currentQuest else { return }
        let (progress, complete) = Self.evaluate(goal: quest.goal, metrics: metrics)
        quest.progress = progress
        quest.isComplete = complete
        currentQuest = quest

        if complete, !quest.rewardClaimed {
            claimRewardIfNeeded()
        }
    }

    public func dismissInvite() {
        var p = load() ?? Persisted(weekKey: Self.weekKey(), goalRaw: currentQuest?.goal.rawValue ?? "closeMoveRing", rewardClaimed: false, inviteDismissedWeek: nil)
        p.inviteDismissedWeek = Self.weekKey()
        save(p)
        inviteVisible = false
    }

    public func claimRewardIfNeeded() {
        guard var quest = currentQuest, quest.isComplete, !quest.rewardClaimed else { return }
        let store = CultivationLocalStore.shared
        let reward = CultivationSpiritFormulas.adventureRewardSpirit(
            majorLevel: store.major,
            minorLevel: store.minor
        )
        store.gainSpirit(reward)
        quest.rewardClaimed = true
        currentQuest = quest
        var p = load() ?? Persisted(weekKey: quest.weekKey, goalRaw: quest.goal.rawValue, rewardClaimed: true, inviteDismissedWeek: nil)
        p.rewardClaimed = true
        save(p)
        lastMessage = "奇遇圆满，灵力 +\(Int(reward))"
    }

    private static func evaluate(goal: AdventureQuest.Goal, metrics: CultivationDayMetrics) -> (Double, Bool) {
        switch goal {
        case .closeMoveRing:
            let p = min(1, metrics.activeKcal / 300)
            return (p, metrics.anyRingClosedToday || metrics.activeKcal >= 300)
        case .exerciseMinutes:
            let p = min(1, metrics.exerciseMinutes / 30)
            return (p, metrics.exerciseMinutes >= 30)
        case .standHours:
            let p = min(1, metrics.standHoursToday / 10)
            return (p, metrics.standHoursToday >= 10)
        case .sleepHours:
            let hours = metrics.lastNightSleepHours ?? 0
            let p = min(1, hours / 7)
            return (p, hours >= 7)
        }
    }

    private static func weekKey(date: Date = Date(), calendar: Calendar = .current) -> String {
        let y = calendar.component(.yearForWeekOfYear, from: date)
        let w = calendar.component(.weekOfYear, from: date)
        return String(format: "%04d-W%02d", y, w)
    }

    private static func goal(for weekKey: String) -> AdventureQuest.Goal {
        let hash = weekKey.utf8.reduce(0) { ($0 &+ Int($1)) % AdventureQuest.Goal.allCases.count }
        return AdventureQuest.Goal.allCases[hash]
    }

    private func load() -> Persisted? {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(Persisted.self, from: data)
    }

    private func save(_ p: Persisted) {
        if let data = try? JSONEncoder().encode(p) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
