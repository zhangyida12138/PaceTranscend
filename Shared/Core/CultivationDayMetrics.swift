import Foundation

/// 当日健康读数 DTO（Core：无 HealthKit，供 Store / Adventure / Sync 共用）。
public struct CultivationDayMetrics: Sendable, Equatable {
    public var activeKcal: Double
    public var exerciseMinutes: Double
    public var steps: Double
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
        activeKcal: Double = 0,
        exerciseMinutes: Double = 0,
        steps: Double = 0,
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
        self.activeKcal = activeKcal
        self.exerciseMinutes = exerciseMinutes
        self.steps = steps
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
