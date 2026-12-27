import Foundation

/// 当日健康读数 DTO（Core：无 HealthKit，供 Store / Adventure / Sync 共用）。
public struct CultivationDayMetrics: Sendable, Equatable {
    public var moveRingClosed = false
    public var yesterdayKnown = false
    /// 零值也能展示，但不能单独触发日修奖励。
    var hasDisplayReadings: Bool {
        hasReadings || activeKcalReading != nil || stepsReading != nil || exerciseMinutesReading != nil
    }

    public var hasReadings: Bool {
        activeKcal > 0 || steps > 0 || exerciseMinutes > 0 || standHoursToday > 0 ||
        lastNightSleepHours != nil || anyRingClosedToday
    }
    fileprivate var activeKcalReading: Double?
    public var activeKcal: Double {
        get { activeKcalReading ?? 0 }
        set { activeKcalReading = newValue }
    }
    fileprivate var exerciseMinutesReading: Double?
    public var exerciseMinutes: Double {
        get { exerciseMinutesReading ?? 0 }
        set { exerciseMinutesReading = newValue }
    }
    fileprivate var stepsReading: Double?
    public var steps: Double {
        get { stepsReading ?? 0 }
        set { stepsReading = newValue }
    }
    public var lastNightSleepHours: Double?
    public var deepSleepFraction: Double?
    public var restingHeartRate: Double?
    public var isExercisingRecently: Bool
    /// 昨夜入睡时刻晚于凌晨 2:00（熬夜之灾）。
    public var sleptAfter2AM: Bool
    /// 距上次站立已超过 2 小时（日间久坐）。
    public var sedentaryOverTwoHours: Bool
    /// 今日是否闭合任一圆环（活动/锻炼/站立）。
    public var anyRingClosedToday: Bool
    /// 昨日是否闭合任一圆环（断修判定）。
    public var anyRingClosedYesterday: Bool
    /// 最新 HRV SDNN（毫秒）。
    public var hrvSDNN: Double?
    /// 今日有户外体能训练（洞天福地代理，无需 GPS）。
    public var hasOutdoorWorkoutToday: Bool
    public var standHoursToday: Double
    /// 最新 VO2 Max（ml/(kg·min)）；元神吐纳玩法。
    public var vo2Max: Double?

    public init(
        activeKcal: Double? = nil,
        exerciseMinutes: Double? = nil,
        steps: Double? = nil,
        lastNightSleepHours: Double? = nil,
        deepSleepFraction: Double? = nil,
        restingHeartRate: Double? = nil,
        isExercisingRecently: Bool = false,
        sleptAfter2AM: Bool = false,
        sedentaryOverTwoHours: Bool = false,
        anyRingClosedToday: Bool = false,
        anyRingClosedYesterday: Bool = false,
        hrvSDNN: Double? = nil,
        hasOutdoorWorkoutToday: Bool = false,
        standHoursToday: Double = 0,
        vo2Max: Double? = nil
    ) {
        self.activeKcalReading = activeKcal
        self.exerciseMinutesReading = exerciseMinutes
        self.stepsReading = steps
        self.lastNightSleepHours = lastNightSleepHours
        self.deepSleepFraction = deepSleepFraction
        self.restingHeartRate = restingHeartRate
        self.isExercisingRecently = isExercisingRecently
        self.sleptAfter2AM = sleptAfter2AM
        self.sedentaryOverTwoHours = sedentaryOverTwoHours
        self.anyRingClosedToday = anyRingClosedToday
        self.anyRingClosedYesterday = anyRingClosedYesterday
        self.hrvSDNN = hrvSDNN
        self.hasOutdoorWorkoutToday = hasOutdoorWorkoutToday
        self.standHoursToday = standHoursToday
        self.vo2Max = vo2Max
    }
}

/// 个人目标只影响展示，不改变灵力结算或系统圆环。
enum PracticeMetric: String, CaseIterable, Identifiable, Sendable {
    case steps = "步数"
    case exercise = "锻炼"
    case energy = "活动能量"

    var id: String { rawValue }
    var unit: String {
        switch self { case .steps: "步"; case .exercise: "分钟"; case .energy: "千卡" }
    }
    var icon: String {
        switch self { case .steps: "figure.walk"; case .exercise: "timer"; case .energy: "flame.fill" }
    }
    var increment: Int {
        switch self { case .steps: 500; case .exercise: 5; case .energy: 50 }
    }
    var range: ClosedRange<Int> {
        switch self { case .steps: 500...50000; case .exercise: 5...240; case .energy: 50...2000 }
    }
    func reading(_ data: CultivationDayMetrics) -> Int? {
        let raw = switch self {
        case .steps: data.stepsReading
        case .exercise: data.exerciseMinutesReading
        case .energy: data.activeKcalReading
        }
        guard let raw else { return nil }
        return Int(exactly: raw.rounded(.down)).map { max(0, $0) }
    }
}

/// 向前按七个本地自然日分页，历史页的截止时间为下一页零点。
struct PracticePeriod: Equatable, Sendable {
    static let maxOffset = 51
    let dates: [Date]
    let end: Date

    init(now: Date, weeksAgo: Int, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let offset = -7 * min(Self.maxOffset, max(0, weeksAgo))
        let last = calendar.date(byAdding: .day, value: offset, to: today) ?? today
        dates = PracticeDay.lastWeek(ending: last, calendar: calendar)
        end = offset == 0 ? now : calendar.date(byAdding: .day, value: 1, to: last) ?? now
    }
}

struct PracticeDay: Identifiable, Sendable, Equatable {
    let date: Date
    let value: Int?
    var id: Date { date }

    static func lastWeek(ending now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    static func summary(_ days: [PracticeDay], goal: Int) -> (average: Int, reached: Int, count: Int) {
        let values = days.compactMap(\.value)
        return (values.reduce(0, +) / max(1, values.count), values.filter { $0 >= goal }.count, values.count)
    }
}
