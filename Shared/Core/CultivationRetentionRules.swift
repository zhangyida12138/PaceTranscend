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

/// 当日四印取三。目标由合法路径生成，日期相同的设备得到相同题面。
struct DailySealPuzzle: Equatable {
    enum Seal: Int, CaseIterable {
        case spring, eclipse, twins, trinity
    }

    let day: String
    let start: Int
    let target: Int
    let addition: Int
    let subtraction: Int

    init(day: String) {
        self.day = day
        let seed = day.utf8.reduce(UInt32(17)) { ($0 &* 31) &+ UInt32($1) }
        start = 3 + Int(seed % 6)
        addition = 2 + Int((seed / 3) % 7)
        subtraction = 1 + Int((seed / 7) % 5)
        var values = Set<Int>()
        for a in Seal.allCases {
            for b in Seal.allCases where b != a {
                for c in Seal.allCases where c != a && c != b {
                    if let value = Self.evaluate([a, b, c], start, addition, subtraction), value > start {
                        values.insert(value)
                    }
                }
            }
        }
        // 加法和两次乘法总能给出正数解。
        let sorted = values.sorted()
        target = sorted[Int(seed % UInt32(sorted.count))]
    }

    private static func evaluate(_ path: [Seal], _ start: Int, _ add: Int, _ subtract: Int) -> Int? {
        guard path.count <= 3, Set(path).count == path.count else { return nil }
        var value = start
        for seal in path {
            switch seal {
            case .spring: value += add
            case .eclipse: value -= subtract
            case .twins: value *= 2
            case .trinity: value *= 3
            }
            if value < 0 { return nil }
        }
        return value
    }

    func value(_ path: [Seal]) -> Int? {
        Self.evaluate(path, start, addition, subtraction)
    }

    func solves(_ path: [Seal]) -> Bool {
        path.count == 3 && value(path) == target
    }

    static func reward(need: Double) -> Double {
        max(10, floor(need * 0.03))
    }
}

/// 与修为同一快照写入，兼容没有领取记录的旧存档。
struct CultivationRewards: Codable, Equatable {
    var sealDay: String?
    var sealAmount: Double?
    var adventureWeek: String?
    var adventureAmount: Double?

    mutating func merge(_ other: Self) {
        if (other.sealDay ?? "") > (sealDay ?? "") {
            sealDay = other.sealDay
            sealAmount = other.sealAmount
        }
        if (other.adventureWeek ?? "") > (adventureWeek ?? "") {
            adventureWeek = other.adventureWeek
            adventureAmount = other.adventureAmount
        }
    }
}
