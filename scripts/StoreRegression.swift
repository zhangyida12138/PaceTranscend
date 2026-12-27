import Foundation

/// Runs production Combine and file I/O, with no access to the user's save, widgets or preferences.
@main
enum StoreRegression {
    @MainActor
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 18))!
        let week = PracticeDay.lastWeek(ending: now, calendar: calendar)
        precondition(week.count == 7 && Set(week).count == 7)
        precondition(week.map { calendar.component(.day, from: $0) } == Array(4...10))
        precondition(week.allSatisfy { calendar.startOfDay(for: $0) == $0 })
        let values: [Int?] = [nil, 0, 6000, nil, 2000, 8000, nil]
        let days = zip(week, values).map { PracticeDay(date: $0, value: $1) }
        let stats = PracticeDay.summary(days, goal: 6000)
        precondition(stats.average == 4000 && stats.count == 4 && stats.reached == 2)
        precondition(PracticeDay.summary([], goal: 6000).count == 0)
        print("PASS  seven local dates across DST, missing vs zero, average and goal boundaries")
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let puzzleURL = root.appendingPathComponent("seals.json")
        let seals = CultivationLocalStore(archiveURL: puzzleURL)
        let key = CultivationPersistence.dayKey()
        let puzzle = DailySealPuzzle(day: key)
        let choices = DailySealPuzzle.Seal.allCases
        var answer: [DailySealPuzzle.Seal] = []
        for a in choices {
            for b in choices {
                for c in choices where puzzle.solves([a, b, c]) { answer = [a, b, c] }
            }
        }
        seals.solveSeal(day: "2000-01-01", path: answer)
        seals.solveSeal(day: key, path: [])
        precondition(seals.experience == 0)
        seals.solveSeal(day: key, path: answer)
        seals.solveSeal(day: key, path: answer)
        precondition(seals.experience == 10, "day=\(key) path=\(answer) warning=\(String(describing: seals.persistenceWarning)) exp=\(seals.experience)")
        let restored = CultivationLocalStore(archiveURL: puzzleURL)
        let paired = CultivationLocalStore(archiveURL: root.appendingPathComponent("paired.json"))
        paired.applyImportedStateData(restored.exportStateData()!)
        paired.solveSeal(day: key, path: answer)
        precondition(paired.sealReceipt?.day == key && paired.experience == 10)
        var legacy = try JSONSerialization.jsonObject(with: paired.exportStateData()!) as! [String: Any]
        legacy["sealReceipt"] = nil
        legacy["experience"] = 50
        paired.applyImportedStateData(try JSONSerialization.data(withJSONObject: legacy))
        paired.solveSeal(day: key, path: answer)
        precondition(paired.experience == 50 && paired.sealReceipt?.day == key)
        print("PASS  daily seal, reload, companion receipt and older snapshot")
        let delayed = CultivationLocalStore(archiveURL: root.appendingPathComponent("late.json"))
        var today = CultivationDayMetrics(anyRingClosedToday: true)
        delayed.applyHealthMetrics(today)
        today.yesterdayKnown = true
        delayed.applyHealthMetrics(today)
        precondition(delayed.consecutiveRingDays == 1)
        print("PASS  late yesterday summary preserves today's streak")
        let phoneURL = root.appendingPathComponent("phone.json")
        let watchURL = root.appendingPathComponent("watch.json")
        var notifications = 0
        var saves = 0
        let phone = CultivationLocalStore(archiveURL: phoneURL, reloadWidget: { notifications += 1 })
        phone.onDidSave = { saves += 1 }
        let watch = CultivationLocalStore(archiveURL: watchURL)
        precondition(phone.applyHealthMetrics(.init()) == 0 && saves == 0)
        precondition(phone.applyHealthMetrics(.init(steps: 0)) == 0 && saves == 0)
        print("PASS  zero-only activity is displayable without a daily reward or save")
        let sample = CultivationDayMetrics(activeKcal: 32, exerciseMinutes: 2, steps: 1300,
                                           lastNightSleepHours: 8, restingHeartRate: 61)
        precondition(phone.applyHealthMetrics(sample) > 0)
        let version = phone.stateUpdatedAtForSync
        let multiplier = phone.mentalMultiplier
        for _ in 0..<100 {
            precondition(phone.applyHealthMetrics(sample) == 0)
        }
        phone.reloadFromDisk()
        precondition(phone.mentalMultiplier == multiplier && multiplier > 1)
        precondition(version == phone.stateUpdatedAtForSync && saves == 1 && notifications == 1)
        print("PASS  100 unchanged refreshes, no extra save or widget reload")

        precondition(!phone.claimAdventure(week: "2026-W12", reward: .nan))
        precondition(phone.claimAdventure(week: "2026-W12", reward: 80))
        watch.applyImportedStateData(try Data(contentsOf: phoneURL))
        precondition(!watch.claimAdventure(week: "2026-W12", reward: 80))
        precondition(watch.experience == phone.experience)
        watch.gainSpirit(4000)
        let old = try Data(contentsOf: watchURL)
        precondition(watch.awaitingTribulation)
        phone.applyImportedStateData(old)
        phone.resolveTribulationFailure()
        watch.applyImportedStateData(try Data(contentsOf: phoneURL))
        watch.applyImportedStateData(old)
        precondition(!watch.awaitingTribulation && watch.isInTribulationLockout)
        precondition(CultivationLocalStore(archiveURL: watchURL).experience == phone.experience)
        phone.resetProgress()
        watch.applyImportedStateData(try Data(contentsOf: phoneURL))
        watch.applyImportedStateData(old)
        precondition(watch.major == 1 && watch.minor == 1 && watch.experience == 0)
        precondition(!watch.claimAdventure(week: "2026-W12", reward: 80))
        print("PASS  reward, failure, old packet, relaunch and reset")

        let broken = Data("incomplete".utf8)
        try broken.write(to: watchURL)
        watch.reloadFromDisk()
        watch.gainSpirit(99)
        watch.applyImportedStateData(old)
        let preserved = try Data(contentsOf: watchURL)
        precondition(preserved == broken && watch.exportStateData() == nil)
        try old.write(to: watchURL)
        watch.reloadFromDisk()
        precondition(watch.awaitingTribulation && watch.persistenceWarning == nil)
        let invalid = Data(#"{"major":999,"minor":1,"experience":15,"awaitingTribulation":false,"syncEpoch":99}"#.utf8)
        watch.applyImportedStateData(invalid)
        precondition(watch.awaitingTribulation && watch.major == 1)
        print("PASS  corrupt archive, recovery and invalid remote progress")

        let file = root.appendingPathComponent("blocked")
        let target = file.appendingPathComponent("save.json")
        let retry = CultivationLocalStore(archiveURL: target)
        try Data().write(to: file)
        retry.gainSpirit(12)
        precondition(retry.persistenceWarning != nil && retry.exportStateData() == nil)
        retry.applyImportedStateData(old)
        try fm.removeItem(at: file)
        retry.reloadFromDisk()
        precondition(retry.persistenceWarning == nil && CultivationLocalStore(archiveURL: target).experience == 12)
        print("PASS  write failure, pending changes and retry")
    }
}
