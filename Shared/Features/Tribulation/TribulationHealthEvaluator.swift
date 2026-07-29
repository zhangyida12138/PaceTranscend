import Foundation
import HealthKit

/// 依据 HealthKit 自动判定雷劫是否圆满（难度随 `TribulationChallenge.tier` 递增）。
public enum TribulationHealthEvaluator {
    public static let tribulationTimeoutDays = 14
    private static let secondsPerDay: TimeInterval = 86_400

    public static func evaluate(
        breakingFromMajor major: Int,
        tribulationStartedAt: Date?,
        healthStore: HKHealthStore = HKHealthStore(),
        calendar: Calendar = .current
    ) async throws -> TribulationEvaluation {
        guard let challenge = TribulationChallenge.whenBreakingFrom(major: major) else {
            return .empty
        }

        let core = try await evaluate(strategy: challenge.evaluationStrategy, challenge: challenge, healthStore: healthStore, calendar: calendar)

        let hrv = try? await HealthKitAsyncQueries.latestQuantity(
            .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            healthStore: healthStore
        )
        let hrvBaseline = await MainActor.run { CultivationLocalStore.shared.currentHRVBaseline }
        let hrvFactor = CultivationSpiritFormulas.hrvTribulationProgressFactor(
            today: hrv,
            baseline: hrvBaseline
        )
        let boostedProgress = min(1, core.progress * hrvFactor)
        let fulfilled = core.isFulfilled || boostedProgress >= 1
        var lines = core.detailLines
        if hrvFactor > 1 {
            lines.append(String(format: "心神安定（HRV）加成 ×%.2f", hrvFactor))
        }

        return TribulationEvaluation(
            challenge: core.challenge,
            isFulfilled: fulfilled,
            progress: boostedProgress,
            detailLines: lines,
            didTimeOut: isTimedOut(startedAt: tribulationStartedAt, fulfilled: fulfilled)
        )
    }

    private static func isTimedOut(startedAt: Date?, fulfilled: Bool) -> Bool {
        guard let started = startedAt, !fulfilled else { return false }
        return Date().timeIntervalSince(started) > Double(tribulationTimeoutDays) * secondsPerDay
    }

    private static func evaluate(
        strategy: TribulationChallenge.EvaluationStrategy,
        challenge: TribulationChallenge,
        healthStore: HKHealthStore,
        calendar: Calendar
    ) async throws -> TribulationEvaluation {
        switch strategy {
        case let .consecutiveRings(days, thresholds, sleepHours):
            return try await evaluateConsecutiveRingDays(
                challenge: challenge,
                requiredDays: days,
                thresholds: thresholds,
                requireSleepHours: sleepHours,
                healthStore: healthStore,
                calendar: calendar
            )
        case let .distanceOrWorkoutEnergy(km, kcal):
            return try await evaluateDistanceOrWorkoutEnergy(challenge: challenge, km: km, kcal: kcal, healthStore: healthStore)
        case let .heartRateZone(minutes):
            return try await evaluateHeartRateZoneMinutes(challenge: challenge, requiredMinutes: minutes, healthStore: healthStore)
        case let .zoneOrDistance(zoneMinutes, km):
            return try await evaluateZoneOrDistance(challenge: challenge, zoneMinutes: zoneMinutes, km: km, healthStore: healthStore)
        case .ascension:
            return try await evaluateAscensionTribulation(challenge: challenge, healthStore: healthStore, calendar: calendar)
        }
    }

    // MARK: - 三环连续日

    private struct DayStatus: Sendable {
        var moveKcal: Double
        var exerciseMinutes: Double
        var standHours: Double
        var ringsClosed: Bool
        var sleepOK: Bool
    }

    private static func evaluateConsecutiveRingDays(
        challenge: TribulationChallenge,
        requiredDays: Int,
        thresholds: TribulationChallenge.RingThresholds,
        requireSleepHours: Double?,
        healthStore: HKHealthStore,
        calendar: Calendar
    ) async throws -> TribulationEvaluation {
        let dayStatuses = try await fetchRecentDayStatuses(
            dayCount: requiredDays + 2,
            thresholds: thresholds,
            requireSleepHours: requireSleepHours,
            healthStore: healthStore,
            calendar: calendar
        )

        let streak = longestTrailingStreak(dayStatuses) { $0.ringsClosed && $0.sleepOK }
        var lines = ["连续达标：\(streak) / \(requiredDays) 天"]
        if let last = dayStatuses.last {
            lines.append("今日活动 \(Int(last.moveKcal)) 千卡 · 锻炼 \(Int(last.exerciseMinutes)) 分")
        }
        if let req = requireSleepHours {
            lines.append("睡眠要求：≥ \(Int(req)) 小时/夜")
        }

        return TribulationEvaluation(
            challenge: challenge,
            isFulfilled: streak >= requiredDays,
            progress: min(1, Double(streak) / Double(requiredDays)),
            detailLines: lines,
            didTimeOut: false
        )
    }

    private static func fetchRecentDayStatuses(
        dayCount: Int,
        thresholds: TribulationChallenge.RingThresholds,
        requireSleepHours: Double?,
        healthStore: HKHealthStore,
        calendar: Calendar
    ) async throws -> [DayStatus] {
        let today = calendar.startOfDay(for: Date())
        var results: [DayStatus] = []
        for offset in (0..<dayCount).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let next = calendar.date(byAdding: .day, value: 1, to: day)!
            let summary = try await HealthKitAsyncQueries.activitySummary(for: day, calendar: calendar, healthStore: healthStore)
            let sleep = try await fetchSleepHours(onNightBefore: day, calendar: calendar, healthStore: healthStore)

            let move: Double
            let exercise: Double
            let stand: Double
            if let summary {
                move = summary.activeEnergyBurned.doubleValue(for: .kilocalorie())
                exercise = summary.appleExerciseTime.doubleValue(for: .minute())
                stand = summary.appleStandHours.doubleValue(for: .count())
            } else {
                move = try await HealthKitAsyncQueries.cumulativeSum(.activeEnergyBurned, unit: .kilocalorie(), start: day, end: next, healthStore: healthStore)
                exercise = try await HealthKitAsyncQueries.cumulativeSum(.appleExerciseTime, unit: .minute(), start: day, end: next, healthStore: healthStore)
                stand = try await HealthKitAsyncQueries.countStandHours(start: day, end: next, healthStore: healthStore)
            }

            let ringsFromSummary = summary.map { ringsClosedFromActivitySummary($0) } ?? false
            let ringsClosed = ringsFromSummary || (
                move >= thresholds.moveKcal
                    && exercise >= thresholds.exerciseMinutes
                    && stand >= thresholds.standHours
            )
            let sleepOK: Bool
            if let req = requireSleepHours, let sleep {
                sleepOK = sleep >= req
            } else {
                sleepOK = true
            }

            results.append(DayStatus(
                moveKcal: move,
                exerciseMinutes: exercise,
                standHours: stand,
                ringsClosed: ringsClosed,
                sleepOK: sleepOK
            ))
        }
        return results
    }

    private static func ringsClosedFromActivitySummary(_ summary: HKActivitySummary) -> Bool {
        let moveGoal = summary.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie())
        guard moveGoal > 0 else { return false }
        return summary.activeEnergyBurned.doubleValue(for: .kilocalorie()) >= moveGoal
            && summary.appleExerciseTime.doubleValue(for: .minute()) >= summary.appleExerciseTimeGoal.doubleValue(for: .minute())
            && summary.appleStandHours.doubleValue(for: .count()) >= summary.appleStandHoursGoal.doubleValue(for: .count())
    }

    private static func fetchSleepHours(
        onNightBefore day: Date,
        calendar: Calendar,
        healthStore: HKHealthStore
    ) async throws -> Double? {
        let windowStart = calendar.date(byAdding: .hour, value: -30, to: day)!
        let windowEnd = calendar.date(byAdding: .hour, value: 6, to: day)!
        return try await HealthKitAsyncQueries.sumSleepHours(from: windowStart, to: windowEnd, healthStore: healthStore)
    }

    // MARK: - 金丹 / 元神 / 飞升

    private static func evaluateDistanceOrWorkoutEnergy(
        challenge: TribulationChallenge,
        km: Double,
        kcal: Double,
        healthStore: HKHealthStore
    ) async throws -> TribulationEvaluation {
        let start = Date().addingTimeInterval(-HealthKitAsyncQueries.last24Hours)
        let distanceKm = try await sumWorkoutDistanceKm(since: start, healthStore: healthStore)
        let maxWorkoutKcal = try await maxWorkoutActiveEnergy(since: start, healthStore: healthStore)
        let progress = max(min(1, distanceKm / km), min(1, maxWorkoutKcal / kcal))

        return TribulationEvaluation(
            challenge: challenge,
            isFulfilled: distanceKm >= km || maxWorkoutKcal >= kcal,
            progress: progress,
            detailLines: [
                String(format: "24h 里程：%.1f / %.0f 公里", distanceKm, km),
                String(format: "单次锻炼峰值：%.0f / %.0f 千卡", maxWorkoutKcal, kcal)
            ],
            didTimeOut: false
        )
    }

    private static func evaluateHeartRateZoneMinutes(
        challenge: TribulationChallenge,
        requiredMinutes: Double,
        healthStore: HKHealthStore
    ) async throws -> TribulationEvaluation {
        let minutes = try await sumZone2MinutesInLast24h(healthStore: healthStore)
        return TribulationEvaluation(
            challenge: challenge,
            isFulfilled: minutes >= requiredMinutes,
            progress: min(1, minutes / requiredMinutes),
            detailLines: [String(format: "二区以上：%.0f / %.0f 分钟", minutes, requiredMinutes)],
            didTimeOut: false
        )
    }

    private static func evaluateZoneOrDistance(
        challenge: TribulationChallenge,
        zoneMinutes: Double,
        km: Double,
        healthStore: HKHealthStore
    ) async throws -> TribulationEvaluation {
        let minutes = try await sumZone2MinutesInLast24h(healthStore: healthStore)
        let start = Date().addingTimeInterval(-HealthKitAsyncQueries.last24Hours)
        let distanceKm = try await sumWorkoutDistanceKm(since: start, healthStore: healthStore)
        let progress = max(min(1, minutes / zoneMinutes), min(1, distanceKm / km))

        return TribulationEvaluation(
            challenge: challenge,
            isFulfilled: minutes >= zoneMinutes || distanceKm >= km,
            progress: progress,
            detailLines: [
                String(format: "二区：%.0f / %.0f 分钟", minutes, zoneMinutes),
                String(format: "里程：%.1f / %.0f 公里", distanceKm, km)
            ],
            didTimeOut: false
        )
    }

    private static func evaluateAscensionTribulation(
        challenge: TribulationChallenge,
        healthStore: HKHealthStore,
        calendar: Calendar
    ) async throws -> TribulationEvaluation {
        let ringEval = try await evaluateConsecutiveRingDays(
            challenge: challenge,
            requiredDays: 7,
            thresholds: .tier6,
            requireSleepHours: nil,
            healthStore: healthStore,
            calendar: calendar
        )
        let minutes = try await sumZone2MinutesInLast24h(healthStore: healthStore)
        let start = Date().addingTimeInterval(-HealthKitAsyncQueries.last24Hours)
        let distanceKm = try await sumWorkoutDistanceKm(since: start, healthStore: healthStore)
        let burstFulfilled = minutes >= 90 || distanceKm >= 8
        let burstProgress = max(min(1, minutes / 90), min(1, distanceKm / 8))
        let progress = min(1, ringEval.progress * 0.55 + (burstFulfilled ? 1 : burstProgress) * 0.45)

        var lines = ringEval.detailLines
        lines.append(String(format: "24h 冲刺：%.1f km 或 二区 %.0f/90 分", distanceKm, minutes))

        return TribulationEvaluation(
            challenge: challenge,
            isFulfilled: ringEval.isFulfilled && burstFulfilled,
            progress: progress,
            detailLines: lines,
            didTimeOut: false
        )
    }

    // MARK: - Workout / 心率

    private static func sumWorkoutDistanceKm(since start: Date, healthStore: HKHealthStore) async throws -> Double {
        let workouts = try await HealthKitAsyncQueries.workouts(since: start, healthStore: healthStore)
        let meters = workouts.compactMap { $0.totalDistance?.doubleValue(for: .meter()) }.reduce(0, +)
        if meters > 0 { return meters / 1000 }
        return try await HealthKitAsyncQueries.cumulativeSum(
            .distanceWalkingRunning,
            unit: .meter(),
            start: start,
            end: Date(),
            healthStore: healthStore
        ) / 1000
    }

    private static func maxWorkoutActiveEnergy(since start: Date, healthStore: HKHealthStore) async throws -> Double {
        let workouts = try await HealthKitAsyncQueries.workouts(since: start, healthStore: healthStore)
        return workouts.map { $0.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0 }.max() ?? 0
    }

    private static func sumZone2MinutesInLast24h(healthStore: HKHealthStore) async throws -> Double {
        let resting = try await HealthKitAsyncQueries.latestQuantity(
            .restingHeartRate,
            unit: HealthKitAsyncQueries.heartRateUnit,
            healthStore: healthStore
        ) ?? 60
        let zone2Lower = resting + (220 - 35 - resting) * 0.6
        let start = Date().addingTimeInterval(-HealthKitAsyncQueries.last24Hours)
        let workouts = try await HealthKitAsyncQueries.workouts(since: start, healthStore: healthStore)
        var totalMinutes: Double = 0
        for workout in workouts {
            let samples = try await HealthKitAsyncQueries.quantitySamples(
                .heartRate,
                start: workout.startDate,
                end: workout.endDate,
                healthStore: healthStore
            )
            for sample in samples {
                let bpm = sample.quantity.doubleValue(for: HealthKitAsyncQueries.heartRateUnit)
                if bpm >= zone2Lower {
                    totalMinutes += sample.endDate.timeIntervalSince(sample.startDate) / 60
                }
            }
        }
        return totalMinutes
    }

    private static func longestTrailingStreak<T>(_ items: [T], predicate: (T) -> Bool) -> Int {
        var streak = 0
        for item in items.reversed() {
            if predicate(item) {
                streak += 1
            } else {
                break
            }
        }
        return streak
    }
}
