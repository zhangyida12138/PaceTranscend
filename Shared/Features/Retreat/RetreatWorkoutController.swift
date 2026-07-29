import Combine
import Foundation
import HealthKit

public enum RetreatSessionPhase: Equatable, Sendable {
    case idle
    case preparing
    case active
    case ending
    case completed
    case failed(String)
}

#if os(watchOS)

/// 闭关修炼（watchOS）：`HKWorkoutSession` + `HKLiveWorkoutBuilder`。
@MainActor
public final class RetreatWorkoutController: NSObject, ObservableObject {
    @Published public private(set) var phase: RetreatSessionPhase = .idle
    @Published public private(set) var selectedActivity: RetreatActivityKind = .walking
    @Published public private(set) var activeKcal: Double = 0
    @Published public private(set) var heartRate: Double?
    @Published public private(set) var elapsed: TimeInterval = 0
    @Published public private(set) var sessionSpiritGained: Double = 0
    @Published public private(set) var spiritPulse: Double?

    private let healthStore = HKHealthStore()
    private let cultivationStore: CultivationLocalStore

    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var metricsTimer: Timer?
    private var startDate: Date?
    private var sessionCreditedKcal: Double = 0
    private var sessionCreditedExerciseMinutes: Double = 0
    private var pulseClearTask: Task<Void, Never>?

    public init(store: CultivationLocalStore) {
        cultivationStore = store
        super.init()
    }

    public override init() {
        cultivationStore = CultivationLocalStore.shared
        super.init()
    }

    public var isActive: Bool {
        if case .active = phase { return true }
        return false
    }

    public func selectActivity(_ kind: RetreatActivityKind) {
        guard !isActive else { return }
        selectedActivity = kind
    }

    public func startRetreat() async {
        guard HealthKitCultivationService.isAvailable else {
            phase = .failed("此设备不支持 HealthKit")
            return
        }
        guard phase == .idle || phase.isFailed else { return }

        phase = .preparing
        sessionSpiritGained = 0
        sessionCreditedKcal = 0
        sessionCreditedExerciseMinutes = 0
        activeKcal = 0
        heartRate = nil
        elapsed = 0
        spiritPulse = nil

        do {
            try await HealthKitCultivationService.requestAuthorization(healthStore: healthStore)
            try await beginWorkoutSession()
            phase = .active
            startMetricsTimer()
        } catch {
            phase = .failed(CultivationUserFacingMessage.from(error))
            cleanupSession()
        }
    }

    public func endRetreat() async {
        guard isActive || phase == .preparing else { return }
        phase = .ending
        stopMetricsTimer()
        processLiveMetrics(final: true)
        await finishWorkoutSession()
        phase = .completed
    }

    public func resetToIdle() {
        stopMetricsTimer()
        cleanupSession()
        phase = .idle
        sessionSpiritGained = 0
        activeKcal = 0
        heartRate = nil
        elapsed = 0
        spiritPulse = nil
    }

    private func beginWorkoutSession() async throws {
        let config = HKWorkoutConfiguration()
        config.activityType = selectedActivity.hkActivityType
        config.locationType = selectedActivity.locationType

        let session = try HKWorkoutSession(healthStore: healthStore, configuration: config)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)

        session.delegate = self
        builder.delegate = self

        workoutSession = session
        workoutBuilder = builder
        startDate = Date()

        let start = Date()
        session.startActivity(with: start)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.beginCollection(withStart: start) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: RetreatWorkoutError.collectionFailed)
                }
            }
        }
    }

    private func finishWorkoutSession() async {
        guard let session = workoutSession, let builder = workoutBuilder else {
            cleanupSession()
            return
        }

        let end = Date()
        session.end()

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            builder.endCollection(withEnd: end) { _, _ in
                builder.finishWorkout { _, _ in
                    continuation.resume()
                }
            }
        }

        cleanupSession()
    }

    private func cleanupSession() {
        workoutSession = nil
        workoutBuilder = nil
        startDate = nil
    }

    private func startMetricsTimer() {
        stopMetricsTimer()
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.processLiveMetrics(final: false)
            }
        }
    }

    private func stopMetricsTimer() {
        metricsTimer?.invalidate()
        metricsTimer = nil
    }

    private func processLiveMetrics(final: Bool) {
        guard let builder = workoutBuilder, let start = startDate else { return }

        elapsed = Date().timeIntervalSince(start)

        if let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
           let stats = builder.statistics(for: energyType),
           let sum = stats.sumQuantity() {
            activeKcal = sum.doubleValue(for: .kilocalorie())
        }

        if let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
           let stats = builder.statistics(for: hrType),
           let recent = stats.mostRecentQuantity() {
            heartRate = recent.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        }

        let elapsedMinutes = elapsed / 60.0
        let kcalDelta = max(0, activeKcal - sessionCreditedKcal)
        let exerciseDelta = max(0, elapsedMinutes - sessionCreditedExerciseMinutes)

        guard kcalDelta >= 0.5 || exerciseDelta >= (1.0 / 60.0) || final else { return }

        let gained = cultivationStore.applyRetreatIncremental(
            kcalDelta: kcalDelta,
            exerciseMinutesDelta: exerciseDelta
        )

        sessionCreditedKcal += kcalDelta
        sessionCreditedExerciseMinutes += exerciseDelta

        if gained > 0 {
            sessionSpiritGained += gained
            showSpiritPulse(gained)
        }
    }

    private func showSpiritPulse(_ amount: Double) {
        spiritPulse = amount
        pulseClearTask?.cancel()
        pulseClearTask = Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            spiritPulse = nil
        }
    }
}

extension RetreatWorkoutController: HKWorkoutSessionDelegate {
    nonisolated public func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        Task { @MainActor in
            switch toState {
            case .ended, .stopped:
                if phase == .active {
                    phase = .ending
                }
            default:
                break
            }
        }
    }

    nonisolated public func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            phase = .failed(CultivationUserFacingMessage.from(error))
            cleanupSession()
            stopMetricsTimer()
        }
    }
}

extension RetreatWorkoutController: HKLiveWorkoutBuilderDelegate {
    nonisolated public func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        Task { @MainActor in
            processLiveMetrics(final: false)
        }
    }

    nonisolated public func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        Task { @MainActor in
            processLiveMetrics(final: false)
        }
    }
}

private enum RetreatWorkoutError: LocalizedError {
    case collectionFailed

    var errorDescription: String? {
        switch self {
        case .collectionFailed: "无法开始采集锻炼数据"
        }
    }
}

#else

/// iOS 伴侣端：`HKLiveWorkoutBuilder` 不可用，闭关引导至 Apple Watch。
@MainActor
public final class RetreatWorkoutController: ObservableObject {
    @Published public private(set) var phase: RetreatSessionPhase = .idle
    @Published public private(set) var selectedActivity: RetreatActivityKind = .walking
    @Published public private(set) var activeKcal: Double = 0
    @Published public private(set) var heartRate: Double?
    @Published public private(set) var elapsed: TimeInterval = 0
    @Published public private(set) var sessionSpiritGained: Double = 0
    @Published public private(set) var spiritPulse: Double?

    public init(store: CultivationLocalStore) {
        _ = store
    }

    public init() {}

    public var isActive: Bool { false }

    public func selectActivity(_ kind: RetreatActivityKind) {
        selectedActivity = kind
    }

    public func startRetreat() async {
        phase = .failed("闭关修炼需在 Apple Watch 上开启")
    }

    public func endRetreat() async {}

    public func resetToIdle() {
        phase = .idle
        sessionSpiritGained = 0
        activeKcal = 0
        heartRate = nil
        elapsed = 0
        spiritPulse = nil
    }
}

#endif

extension RetreatSessionPhase {
    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }
}
