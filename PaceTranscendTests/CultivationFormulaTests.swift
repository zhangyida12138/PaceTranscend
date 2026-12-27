import XCTest
#if SWIFT_PACKAGE
@testable import CultivationCore
#endif

final class CultivationSpiritFormulasTests: XCTestCase {
    func testRawActiveSpiritFromKcalStepsExercise() {
        let inputs = ActiveSpiritInputs(activeKcal: 100, exerciseMinutes: 10, steps: 1000)
        // 100 + 50 + 20
        XCTAssertEqual(CultivationSpiritFormulas.rawActiveSpirit(from: inputs), 170, accuracy: 0.001)
    }

    func testActivitySourcesIncludeFractionalReadings() {
        let inputs = ActiveSpiritInputs(activeKcal: 10.5, exerciseMinutes: 1.5, steps: 2999)
        let sources = ActivitySpiritBreakdown(inputs)
        XCTAssertEqual(sources.energy, 10.5)
        XCTAssertEqual(sources.exercise, 7.5)
        XCTAssertEqual(sources.walking, 40)
        XCTAssertEqual(sources.total, 58)
        XCTAssertEqual(sources.total, CultivationSpiritFormulas.rawActiveSpirit(from: inputs))
    }

    func testNextStepMilestone() {
        for (steps, remaining) in [(0, 1000), (999, 1), (1000, 1000), (1001, 999), (12999, 1)] {
            XCTAssertEqual(ActivitySpiritBreakdown.stepsRemaining(steps), remaining)
        }
    }

    func testStepsFloorPerThousand() {
        let inputs = ActiveSpiritInputs(activeKcal: 0, exerciseMinutes: 0, steps: 1999)
        XCTAssertEqual(CultivationSpiritFormulas.rawActiveSpirit(from: inputs), 20, accuracy: 0.001)
    }

    func testDailyBaseSpiritScalesWithMajor() {
        let m1 = CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 1, minorLevel: 1)
        let need1 = CultivationCurve.expRequired(major: 1, minor: 1)
        XCTAssertEqual(m1, 100 + need1 * 0.01, accuracy: 0.001)

        let m5 = CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 5, minorLevel: 1)
        XCTAssertGreaterThan(m5, 500)

        let m12 = CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 12, minorLevel: 4)
        XCTAssertGreaterThan(m12, 1200)

        XCTAssertEqual(
            CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 99),
            CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: CultivationCurve.maxMajor)
        )
    }

    func testAdventureRewardScalesWithNeed() {
        let early = CultivationSpiritFormulas.adventureRewardSpirit(majorLevel: 1, minorLevel: 1)
        XCTAssertEqual(early, CultivationRetentionRules.adventureRewardFloor, accuracy: 0.001)

        let late = CultivationSpiritFormulas.adventureRewardSpirit(majorLevel: 8, minorLevel: 4)
        let need = CultivationCurve.expRequired(major: 8, minor: 4)
        XCTAssertEqual(late, need * 0.10, accuracy: 0.001)
        XCTAssertGreaterThan(late, 80)
    }

    func testSleepMultiplierBracketsAreExclusive() {
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: nil), 1.0)
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: 5.9), 0.5)
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: 6.5), 1.0)
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: 7), 1.2)
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: 9), 1.2)
        XCTAssertEqual(CultivationSpiritFormulas.sleepMultiplier(hours: 9.5), 1.0)
    }

    func testRestingHeartRateBonus() {
        XCTAssertEqual(CultivationSpiritFormulas.restingHeartRateBonus(today: 60, baseline: 65), 1.1)
        XCTAssertEqual(CultivationSpiritFormulas.restingHeartRateBonus(today: 70, baseline: 65), 1.0)
        XCTAssertEqual(CultivationSpiritFormulas.restingHeartRateBonus(today: nil, baseline: 65), 1.0)
    }

    func testCombinedMultiplierMultipliesSleepAndRHR() {
        let m = CultivationSpiritFormulas.combinedMultiplier(sleepHours: 8, todayRHR: 58, rhrBaseline: 62)
        XCTAssertEqual(m, 1.2 * 1.1, accuracy: 0.001)
    }

    func testConstitutionMultiplierClamped() {
        let high = CultivationSpiritFormulas.constitutionMultiplier(
            todayRHR: 40, rhrBaseline: 80,
            todayHRV: 100, hrvBaseline: 40
        )
        XCTAssertEqual(high, 2.0, accuracy: 0.001)
        let base = CultivationSpiritFormulas.constitutionMultiplier(
            todayRHR: nil, rhrBaseline: nil,
            todayHRV: nil, hrvBaseline: nil
        )
        XCTAssertEqual(base, 1.0, accuracy: 0.001)
    }

    func testOutdoorBlessing() {
        XCTAssertEqual(CultivationSpiritFormulas.outdoorBlessingMultiplier(hasOutdoorWorkout: true), 2.0)
        XCTAssertEqual(CultivationSpiritFormulas.outdoorBlessingMultiplier(hasOutdoorWorkout: false), 1.0)
    }

    func testVO2ImprovementSpirit() {
        XCTAssertEqual(CultivationSpiritFormulas.vo2ImprovementSpirit(current: nil, creditedPeak: 40), 0)
        XCTAssertEqual(CultivationSpiritFormulas.vo2ImprovementSpirit(current: 41, creditedPeak: 0), 0)
        XCTAssertEqual(CultivationSpiritFormulas.vo2ImprovementSpirit(current: 40, creditedPeak: 40), 0)
        XCTAssertEqual(CultivationSpiritFormulas.vo2ImprovementSpirit(current: 40.04, creditedPeak: 40), 0)
        XCTAssertEqual(
            CultivationSpiritFormulas.vo2ImprovementSpirit(current: 41.0, creditedPeak: 40),
            150,
            accuracy: 0.001
        )
        XCTAssertEqual(CultivationSpiritFormulas.vo2FirstSightSpirit, 80, accuracy: 0.001)
    }

    func testNascentSoulVO2Multiplier() {
        XCTAssertEqual(CultivationSpiritFormulas.nascentSoulVO2Multiplier(majorLevel: 5, hasVO2Reading: true), 1.0)
        XCTAssertEqual(CultivationSpiritFormulas.nascentSoulVO2Multiplier(majorLevel: 6, hasVO2Reading: false), 1.0)
        XCTAssertEqual(CultivationSpiritFormulas.nascentSoulVO2Multiplier(majorLevel: 6, hasVO2Reading: true), 1.25)
    }
}

final class CultivationCurveTests: XCTestCase {
    func testExpFormulaMatchesSoftenedCurve() {
        let base = CultivationCurve.base
        // Base × Major² × (1 + 0.12×Major) × (Minor × 1.2)
        XCTAssertEqual(
            CultivationCurve.expRequired(major: 1, minor: 1),
            base * 1 * 1 * (1 + 0.12) * 1.2,
            accuracy: 0.001
        )
        XCTAssertEqual(
            CultivationCurve.expRequired(major: 2, minor: 3),
            base * 4 * (1 + 0.24) * 3.6,
            accuracy: 0.001
        )
    }

    func testMajorMinorClamped() {
        XCTAssertEqual(CultivationCurve.expRequired(major: 0, minor: 0), CultivationCurve.expRequired(major: 1, minor: 1))
        XCTAssertEqual(
            CultivationCurve.expRequired(major: 99, minor: 99),
            CultivationCurve.expRequired(major: CultivationCurve.maxMajor, minor: CultivationCurve.maxMinor)
        )
    }

    func testHigherMajorCostsMore() {
        XCTAssertGreaterThan(
            CultivationCurve.expRequired(major: 3, minor: 4),
            CultivationCurve.expRequired(major: 2, minor: 4)
        )
        XCTAssertGreaterThan(
            CultivationCurve.expRequired(major: 12, minor: 1),
            CultivationCurve.expRequired(major: 9, minor: 1)
        )
    }

    func testSoftenedCurveIsEasierThanOldCubicAtMidGame() {
        // 旧立方 Base=100 时 major5/minor4 = 60000；新曲线应明显更低。
        let midPeak = CultivationCurve.expRequired(major: 5, minor: 4)
        XCTAssertLessThan(midPeak, 25_000)
        XCTAssertGreaterThan(midPeak, 5_000)
    }

    func testMaxMajorIsTwelve() {
        XCTAssertEqual(CultivationCurve.maxMajor, 12)
        XCTAssertEqual(MajorRealm.allCases.count, 12)
        XCTAssertNotNil(TribulationChallenge.whenBreakingFrom(major: 11))
        XCTAssertNil(TribulationChallenge.whenBreakingFrom(major: 12))
    }
}

final class CultivationTribulationRulesTests: XCTestCase {
    func testFailureRemovesTenPercent() {
        XCTAssertEqual(CultivationTribulationRules.experienceAfterFailure(100), 90, accuracy: 0.001)
        XCTAssertEqual(CultivationTribulationRules.experienceAfterFailure(0), 0, accuracy: 0.001)
    }

    func testLockoutIsThreeDays() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let until = CultivationTribulationRules.lockoutUntil(from: start)!
        let days = Calendar.current.dateComponents([.day], from: start, to: until).day
        XCTAssertEqual(days, 3)
    }

    func testTimeoutAfterFourteenDays() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let day13 = start.addingTimeInterval(13 * 86_400)
        let day15 = start.addingTimeInterval(15 * 86_400)
        XCTAssertFalse(CultivationTribulationRules.isTimedOut(startedAt: start, now: day13, fulfilled: false))
        XCTAssertTrue(CultivationTribulationRules.isTimedOut(startedAt: start, now: day15, fulfilled: false))
        XCTAssertFalse(CultivationTribulationRules.isTimedOut(startedAt: start, now: day15, fulfilled: true))
    }

    func testTimeoutAndFailureConstants() {
        XCTAssertEqual(CultivationTribulationRules.timeoutDays, 14)
        XCTAssertEqual(CultivationTribulationRules.lockoutDays, 3)
        XCTAssertEqual(CultivationTribulationRules.failureExperienceFactor, 0.9, accuracy: 0.001)
    }
}

final class CultivationRetentionRulesTests: XCTestCase {
    func testBreakCultivationIsSofterThanBefore() {
        XCTAssertEqual(CultivationRetentionRules.breakCultivationWarningDays, 4)
        XCTAssertEqual(CultivationRetentionRules.breakCultivationDemotionDays, 5)
        XCTAssertGreaterThan(
            CultivationRetentionRules.breakCultivationDemotionDays,
            CultivationRetentionRules.breakCultivationWarningDays
        )
    }

    func testStreakMilestonesAreOrdered() {
        let days = CultivationRetentionRules.streakMilestones.map(\.days)
        XCTAssertEqual(days, [3, 7, 14, 30])
    }

    func testAwaitingDailyBaseIsHalf() {
        XCTAssertEqual(CultivationRetentionRules.dailyBaseWhileAwaitingFactor, 0.5, accuracy: 0.001)
    }
}

final class CultivationDayBoundaryTests: XCTestCase {
    func testDayKeyFormatStable() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let key = CultivationPersistence.dayKey(for: date)
        XCTAssertEqual(key.count, 10)
        XCTAssertTrue(key.contains("-"))
    }

    func testDayKeyChangesAcrossCalendarDays() {
        // 选用正午附近时间戳，降低跨时区落在日界边缘的概率
        let noon = Date(timeIntervalSince1970: 1_704_110_400) // ~2024-01-01 12:00 UTC-ish
        let nextNoon = noon.addingTimeInterval(86_400)
        let k1 = CultivationPersistence.dayKey(for: noon)
        let k2 = CultivationPersistence.dayKey(for: nextNoon)
        XCTAssertNotEqual(k1, k2)
    }

    /// 日界重置由 Store.rollSyncDayIfNeeded 负责，此处锁定日修公式不漂移。
    func testDailyBaseDoesNotDoubleForSameMajor() {
        let once = CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 3, minorLevel: 2)
        XCTAssertEqual(once, CultivationSpiritFormulas.dailyBaseSpirit(majorLevel: 3, minorLevel: 2), accuracy: 0.001)
        XCTAssertGreaterThan(once, 300)
    }
}

final class ActivitySettlementTests: XCTestCase {
    func testPartialThousandsAccumulate() {
        var credited = ActiveSpiritInputs(activeKcal: 0, exerciseMinutes: 0, steps: 0)
        for (steps, expected) in [(600, 0), (1000, 20), (1999, 0), (3000, 40), (3000, 0)] {
            let sample = ActiveSpiritInputs(activeKcal: 0, exerciseMinutes: 0, steps: Double(steps))
            XCTAssertEqual(CultivationSpiritFormulas.settleActivity(sample, credited: &credited), Double(expected))
        }
    }

    func testTemporaryRollbackDoesNotRecreditRetreat() {
        var credited = ActiveSpiritInputs(activeKcal: 100, exerciseMinutes: 14, steps: 1500)
        let stale = ActiveSpiritInputs(activeKcal: 50, exerciseMinutes: 10, steps: 900)
        XCTAssertEqual(CultivationSpiritFormulas.settleActivity(stale, credited: &credited), 0)
        let fresh = ActiveSpiritInputs(activeKcal: 110, exerciseMinutes: 15, steps: 2000)
        XCTAssertEqual(CultivationSpiritFormulas.settleActivity(fresh, credited: &credited), 35)
        XCTAssertEqual(credited, fresh)
    }

    func testSyncFrequencyDoesNotChangeRawReward() {
        for interval in [1, 7, 53, 120] {
            var credited = ActiveSpiritInputs(activeKcal: 0, exerciseMinutes: 0, steps: 0)
            var total = 0.0
            for i in stride(from: 0, to: 120, by: interval) {
                let t = Double(min(i + interval, 120))
                let sample = ActiveSpiritInputs(activeKcal: t * 2, exerciseMinutes: t / 3, steps: t * 97)
                total += CultivationSpiritFormulas.settleActivity(sample, credited: &credited)
            }
            XCTAssertEqual(total, 660, accuracy: 0.001)
        }
    }
}

final class SampleCoverageTests: XCTestCase {
    private func date(_ seconds: Double) -> Date { Date(timeIntervalSince1970: seconds) }

    func testOverlappingSourcesAndDuplicates() {
        XCTAssertEqual(CultivationSpiritFormulas.coveredSeconds([
            (date(5), date(15)), (date(0), date(10)), (date(5), date(15))
        ]), 15)
    }

    func testGapsAndInvalidSamples() {
        XCTAssertEqual(CultivationSpiritFormulas.coveredSeconds([
            (date(0), date(3)), (date(5), date(7)), (date(8), date(6))
        ]), 5)
    }

    func testEmptyCoverage() {
        XCTAssertEqual(CultivationSpiritFormulas.coveredSeconds([]), 0)
    }
}

final class PracticeProgressTests: XCTestCase {
    func testSleepOnlyDoesNotInventZeroActivity() {
        let metrics = CultivationDayMetrics(lastNightSleepHours: 8)
        XCTAssertTrue(metrics.hasReadings)
        for metric in PracticeMetric.allCases {
            XCTAssertNil(metric.reading(metrics))
        }
        XCTAssertEqual(metrics.steps, 0)
    }

    func testPartialActivityDistinguishesZeroAndMissing() {
        let zero = CultivationDayMetrics(steps: 0)
        XCTAssertTrue(zero.hasDisplayReadings)
        XCTAssertFalse(zero.hasReadings)
        XCTAssertFalse(CultivationDayMetrics().hasDisplayReadings)
        var metrics = CultivationDayMetrics(activeKcal: 31.6, exerciseMinutes: 0)
        XCTAssertEqual(PracticeMetric.energy.reading(metrics), 31)
        XCTAssertEqual(PracticeMetric.exercise.reading(metrics), 0)
        XCTAssertNil(PracticeMetric.steps.reading(metrics))
        metrics.steps = 0
        XCTAssertEqual(PracticeMetric.steps.reading(metrics), 0)
    }

    func testHistoryPagesAcrossBothClockChangesAndNewYear() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let now = try XCTUnwrap(cal.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 11)))
        var end = now
        var dates = Set<Date>()
        for offset in 0...PracticePeriod.maxOffset {
            let page = PracticePeriod(now: now, weeksAgo: offset, calendar: cal)
            XCTAssertEqual(page.end, end)
            XCTAssertEqual(page.dates.count, 7)
            for date in page.dates {
                XCTAssertEqual(cal.startOfDay(for: date), date)
                XCTAssertTrue(dates.insert(date).inserted)
            }
            end = try XCTUnwrap(page.dates.first)
        }
        XCTAssertEqual(dates.count, 364)
        XCTAssertEqual(cal.dateComponents([.day], from: end, to: cal.startOfDay(for: now)).day, 363)
    }

    func testDailyTargetsUseMatchingReadings() {
        let metrics = CultivationDayMetrics(activeKcal: 210.5, exerciseMinutes: 29.9, steps: 4130)
        XCTAssertEqual(PracticeMetric.steps.reading(metrics), 4130)
        XCTAssertEqual(PracticeMetric.exercise.reading(metrics), 29)
        XCTAssertEqual(PracticeMetric.energy.reading(metrics), 210)
    }

    func testMissingDaysAreExcludedAndZeroIsIncluded() {
        let values: [Int?] = [nil, 0, 3000, 6000]
        let days = values.enumerated().map { index, value in
            PracticeDay(date: Date(timeIntervalSince1970: Double(index) * 86400), value: value)
        }
        let summary = PracticeDay.summary(days, goal: 3000)
        XCTAssertEqual(summary.average, 3000)
        XCTAssertEqual(summary.reached, 2)
        XCTAssertEqual(summary.count, 3)
    }

    func testWeekCrossesCalendarYear() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 16))!
        let dates = PracticeDay.lastWeek(ending: today, calendar: calendar)
        XCTAssertEqual(dates.map { calendar.component(.day, from: $0) }, [27, 28, 29, 30, 31, 1, 2])
    }

    func testEmptyWeek() {
        let summary = PracticeDay.summary([], goal: 100)
        XCTAssertEqual(summary.count, 0)
        XCTAssertEqual(summary.average, 0)
        XCTAssertEqual(summary.reached, 0)
    }
}

final class RetreatProgressTests: XCTestCase {
    func testGoalOnlySignalsOnceAcrossPauseAndResume() {
        var progress = RetreatProgress(targetMinutes: 5)
        XCTAssertFalse(progress.updateGoal(elapsed: 299.9))
        XCTAssertTrue(progress.updateGoal(elapsed: 300))
        XCTAssertFalse(progress.updateGoal(elapsed: 300))
        XCTAssertFalse(progress.updateGoal(elapsed: 310))
        XCTAssertTrue(progress.reached)
    }

    func testOpenAndInvalidGoalsRemainSilent() {
        for minutes in [0, -1, Int.max] {
            var progress = RetreatProgress(targetMinutes: minutes)
            XCTAssertFalse(progress.updateGoal(elapsed: 7200))
            XCTAssertFalse(progress.reached)
        }
    }

    func testPauseAndSavedWorkoutOnlyCreditRemainder() throws {
        var progress = RetreatProgress()
        XCTAssertNil(progress.takeDelta(elapsed: 10, energy: 3, flush: false))
        let pause = try XCTUnwrap(progress.takeDelta(elapsed: 12, energy: 4, flush: true))
        XCTAssertEqual(pause.minutes, 0.2, accuracy: 0.001)
        XCTAssertEqual(pause.kcal, 4)
        XCTAssertNil(progress.takeDelta(elapsed: 12, energy: 4, flush: true))
        let live = try XCTUnwrap(progress.takeDelta(elapsed: 27, energy: 9, flush: false))
        XCTAssertEqual(live.minutes, 0.25)
        XCTAssertEqual(live.kcal, 5)
        let saved = try XCTUnwrap(progress.takeDelta(elapsed: 27, energy: 9.5, flush: true))
        XCTAssertEqual(saved.kcal, 0.5)
        XCTAssertEqual(saved.minutes, 0)
        XCTAssertNil(progress.takeDelta(elapsed: 27, energy: 9.5, flush: true))
    }

    func testReversedOrInvalidSamplesNeverLowerCredit() throws {
        var progress = RetreatProgress()
        _ = progress.takeDelta(elapsed: 30, energy: 20, flush: false)
        XCTAssertNil(progress.takeDelta(elapsed: 10, energy: 5, flush: true))
        XCTAssertNil(progress.takeDelta(elapsed: .infinity, energy: 55, flush: true))
        let delta = try XCTUnwrap(progress.takeDelta(elapsed: 36, energy: 21, flush: true))
        XCTAssertEqual(delta.minutes, 0.1, accuracy: 0.001)
        XCTAssertEqual(delta.kcal, 1)
    }
}

final class MountainJourneyTests: XCTestCase {
    func testLeapMonthStopsAtNextMidnight() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let march = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 3, day: 1)))
        let feb = JourneyMonth(now: march, monthsAgo: 1, timeZone: zone)
        XCTAssertEqual(feb.dates.count, 29)
        XCTAssertEqual(feb.leadingBlanks, 3)
        XCTAssertEqual(feb.end, march)
        XCTAssertEqual(JourneyMonth(now: march, monthsAgo: 0, timeZone: zone).dates, [march])
    }

    func testRouteThresholdsAndCompletion() {
        for (index, stop) in JourneyStop.route.enumerated() {
            let before = MountainJourney(days: [.init(date: Date(), value: stop.steps - 1)])
            XCTAssertEqual(before.next, stop)
            XCTAssertLessThan(before.fraction, 1)
            let arrived = MountainJourney(days: [.init(date: Date(), value: stop.steps)])
            XCTAssertEqual(arrived.current, stop)
            XCTAssertEqual(arrived.unlocked, index + 1)
            XCTAssertEqual(arrived.fraction, index == 7 ? 1 : 0)
        }
    }

    func testMissingAndZeroBreakWalkingRun() {
        let values: [Int?] = [1, 2, nil, 3, 0, 4, 5, 6]
        let data = MountainJourney(days: values.enumerated().map {
            PracticeDay(date: Date(timeIntervalSince1970: Double($0.offset)*86400), value: $0.element)
        })
        XCTAssertEqual(data.longestRun, 3)
        XCTAssertEqual(data.bestDay?.value, 6)
        XCTAssertEqual(data.steps, 21)
        XCTAssertNil(data.current)
        XCTAssertEqual(data.fraction, 0.021, accuracy: 0.0001)
    }

    func testTwelveMonthsCoverYearBoundaryAndLocalMidnights() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 16, hour: 15)))
        var boundary = now
        for index in 0...11 {
            let month = JourneyMonth(now: now, monthsAgo: index, timeZone: zone)
            XCTAssertEqual(month.end, boundary)
            XCTAssertTrue(month.dates.allSatisfy { calendar.startOfDay(for: $0) == $0 && $0 < boundary })
            boundary = try XCTUnwrap(month.dates.first)
        }
    }
}

final class DailySealTests: XCTestCase {
    func testEveryPuzzleHasALegalSolution() {
        let seals = DailySealPuzzle.Seal.allCases
        var targets = Set<Int>()
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.date(from: DateComponents(year: 2028, month: 1, day: 1, hour: 12))!
        for offset in 0..<366 {
            let date = calendar.date(byAdding: .day, value: offset, to: start)!
            let puzzle = DailySealPuzzle(day: CultivationPersistence.dayKey(for: date))
            XCTAssertEqual(puzzle, DailySealPuzzle(day: puzzle.day))
            targets.insert(puzzle.target)
            var found = false
            for a in seals {
                for b in seals {
                    for c in seals where puzzle.solves([a, b, c]) {
                        XCTAssertEqual(Set([a, b, c]).count, 3)
                        found = true
                    }
                }
            }
            XCTAssertTrue(found)
        }
        XCTAssertGreaterThan(targets.count, 15)
    }

    func testInvalidMovesAndRewardCurve() {
        let puzzle = DailySealPuzzle(day: "2026-12-28")
        XCTAssertNil(puzzle.value([.spring, .spring]))
        XCTAssertNil(puzzle.value([.twins, .trinity, .spring, .eclipse]))
        XCTAssertFalse(puzzle.solves([]))
        XCTAssertEqual(DailySealPuzzle.reward(need: 100), 10)
        XCTAssertEqual(DailySealPuzzle.reward(need: 5000), 150)
    }
}
