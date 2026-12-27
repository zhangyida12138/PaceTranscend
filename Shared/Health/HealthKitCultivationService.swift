import Foundation
import HealthKit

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
            .distanceWalkingRunning,
            .vo2Max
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
        async let ringsYesterday: RingResult = {
            guard let y = calendar.date(byAdding: .day, value: -1, to: startOfDay) else { return RingResult() }
            return try await anyRingClosed(on: y, calendar: calendar, healthStore: healthStore)
        }()
        async let outdoor = hasOutdoorWorkout(since: startOfDay, healthStore: healthStore)
        async let vo2 = HealthKitAsyncQueries.latestQuantity(
            .vo2Max,
            unit: HKUnit(from: "ml/kg*min"),
            healthStore: healthStore
        )

        let sleepResult = try await sleep
        let exerciseMinutes = try await exercise

        let today = try await ringsToday
        let yesterday = try await ringsYesterday
        var metrics = CultivationDayMetrics(
            activeKcal: try await kcal,
            exerciseMinutes: exerciseMinutes,
            steps: try await steps,
            lastNightSleepHours: sleepResult?.totalHours,
            deepSleepFraction: sleepResult?.deepFraction,
            restingHeartRate: try await rhr,
            isExercisingRecently: (exerciseMinutes ?? 0) >= 1,
            sleptAfter2AM: sleepResult?.sleptAfter2AM ?? false,
            sedentaryOverTwoHours: try await sedentary,
            anyRingClosedToday: today.any,
            anyRingClosedYesterday: yesterday.any,
            hrvSDNN: try await hrv,
            hasOutdoorWorkoutToday: try await outdoor,
            standHoursToday: try await standToday,
            vo2Max: try await vo2
        )
        metrics.moveRingClosed = today.move
        metrics.yesterdayKnown = yesterday.known
        return metrics
    }

    private static func quantitySum(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate,
        healthStore: HKHealthStore
    ) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        return try await HealthKitAsyncQueries.optionalSum(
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
        guard let windowStart = calendar.date(byAdding: .hour, value: -6, to: todayStart) else { return nil }

        let samples = try await HealthKitAsyncQueries.categorySamples(
            .sleepAnalysis,
            start: windowStart,
            end: min(reference, calendar.date(byAdding: .hour, value: 12, to: todayStart) ?? reference),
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
        let total = CultivationSpiritFormulas.coveredSeconds(intervals.map { ($0.start, $0.end) })
        guard total > 0, let main = intervals.first else { return nil }
        let deep = CultivationSpiritFormulas.coveredSeconds(intervals.filter { $0.isDeep }.map { ($0.start, $0.end) })

        let onsetHour = calendar.component(.hour, from: main.start)
        let onsetMinute = calendar.component(.minute, from: main.start)
        // 凌晨 2:00 之后、正午之前入睡 → 熬夜之灾
        let sleptAfter2AM =
            (onsetHour > 2 && onsetHour < 12)
            || (onsetHour == 2 && onsetMinute > 0)

        return SleepSummary(
            totalHours: total / 3600.0,
            deepFraction: deep / total,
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
        let hours = Set(stands.compactMap { calendar.dateInterval(of: .hour, for: $0.startDate)?.start })
        return hours.count >= 2 && !stood
    }

    private struct RingResult {
        var any = false
        var move = false
        var known = false
    }

    private static func anyRingClosed(
        on day: Date,
        calendar: Calendar,
        healthStore: HKHealthStore
    ) async throws -> RingResult {
        if let summary = try await HealthKitAsyncQueries.activitySummary(for: day, calendar: calendar, healthStore: healthStore) {
            let move = summary.activeEnergyBurned.doubleValue(for: .kilocalorie())
            let moveGoal = summary.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie())
            let exercise = summary.appleExerciseTime.doubleValue(for: .minute())
            let exerciseGoal = summary.appleExerciseTimeGoal.doubleValue(for: .minute())
            let stand = summary.appleStandHours.doubleValue(for: .count())
            let standGoal = summary.appleStandHoursGoal.doubleValue(for: .count())
            let closed = moveGoal > 0 && move >= moveGoal
            let any = closed || (exerciseGoal > 0 && exercise >= exerciseGoal) || (standGoal > 0 && stand >= standGoal)
            return RingResult(any: any, move: closed, known: any || (moveGoal > 0 && exerciseGoal > 0 && standGoal > 0 && move + exercise + stand > 0))
        }
        return RingResult()
    }

    private static func hasOutdoorWorkout(since start: Date, healthStore: HKHealthStore) async throws -> Bool {
        let workouts = try await HealthKitAsyncQueries.workouts(since: start, healthStore: healthStore)
        for w in workouts {
            if let indoor = w.metadata?[HKMetadataKeyIndoorWorkout] as? Bool {
                if !indoor { return true }
            } else {
                // 无室内标记的步行/跑步/骑行视为户外倾向
                switch w.workoutActivityType {
                case .hiking:
                    return true
                default:
                    continue
                }
            }
        }
        return false
    }
}
