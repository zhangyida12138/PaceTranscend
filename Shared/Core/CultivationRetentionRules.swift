import Foundation

/// 留存向规则：连修奖励、断修阈值、奇遇缩放等（与 LocalStore / 单测共用）。
public enum CultivationRetentionRules: Sendable {
    /// 连续闭合圆环达到这些天数时发放进度奖励（小境需求百分比）。
    public static let streakMilestones: [(days: Int, progressFraction: Double)] = [
        (3, 0.05),
        (7, 0.10),
        (14, 0.15),
        (30, 0.20)
    ]

    /// 连续无环天数：先警告。
    public static let breakCultivationWarningDays = 4

    /// 连续无环天数：再降境（原为 3）。
    public static let breakCultivationDemotionDays = 5

    /// 待劫期间日修发放比例（保持打开动机）。
    public static let dailyBaseWhileAwaitingFactor = 0.5

    /// 破境成功后，待劫积蓄最多带入下一小境需求的比例。
    public static let tribulationCarryIntoNextFraction = 0.35

    /// 渡劫进度里程碑（整体 progress）→ 额外积蓄（相对圆满需求）。
    public static let tribulationProgressMilestones: [(progress: Double, carryFraction: Double)] = [
        (0.50, 0.05),
        (0.75, 0.08)
    ]

    /// 奇遇奖励：至少 floor，并按当前小境需求的该比例缩放。
    public static let adventureRewardFloor: Double = 80
    public static let adventureRewardNeedFraction: Double = 0.10
}
