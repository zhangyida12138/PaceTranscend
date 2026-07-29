import Foundation
import HealthKit

/// HealthKit 异步查询封装（`HealthKitCultivationService` 与 `TribulationHealthEvaluator` 共用）。
public enum HealthKitAsyncQueries {
    public static let heartRateUnit = HKUnit.count().unitDivided(by: .minute())
    public static let last24Hours: TimeInterval = 86_400

    public static func cumulativeSum(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        start: Date,
        end: Date,
        healthStore: HKHealthStore
    ) async throws -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await cumulativeSum(type: type, unit: unit, predicate: predicate, healthStore: healthStore)
    }

    public static func cumulativeSum(
        type: HKQuantityType,
        unit: HKUnit,
        predicate: NSPredicate,
        healthStore: HKHealthStore
    ) async throws -> Double {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, stats, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            healthStore.execute(query)
        }
    }

    public static func latestQuantity(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        healthStore: HKHealthStore
    ) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: nil,
                limit: 1,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let sample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: sample.quantity.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    public static func categorySamples(
        _ identifier: HKCategoryTypeIdentifier,
        start: Date,
        end: Date,
        healthStore: HKHealthStore
    ) async throws -> [HKCategorySample] {
        guard let type = HKCategoryType.categoryType(forIdentifier: identifier) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, raw, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (raw as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    public static func quantitySamples(
        _ identifier: HKQuantityTypeIdentifier,
        start: Date,
        end: Date,
        healthStore: HKHealthStore
    ) async throws -> [HKQuantitySample] {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, raw, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (raw as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    public static func workouts(
        since start: Date,
        healthStore: HKHealthStore
    ) async throws -> [HKWorkout] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    public static func activitySummary(
        for day: Date,
        calendar: Calendar,
        healthStore: HKHealthStore
    ) async throws -> HKActivitySummary? {
        var startComponents = calendar.dateComponents([.year, .month, .day], from: day)
        startComponents.calendar = calendar
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        var endComponents = calendar.dateComponents([.year, .month, .day], from: nextDay)
        endComponents.calendar = calendar

        return try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicate(
                forActivitySummariesBetweenStart: startComponents,
                end: endComponents
            )
            let query = HKActivitySummaryQuery(predicate: predicate) { _, summaries, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: summaries?.first)
            }
            healthStore.execute(query)
        }
    }

    public static func sumSleepHours(
        from start: Date,
        to end: Date,
        healthStore: HKHealthStore
    ) async throws -> Double? {
        let samples = try await categorySamples(.sleepAnalysis, start: start, end: end, healthStore: healthStore)
        let asleep = SleepAnalysis.asleepSampleValues
        let total = samples
            .filter { asleep.contains($0.value) }
            .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
        return total > 0 ? total / 3600 : nil
    }

    public static func countStandHours(
        start: Date,
        end: Date,
        healthStore: HKHealthStore
    ) async throws -> Double {
        let samples = try await categorySamples(.appleStandHour, start: start, end: end, healthStore: healthStore)
        return Double(samples.filter { $0.value == HKCategoryValueAppleStandHour.stood.rawValue }.count)
    }
}

// MARK: - 睡眠样本值集合

public enum SleepAnalysis {
    /// 入睡阶段样本值（不含已弃用的 `.asleep`）。
    public static let asleepSampleValues: Set<Int> = [
        HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
        HKCategoryValueSleepAnalysis.asleepCore.rawValue,
        HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
        HKCategoryValueSleepAnalysis.asleepREM.rawValue
    ]
}
