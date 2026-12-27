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

    func testReceiptsMergeIndependentlyAndRoundTrip() throws {
        var phone = CultivationRewards(sealDay: "2026-12-28", sealAmount: 10)
        let watch = CultivationRewards(sealDay: "2026-12-27", sealAmount: 11,
                                       adventureWeek: "2026-W52", adventureAmount: 80)
        phone.merge(watch)
        XCTAssertEqual(phone.sealDay, "2026-12-28")
        XCTAssertEqual(phone.sealAmount, 10)
        XCTAssertEqual(phone.adventureAmount, 80)
        let data = try JSONEncoder().encode(phone)
        XCTAssertEqual(try JSONDecoder().decode(CultivationRewards.self, from: data), phone)
    }
}
