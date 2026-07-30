import Foundation

// MARK: - 首次引导完成标记（App Group，双端共享）

public enum CultivationOnboardingFlags {
    public static let completedKey = "cultivation.hasCompletedOnboarding"
    private static let lastEntranceKey = "cultivation.lastFullEntranceAt"
    public static let didResetNotification = Notification.Name("cultivation.onboarding.didReset")

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: CultivationPersistence.appGroupIdentifier) ?? .standard
    }

    public static var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: completedKey) }
        set { defaults.set(newValue, forKey: completedKey) }
    }

    public static func markCompleted() {
        hasCompletedOnboarding = true
        #if DEBUG
        print("[PaceTranscend] onboarding completed")
        #endif
    }

    /// DEBUG / 重开仙途时可重置引导。
    public static func resetForDebug() {
        hasCompletedOnboarding = false
        defaults.removeObject(forKey: lastEntranceKey)
        NotificationCenter.default.post(name: didResetNotification, object: nil)
    }

    public static var lastFullEntranceAt: Date? {
        get { defaults.object(forKey: lastEntranceKey) as? Date }
        set { defaults.set(newValue, forKey: lastEntranceKey) }
    }

    /// 距上次完整入场是否超过 30 分钟。
    public static func shouldPlayFullEntrance(now: Date = Date(), throttle: TimeInterval = 30 * 60) -> Bool {
        guard let last = lastFullEntranceAt else { return true }
        return now.timeIntervalSince(last) > throttle
    }

    public static func recordFullEntrance(at date: Date = Date()) {
        lastFullEntranceAt = date
    }
}
