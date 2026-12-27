import Foundation
import HealthKit

/// 闭关锻炼类型（映射 HealthKit 体能训练）。
public enum RetreatActivityKind: String, CaseIterable, Identifiable, Sendable {
    case running = "跑步修炼"
    case walking = "步行悟道"
    case strength = "力量训练"
    case mindful = "身心训练"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .running: "figure.run"
        case .walking: "figure.walk"
        case .strength: "figure.martial.arts"
        case .mindful: "figure.mind.and.body"
        }
    }

    public var hkActivityType: HKWorkoutActivityType {
        switch self {
        case .running: .running
        case .walking: .walking
        case .strength: .traditionalStrengthTraining
        case .mindful: .mindAndBody
        }
    }

    public var locationType: HKWorkoutSessionLocationType {
        switch self {
        case .running, .walking: .outdoor
        case .strength, .mindful: .indoor
        }
    }
}
