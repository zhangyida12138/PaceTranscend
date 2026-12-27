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
        try await optionalSum(type: type, unit: unit, predicate: predicate, healthStore: healthStore) ?? 0
    }

    static func optionalSum(
        type: HKQuantityType, unit: HKUnit, predicate: NSPredicate, healthStore: HKHealthStore
    ) async throws -> Double? {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, stats, error in
                if let hkError = error as? HKError, hkError.code == .errorNoData {
                    continuation.resume(returning: nil)
                    return
                }
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit))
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
        let endComponents = startComponents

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
        let total = CultivationSpiritFormulas.coveredSeconds(samples.compactMap { sample in
            guard asleep.contains(sample.value) else { return nil }
            return (max(start, sample.startDate), min(end, sample.endDate))
        })
        return total > 0 ? total / 3600 : nil
    }

    public static func countStandHours(
        start: Date,
        end: Date,
        healthStore: HKHealthStore
    ) async throws -> Double {
        let samples = try await categorySamples(.appleStandHour, start: start, end: end, healthStore: healthStore)
        let hours = samples.filter { $0.value == HKCategoryValueAppleStandHour.stood.rawValue }
            .compactMap { Calendar.current.dateInterval(of: .hour, for: $0.startDate)?.start }
        return Double(Set(hours).count)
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

extension HealthKitAsyncQueries {
    /// 仅在用户查看趋势时读取一个指标。保留缺失日期，不用零补齐。
    static func practiceDays(_ metric: PracticeMetric, store: HKHealthStore, period: PracticePeriod) async throws -> [PracticeDay] {
        try await practiceDays(metric, store: store, dates: period.dates, end: period.end)
    }

    static func practiceDays(_ metric: PracticeMetric, store: HKHealthStore, dates: [Date], end: Date) async throws -> [PracticeDay] {
        guard let start = dates.first else { return [] }
        let kind: HKQuantityTypeIdentifier
        let unit: HKUnit
        switch metric {
        case .steps: kind = .stepCount; unit = .count()
        case .exercise: kind = .appleExerciseTime; unit = .minute()
        case .energy: kind = .activeEnergyBurned; unit = .kilocalorie()
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(kind), predicate: predicate),
            options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(day: 1)
        )
        let result = try await query.result(for: store)
        return dates.map { date in
            let quantity = result.statistics(for: date)?.sumQuantity()
            return PracticeDay(date: date, value: quantity.map { Int($0.doubleValue(for: unit)) })
        }
    }
}
