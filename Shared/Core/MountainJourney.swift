import Foundation

struct JourneyStop: Identifiable, Sendable, Equatable {
    let steps: Int
    let name: String
    let icon: String
    let verse: String
    var id: Int { steps }

    static let route: [JourneyStop] = [
        .init(steps: 1_000, name: "听溪渡", icon: "water.waves", verse: "渡口无人，竹筏上却留了一盏温茶。杯底刻着一座山。"),
        .init(steps: 5_000, name: "鸣竹坞", icon: "leaf.fill", verse: "风过竹坞，千竿齐响。循着最清亮的一声，你拾起一管竹笛。"),
        .init(steps: 15_000, name: "栖鹤汀", icon: "bird.fill", verse: "白鹤听见笛音，衔来一根赤线。线的一端，系在云里。"),
        .init(steps: 30_000, name: "照月潭", icon: "moon.stars.fill", verse: "你牵着赤线绕潭半周。月影一分为二，让出潭底的石阶。"),
        .init(steps: 60_000, name: "藏星阁", icon: "sparkles", verse: "阁中星图缺了一角。将茶杯倒扣，山纹恰好接上北斗。"),
        .init(steps: 100_000, name: "松风关", icon: "tree.fill", verse: "守关人递来一封旧信。信里只有四字，山顶相候。"),
        .init(steps: 150_000, name: "云外台", icon: "cloud.fill", verse: "穿过最后一层云，你听见溪水声。那条竹筏正浮在天边。"),
        .init(steps: 210_000, name: "问天峰", icon: "mountain.2.fill", verse: "峰顶空无一人。你终于想起，自己还欠下一位过客一盏温茶。")
    ]
}

/// 每个自然月单独计算，无需另存健康数据或合并两端的奖励。
struct JourneyMonth: Sendable, Equatable {
    let dates: [Date]
    let end: Date
    let leadingBlanks: Int
    static let maxOffset = 11

    init(now: Date, monthsAgo: Int, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let offset = min(Self.maxOffset, max(0, monthsAgo))
        let first = cal.dateInterval(of: .month, for: now)?.start ?? cal.startOfDay(for: now)
        let start = cal.date(byAdding: .month, value: -offset, to: first) ?? first
        let next = cal.date(byAdding: .month, value: 1, to: start) ?? now
        let limit = offset == 0 ? now : next
        end = limit
        leadingBlanks = (cal.component(.weekday, from: start) + 5) % 7
        dates = (0..<31).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
            .filter { $0 < next && $0 <= limit }
    }
}

struct MountainJourney: Sendable {
    let days: [PracticeDay]
    let steps: Int
    let unlocked: Int
    let bestDay: PracticeDay?
    let longestRun: Int

    init(days: [PracticeDay]) {
        self.days = days
        var total = 0, run = 0, longest = 0
        var best: PracticeDay?
        for day in days {
            let count = max(0, day.value ?? 0)
            total += count
            run = count > 0 ? run + 1 : 0
            longest = max(longest, run)
            if count > (best?.value ?? 0) { best = day }
        }
        steps = total
        longestRun = longest
        bestDay = best
        unlocked = JourneyStop.route.prefix { $0.steps <= total }.count
    }

    var next: JourneyStop? { JourneyStop.route.dropFirst(unlocked).first }
    var current: JourneyStop? { JourneyStop.route.prefix(unlocked).last }
    var fraction: Double {
        guard let next else { return 1 }
        let start = current?.steps ?? 0
        return Double(steps - start) / Double(next.steps - start)
    }
}
