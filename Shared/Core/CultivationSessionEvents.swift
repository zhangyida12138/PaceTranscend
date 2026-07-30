import Foundation

/// 跨模块会话事件（避免 Health 直接依赖 Features）。
public enum CultivationSessionEvents {
    /// HealthKit 日指标已写入 Store；`object` 为 `CultivationDayMetrics`（若发送方携带）。
    public static let healthMetricsDidApply = Notification.Name("cultivation.session.healthMetricsDidApply")
}
