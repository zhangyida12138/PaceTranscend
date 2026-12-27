import Combine
import Foundation
import HealthKit

public enum RetreatSessionPhase: Equatable, Sendable {
    case idle
    case preparing
    case active
    case paused
    case ending
    case completed
    case failed(String)
}

#if os(watchOS)
import WatchKit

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
    @Published public private(set) var targetMinutes = 0
    @Published public private(set) var goalReached = false

    private let healthStore = HKHealthStore()
    private let cultivationStore: CultivationLocalStore

    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var metricsTimer: Timer?
    private var progress = RetreatProgress()
    private var attempt = UUID()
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
        phase == .active || phase == .paused
    }

    public func selectActivity(_ kind: RetreatActivityKind) {
        guard phase == .idle else { return }
        selectedActivity = kind
    }

    public func startRetreat(targetMinutes: Int = 0) async {
        guard HealthKitCultivationService.isAvailable else {
            phase = .failed("此设备不支持 HealthKit")
            return
        }
        guard phase == .idle || phase.isFailed else { return }

        phase = .preparing
        sessionSpiritGained = 0
        let id = UUID()
        attempt = id
        progress = RetreatProgress(targetMinutes: targetMinutes)
        self.targetMinutes = progress.targetMinutes
        goalReached = false
        activeKcal = 0
        heartRate = nil
        elapsed = 0
        spiritPulse = nil

        do {
            try await HealthKitCultivationService.requestAuthorization(healthStore: healthStore)
            guard id == attempt, phase == .preparing else { return }
            guard healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
                phase = .failed("请在健康设置中允许写入体能训练，再开始闭关。")
                return
            }
            try await beginWorkoutSession()
            guard id == attempt, phase == .preparing else { return }
            switch workoutSession?.state {
            case .paused:
                phase = .paused
                return
            case .ended, .stopped:
                phase = .active
                await endRetreat()
                return
            default: break
            }
            phase = .active
            startMetricsTimer()
        } catch {
            guard id == attempt, phase == .preparing else { return }
            phase = .failed(CultivationUserFacingMessage.from(error))
            self.workoutSession?.end()
            cleanupSession()
        }
    }

    public func togglePause() {
        switch phase {
        case .active: workoutSession?.pause()
        case .paused: workoutSession?.resume()
        default: break
        }
    }

    public func endRetreat() async {
        guard isActive else { return }
        phase = .ending
        stopMetricsTimer()
        processLiveMetrics(final: true)
        let id = attempt
        let saved = await finishWorkoutSession()
        guard id == attempt, phase == .ending else { return }
        cleanupSession()
        if let saved {
            let energy = saved.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
            if let energy, energy.isFinite { activeKcal = energy }
            if saved.duration.isFinite { elapsed = saved.duration }
            settle(final: true)
            phase = .completed
        } else {
            phase = .failed("训练未能保存到健康。请检查体能训练写入权限。")
        }
    }

    public func resetToIdle() {
        guard phase == .completed || phase.isFailed else { return }
        attempt = UUID()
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

    private func finishWorkoutSession() async -> HKWorkout? {
        guard let session = workoutSession, let builder = workoutBuilder else { return nil }
        let end = Date()
        if session.state != .ended { session.end() }
        return await withCheckedContinuation { continuation in
            builder.endCollection(withEnd: end) { success, error in
                guard success, error == nil else {
                    continuation.resume(returning: nil)
                    return
                }
                builder.finishWorkout { workout, error in
                    continuation.resume(returning: error == nil ? workout : nil)
                }
            }
        }
    }

    private func cleanupSession() {
        pulseClearTask?.cancel()
        pulseClearTask = nil
        spiritPulse = nil
        workoutSession?.delegate = nil
        workoutBuilder?.delegate = nil
        workoutSession = nil
        workoutBuilder = nil
    }

    private func startMetricsTimer() {
        stopMetricsTimer()
        let id = attempt
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            Task { @MainActor in
                guard self.attempt == id else { return }
                self.processLiveMetrics(final: false, readStatistics: false)
            }
        }
        metricsTimer?.tolerance = 0.15
    }

    private func stopMetricsTimer() {
        metricsTimer?.invalidate()
        metricsTimer = nil
    }

    private func processLiveMetrics(final: Bool, readStatistics: Bool = true) {
        guard phase == .active || final, let builder = workoutBuilder else { return }

        let duration = builder.elapsedTime(at: Date())
        guard duration.isFinite, duration >= 0 else { return }
        if final || duration.rounded(.down) != elapsed.rounded(.down) { elapsed = duration }

        // 计时器只更新时长。能量与心率由采集回调更新，暂停与结束时再完整读取。
        if readStatistics { readLiveStatistics(builder) }
        settle(final: final)
    }

    private func readLiveStatistics(_ builder: HKLiveWorkoutBuilder) {
        if let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
           let stats = builder.statistics(for: energyType),
           let sum = stats.sumQuantity() {
            let kcal = sum.doubleValue(for: .kilocalorie())
            if kcal.isFinite, kcal >= 0, activeKcal != kcal { activeKcal = kcal }
        }

        if let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
           let stats = builder.statistics(for: hrType),
           let recent = stats.mostRecentQuantity() {
            let bpm = recent.doubleValue(for: HealthKitAsyncQueries.heartRateUnit)
            if bpm.isFinite, bpm > 0, heartRate != bpm { heartRate = bpm }
        }
    }

    private func settle(final: Bool) {
        if progress.updateGoal(elapsed: elapsed) {
            goalReached = true
            if phase == .active { WKInterfaceDevice.current().play(.success) }
        }
        guard let delta = progress.takeDelta(elapsed: elapsed, energy: activeKcal, flush: final) else { return }
        let gained = cultivationStore.applyRetreatIncremental(
            kcalDelta: delta.kcal, exerciseMinutesDelta: delta.minutes
        )
        if gained > 0 {
            sessionSpiritGained += gained
            if phase == .active { showSpiritPulse(gained) }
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
            guard self.workoutSession === workoutSession else { return }
            switch toState {
            case .paused where phase == .active:
                stopMetricsTimer()
                processLiveMetrics(final: true)
                phase = .paused
            case .running where phase == .paused:
                phase = .active
                startMetricsTimer()
            case .ended, .stopped:
                if isActive { await endRetreat() }
            default:
                break
            }
        }
    }

    nonisolated public func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            guard self.workoutSession === workoutSession else { return }
            // 结束阶段以 finishWorkout 的实际保存结果为准。
            guard phase != .ending else { return }
            if isActive { processLiveMetrics(final: true) }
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
            guard self.workoutBuilder === workoutBuilder else { return }
            processLiveMetrics(final: false)
        }
    }

    nonisolated public func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        Task { @MainActor in
            guard self.workoutBuilder === workoutBuilder else { return }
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
    @Published public private(set) var targetMinutes = 0
    @Published public private(set) var goalReached = false

    public init(store: CultivationLocalStore) {
        _ = store
    }

    public init() {}

    public var isActive: Bool { false }

    public func selectActivity(_ kind: RetreatActivityKind) {
        selectedActivity = kind
    }

    public func startRetreat(targetMinutes: Int = 0) async {
        phase = .failed("闭关修炼需在 Apple Watch 上开启")
    }

    public func togglePause() {}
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
