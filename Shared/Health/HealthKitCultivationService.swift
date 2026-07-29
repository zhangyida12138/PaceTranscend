import Foundation
import HealthKit

// MARK: - 当日健康读数（供灵力换算）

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
        standHoursToday: Double = 0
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
    }
}

// MARK: - HealthKit 读取（watchOS / iOS 共用）

public enum HealthKitCultivationService {
    public static let readTypes: Set<HKObjectType> = {
        var types = Set<HKObjectType>()
        let quantityIDs: [HKQuantityTypeIdentifier] = [
            .activeEnergyBurned,
            .stepCount,
            .appleExerciseTime,
            .restingHeartRate,
            .heartRate,
            .heartRateVariabilitySDNN,
            .distanceWalkingRunning
        ]
        for id in quantityIDs {
            if let t = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(t)
            }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleep)
        }
        if let stand = HKObjectType.categoryType(forIdentifier: .appleStandHour) {
            types.insert(stand)
        }
        types.insert(HKObjectType.activitySummaryType())
        types.insert(HKObjectType.workoutType())
        return types
    }()

    public static let shareTypes: Set<HKSampleType> = {
        var types = Set<HKSampleType>()
        types.insert(HKObjectType.workoutType())
        return types
    }()

    public static var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public static func requestAuthorization(healthStore: HKHealthStore = HKHealthStore()) async throws {
        guard isAvailable else { return }
        try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
    }

    public static func fetchTodayMetrics(
        healthStore: HKHealthStore = HKHealthStore(),
        calendar: Calendar = .current
    ) async throws -> CultivationDayMetrics {
        guard isAvailable else { return CultivationDayMetrics() }

        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let dayPredicate = HKQuery.predicateForSamples(withStart: startOfDay, end: now, options: .strictStartDate)

        async let kcal = quantitySum(.activeEnergyBurned, unit: .kilocalorie(), predicate: dayPredicate, healthStore: healthStore)
        async let steps = quantitySum(.stepCount, unit: .count(), predicate: dayPredicate, healthStore: healthStore)
        async let exercise = quantitySum(.appleExerciseTime, unit: .minute(), predicate: dayPredicate, healthStore: healthStore)
        async let sleep = fetchLastNightSleep(healthStore: healthStore, calendar: calendar, reference: now)
        async let rhr = HealthKitAsyncQueries.latestQuantity(.restingHeartRate, unit: HealthKitAsyncQueries.heartRateUnit, healthStore: healthStore)
        async let hrv = HealthKitAsyncQueries.latestQuantity(
            .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            healthStore: healthStore
        )
        async let standToday = HealthKitAsyncQueries.countStandHours(start: startOfDay, end: now, healthStore: healthStore)
        async let sedentary = isSedentaryOverTwoHours(now: now, calendar: calendar, healthStore: healthStore)
        async let ringsToday = anyRingClosed(on: now, calendar: calendar, healthStore: healthStore)
        async let ringsYesterday: Bool = {
            guard let y = calendar.date(byAdding: .day, value: -1, to: startOfDay) else { return false }
            return try await anyRingClosed(on: y, calendar: calendar, healthStore: healthStore)
        }()
        async let outdoor = hasOutdoorWorkout(since: startOfDay, healthStore: healthStore)

        let sleepResult = try await sleep
        let exerciseMinutes = try await exercise

        return CultivationDayMetrics(
            activeKcal: try await kcal,
            exerciseMinutes: exerciseMinutes,
            steps: try await steps,
            lastNightSleepHours: sleepResult?.totalHours,
            deepSleepFraction: sleepResult?.deepFraction,
            restingHeartRate: try await rhr,
            isExercisingRecently: exerciseMinutes >= 1,
            sleptAfter2AM: sleepResult?.sleptAfter2AM ?? false,
            sedentaryOverTwoHours: try await sedentary,
            anyRingClosedToday: try await ringsToday,
            anyRingClosedYesterday: try await ringsYesterday,
            hrvSDNN: try await hrv,
            hasOutdoorWorkoutToday: try await outdoor,
            standHoursToday: try await standToday
        )
    }

    private static func quantitySum(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate,
        healthStore: HKHealthStore
    ) async throws -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return 0 }
        return try await HealthKitAsyncQueries.cumulativeSum(
            type: type,
            unit: unit,
            predicate: predicate,
            healthStore: healthStore
        )
    }

    private struct SleepSummary {
        var totalHours: Double
        var deepFraction: Double
        var sleptAfter2AM: Bool
    }

    private static func fetchLastNightSleep(
        healthStore: HKHealthStore,
        calendar: Calendar,
        reference: Date
    ) async throws -> SleepSummary? {
        let todayStart = calendar.startOfDay(for: reference)
        guard let windowStart = calendar.date(byAdding: .hour, value: -36, to: todayStart) else { return nil }

        let samples = try await HealthKitAsyncQueries.categorySamples(
            .sleepAnalysis,
            start: windowStart,
            end: reference,
            healthStore: healthStore
        )

        var intervals: [(start: Date, end: Date, isDeep: Bool)] = []
        for sample in samples {
            guard SleepAnalysis.asleepSampleValues.contains(sample.value) else { continue }
            let isDeep = sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue
            intervals.append((sample.startDate, sample.endDate, isDeep))
        }
        guard !intervals.isEmpty else { return nil }

        intervals.sort { $0.start < $1.start }
        var merged: [(start: Date, end: Date, deepSeconds: Double)] = []
        for item in intervals {
            if var last = merged.last, item.start <= last.end {
                last.end = max(last.end, item.end)
                if item.isDeep {
                    last.deepSeconds += item.end.timeIntervalSince(item.start)
                }
                merged[merged.count - 1] = last
            } else {
                let deepSec = item.isDeep ? item.end.timeIntervalSince(item.start) : 0
                merged.append((item.start, item.end, deepSec))
            }
        }

        guard let main = merged.max(by: { ($0.end.timeIntervalSince($0.start)) < ($1.end.timeIntervalSince($1.start)) }) else {
            return nil
        }
        let total = main.end.timeIntervalSince(main.start)
        guard total > 0 else { return nil }

        let onsetHour = calendar.component(.hour, from: main.start)
        let onsetMinute = calendar.component(.minute, from: main.start)
        // 凌晨 2:00 之后、正午之前入睡 → 熬夜之灾
        let sleptAfter2AM =
            (onsetHour > 2 && onsetHour < 12)
            || (onsetHour == 2 && onsetMinute > 0)

        return SleepSummary(
            totalHours: total / 3600.0,
            deepFraction: main.deepSeconds / total,
            sleptAfter2AM: sleptAfter2AM
        )
    }

    private static func isSedentaryOverTwoHours(
        now: Date,
        calendar: Calendar,
        healthStore: HKHealthStore
    ) async throws -> Bool {
        let hour = calendar.component(.hour, from: now)
        // 仅在日间判定久坐
        guard hour >= 8, hour <= 22 else { return false }
        guard let windowStart = calendar.date(byAdding: .hour, value: -2, to: now) else { return false }
        let stands = try await HealthKitAsyncQueries.categorySamples(
            .appleStandHour,
            start: windowStart,
            end: now,
            healthStore: healthStore
        )
        let stood = stands.contains { $0.value == HKCategoryValueAppleStandHour.stood.rawValue }
        return !stood
    }

    private static func anyRingClosed(
        on day: Date,
        calendar: Calendar,
        healthStore: HKHealthStore
    ) async throws -> Bool {
        if let summary = try await HealthKitAsyncQueries.activitySummary(for: day, calendar: calendar, healthStore: healthStore) {
            let move = summary.activeEnergyBurned.doubleValue(for: .kilocalorie())
            let moveGoal = summary.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie())
            let exercise = summary.appleExerciseTime.doubleValue(for: .minute())
            let exerciseGoal = summary.appleExerciseTimeGoal.doubleValue(for: .minute())
            let stand = summary.appleStandHours.doubleValue(for: .count())
            let standGoal = summary.appleStandHoursGoal.doubleValue(for: .count())
            if moveGoal > 0, move >= moveGoal { return true }
            if exerciseGoal > 0, exercise >= exerciseGoal { return true }
            if standGoal > 0, stand >= standGoal { return true }
            // 无目标时的代理：任一项有实质活动
            return move >= 200 || exercise >= 15 || stand >= 6
        }

        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return false }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: min(end, Date()), options: .strictStartDate)
        let kcal = try await quantitySum(.activeEnergyBurned, unit: .kilocalorie(), predicate: predicate, healthStore: healthStore)
        let exercise = try await quantitySum(.appleExerciseTime, unit: .minute(), predicate: predicate, healthStore: healthStore)
        let stand = try await HealthKitAsyncQueries.countStandHours(start: start, end: min(end, Date()), healthStore: healthStore)
        return kcal >= 200 || exercise >= 15 || stand >= 6
    }

    private static func hasOutdoorWorkout(since start: Date, healthStore: HKHealthStore) async throws -> Bool {
        let workouts = try await HealthKitAsyncQueries.workouts(since: start, healthStore: healthStore)
        for w in workouts {
            if let indoor = w.metadata?[HKMetadataKeyIndoorWorkout] as? Bool {
                if !indoor { return true }
            } else {
                // 无室内标记的步行/跑步/骑行视为户外倾向
                switch w.workoutActivityType {
                case .walking, .running, .hiking, .cycling, .traditionalStrengthTraining:
                    return true
                default:
                    continue
                }
            }
        }
        return false
    }
}
