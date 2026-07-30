import Foundation

/// 雷劫结果：成功 / 主动失败 / 超时失败（领域枚举，UI Overlay 只消费）。
public enum TribulationOutcome: Sendable, Equatable {
    case success
    case failure
    case timeoutFailure

    public var isFailure: Bool {
        switch self {
        case .success: false
        case .failure, .timeoutFailure: true
        }
    }
}
