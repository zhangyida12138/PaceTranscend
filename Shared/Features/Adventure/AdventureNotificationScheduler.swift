import Foundation
import UserNotifications

/// 周调度本地通知：邀请开启本周奇遇。
public enum AdventureNotificationScheduler {
    public static let categoryId = "adventure.invite"
    public static let weeklyRequestId = "adventure.weekly.invite"

    public static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [weeklyRequestId])
    }

    public static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    public static func currentSettings() async -> UNNotificationSettings {
        await UNUserNotificationCenter.current().notificationSettings()
    }

    public static func isAuthorized() async -> Bool {
        let settings = await currentSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    /// 每周六上午 10:00 发送奇遇邀请（本地重复）。
    public static func scheduleWeeklyInvite() async throws {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [weeklyRequestId])

        let content = UNMutableNotificationContent()
        content.title = "仙缘将至"
        content.body = "本周奇遇已开启，同步灵力即可感应任务。"
        content.sound = .default
        content.categoryIdentifier = categoryId

        var date = DateComponents()
        date.weekday = 7 // 周六（Gregorian：1=周日）
        date.hour = 10
        date.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
        let request = UNNotificationRequest(identifier: weeklyRequestId, content: content, trigger: trigger)
        try await center.add(request)
    }
}
