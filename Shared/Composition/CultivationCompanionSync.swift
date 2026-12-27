import Combine
import Foundation
import WatchConnectivity

/// 有配对手表时双向同步修为 Snapshot。
/// 冲突：修为更高者优先；同进度再按 `updatedAt` LWW。
/// 通道：applicationContext（最新态）+ transferUserInfo（排队送达）+ reachable 时 sendMessage。
@MainActor
public final class CultivationCompanionSync: NSObject, ObservableObject, WCSessionDelegate {
    public static let shared = CultivationCompanionSync()

    private enum Payload {
        static let stateJSONKey = "cultivation_state_json"
        static let stateDataKey = "cultivation_state_data"
        static let updatedAtKey = "cultivation_updated_at"
        static let majorKey = "cultivation_major"
        static let minorKey = "cultivation_minor"
        static let expKey = "cultivation_exp"
        static let typeKey = "type"
        static let requestState = "requestState"
        static let state = "state"
        static let schemaKey = "schema"
        static let schemaVersion = 2
    }

    @Published public private(set) var lastSyncNote: String?
    /// 始终可见的诊断行（安装/配对/可达/结果）。
    @Published public private(set) var diagnosticLine: String = "同步未启动"
    @Published public private(set) var lastSuccessfulSyncAt: Date?
    @Published public private(set) var companionLinkHealthy: Bool = false

    private var lastSentVersion: Date?
    private var heartbeatTask: Task<Void, Never>?
    private var pendingPushAfterActivate = false
    private var activationWaiters: [CheckedContinuation<Bool, Never>] = []

    private override init() {
        super.init()
    }

    public var isCompanionSyncEnabled: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        #if os(iOS)
        return session.isPaired && session.isWatchAppInstalled
        #else
        return session.isCompanionAppInstalled
        #endif
    }

    public func activate() {
        guard WCSession.isSupported() else {
            diagnosticLine = "本机不支持 WatchConnectivity"
            return
        }
        let session = WCSession.default
        // 必须先设 delegate 再 activate，否则会丢 activation 回调
        session.delegate = self
        refreshDiagnostic(session: session, note: "正在激活…")
        if session.activationState != .activated {
            session.activate()
        } else {
            refreshDiagnostic(session: session, note: lastSyncNote)
            flushPendingPushIfNeeded()
        }
    }

    /// 等到 WCSession 激活完成（或超时），避免 "has not been activated"。
    @discardableResult
    public func waitUntilActivated(timeoutNanoseconds: UInt64 = 2_000_000_000) async -> Bool {
        activate()
        let session = WCSession.default
        if session.activationState == .activated { return true }
        return await withCheckedContinuation { continuation in
            activationWaiters.append(continuation)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                self.resumeActivationWaiters(success: WCSession.default.activationState == .activated)
            }
        }
    }

    private func resumeActivationWaiters(success: Bool) {
        let waiters = activationWaiters
        activationWaiters.removeAll()
        for waiter in waiters {
            waiter.resume(returning: success)
        }
    }

    private func flushPendingPushIfNeeded() {
        guard pendingPushAfterActivate else { return }
        pendingPushAfterActivate = false
        pushLocalStateIfNeeded()
    }

    /// 前台心跳：两端都打开时持续对齐。
    /// - Parameter initialDelayNanoseconds: 冷启动已 reconcile 过时延后首轮，避免叠第三遍。
    public func startForegroundHeartbeat(initialDelayNanoseconds: UInt64 = 0) {
        heartbeatTask?.cancel()
        heartbeatTask = Task { @MainActor in
            _ = await waitUntilActivated()
            if initialDelayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: initialDelayNanoseconds)
            }
            while !Task.isCancelled {
                await reconcileWithCompanion(timeoutNanoseconds: 900_000_000)
                try? await Task.sleep(nanoseconds: 30_000_000_000)
            }
        }
    }

    public func stopForegroundHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
    }

    public func pushLocalStateIfNeeded() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        #if os(iOS)
        guard session.isPaired else {
            lastSyncNote = "同步跳过：未配对手表"
            refreshDiagnostic(session: session, note: lastSyncNote)
            return
        }
        guard session.isWatchAppInstalled else {
            lastSyncNote = "同步跳过：手表未安装本 App"
            refreshDiagnostic(session: session, note: lastSyncNote)
            return
        }
        #endif
        guard session.activationState == .activated else {
            pendingPushAfterActivate = true
            lastSyncNote = "同步等待：WCSession 激活中"
            refreshDiagnostic(session: session, note: lastSyncNote)
            activate()
            return
        }
        let version = CultivationLocalStore.shared.stateUpdatedAtForSync
        guard version != lastSentVersion, let payload = makePayload() else { return }

        var contextOK = false
        do {
            try session.updateApplicationContext(payload)
            lastSentVersion = version
            contextOK = true
            lastSyncNote = "已推送 applicationContext"
        } catch {
            let ns = error as NSError
            lastSyncNote = "context 失败(\(ns.code))，已排队 userInfo"
        }
        if !contextOK && session.outstandingUserInfoTransfers.isEmpty {
            _ = session.transferUserInfo(payload)
        }

        if session.isReachable {
            session.sendMessage(
                payload,
                replyHandler: { [weak self] reply in
                    Task { @MainActor in
                        self?.ingestStatePayload(reply)
                        if self?.lastSuccessfulSyncAt == nil {
                            self?.lastSyncNote = "对端已确认收到"
                        }
                        self?.refreshDiagnostic(session: WCSession.default, note: self?.lastSyncNote)
                    }
                },
                errorHandler: { [weak self] error in
                    Task { @MainActor in
                        let code = (error as NSError).code
                        self?.lastSyncNote = contextOK
                            ? "已推送 context；实时通道 \(code)"
                            : "推送失败 \(code)"
                        self?.refreshDiagnostic(session: WCSession.default, note: self?.lastSyncNote)
                    }
                }
            )
        }
        refreshDiagnostic(session: session, note: lastSyncNote)
    }

    public func reconcileWithCompanion(timeoutNanoseconds: UInt64 = 1_500_000_000) async {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        #if os(iOS)
        guard session.isPaired, session.isWatchAppInstalled else {
            refreshDiagnostic(session: session, note: lastSyncNote ?? "手表 App 未就绪")
            return
        }
        #endif

        let activateWait = timeoutNanoseconds == 0
            ? 1_500_000_000
            : max(timeoutNanoseconds, 500_000_000)
        let activated = await waitUntilActivated(timeoutNanoseconds: activateWait)
        guard activated, session.activationState == .activated else {
            lastSyncNote = "激活未完成，稍后重试"
            refreshDiagnostic(session: session, note: lastSyncNote)
            return
        }

        let context = session.receivedApplicationContext
        if !context.isEmpty {
            ingestStatePayload(context)
        }

        #if os(watchOS)
        if #available(watchOS 6.0, *), !session.isCompanionAppInstalled {
            lastSyncNote = "手表未识别手机伴侣：请确认手机已安装并打开步履飞升"
            pushLocalStateIfNeeded()
            refreshDiagnostic(session: session, note: lastSyncNote)
            return
        }
        #endif

        if session.isReachable, timeoutNanoseconds > 0 {
            await requestStateWithReply(session: session, timeoutNanoseconds: timeoutNanoseconds)
        } else {
            pushLocalStateIfNeeded()
        }
        refreshDiagnostic(session: session, note: lastSyncNote)
    }

    private func requestStateWithReply(session: WCSession, timeoutNanoseconds: UInt64) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            final class Once: @unchecked Sendable {
                private var done = false
                private let lock = NSLock()
                func run(_ body: () -> Void) {
                    lock.lock()
                    defer { lock.unlock() }
                    guard !done else { return }
                    done = true
                    body()
                }
            }
            let once = Once()
            session.sendMessage(
                [Payload.typeKey: Payload.requestState, Payload.schemaKey: Payload.schemaVersion],
                replyHandler: { [weak self] reply in
                    Task { @MainActor in
                        self?.ingestStatePayload(reply)
                        self?.lastSyncNote = "已与对端对齐"
                        self?.pushLocalStateIfNeeded()
                        once.run { continuation.resume() }
                    }
                },
                errorHandler: { [weak self] error in
                    Task { @MainActor in
                        self?.lastSyncNote = "请求对端失败 \((error as NSError).code)"
                        self?.pushLocalStateIfNeeded()
                        once.run { continuation.resume() }
                    }
                }
            )
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                self.pushLocalStateIfNeeded()
                once.run { continuation.resume() }
            }
        }
    }

    private func makePayload() -> [String: Any]? {
        guard let data = CultivationLocalStore.shared.exportStateData() else { return nil }
        let store = CultivationLocalStore.shared
        return [
            Payload.schemaKey: Payload.schemaVersion,
            Payload.stateDataKey: data,
            Payload.updatedAtKey: store.stateUpdatedAtForSync.timeIntervalSince1970,
            Payload.majorKey: store.major,
            Payload.minorKey: store.minor,
            Payload.expKey: store.experience
        ]
    }

    private func ingestStatePayload(_ payload: [String: Any]) {
        guard !payload.isEmpty else { return }
        let data: Data?
        if let raw = payload[Payload.stateDataKey] as? Data {
            data = raw
        } else if let json = payload[Payload.stateJSONKey] as? String {
            data = json.data(using: .utf8)
        } else if let raw = payload["cultivation_state"] as? Data {
            data = raw
        } else {
            return
        }
        guard let data else { return }

        let result = CultivationLocalStore.shared.applyImportedStateData(data)
        switch result {
        case .applied:
            lastSuccessfulSyncAt = Date()
            companionLinkHealthy = true
            lastSyncNote = "已应用对端存档"
        case .rejectedLocalAhead:
            lastSuccessfulSyncAt = Date()
            companionLinkHealthy = true
            lastSyncNote = "已保留本机较新进度"
            pushLocalStateIfNeeded()
        case .rejectedStaleOrEqual:
            lastSuccessfulSyncAt = Date()
            companionLinkHealthy = true
            if lastSyncNote == nil { lastSyncNote = "两端已一致" }
        case .storageUnavailable:
            lastSyncNote = "本机存档暂不可用，恢复后将重试"
        case .decodeFailed:
            lastSyncNote = "对端存档解码失败"
        }
    }

    private func replyWithLocalState(to replyHandler: @escaping ([String: Any]) -> Void) {
        guard var payload = makePayload() else {
            replyHandler([:])
            return
        }
        payload[Payload.typeKey] = Payload.state
        replyHandler(payload)
    }

    private func refreshDiagnostic(session: WCSession, note: String?) {
        #if os(iOS)
        let pair = session.isPaired ? "已配对" : "未配对"
        let watchApp = session.isWatchAppInstalled ? "表App✓" : "表App✗"
        #else
        let pair = "手表端"
        let companion: String
        if #available(watchOS 6.0, *) {
            companion = session.isCompanionAppInstalled ? "手机伴侣✓" : "手机伴侣✗"
        } else {
            companion = "手机伴侣?"
        }
        let watchApp = companion
        #endif
        let act: String
        switch session.activationState {
        case .notActivated: act = "未激活"
        case .inactive: act = "未激活中"
        case .activated: act = "已激活"
        @unknown default: act = "激活?"
        }
        let reach = session.isReachable ? "可达" : "不可达"
        let tip = note ?? lastSyncNote ?? "—"
        diagnosticLine = "\(pair)·\(watchApp)·\(act)·\(reach)｜\(tip)"
        #if os(iOS)
        companionLinkHealthy = session.isPaired && session.isWatchAppInstalled && session.activationState == .activated && lastSuccessfulSyncAt != nil
        #else
        if #available(watchOS 6.0, *) {
            companionLinkHealthy = session.isCompanionAppInstalled && session.activationState == .activated && lastSuccessfulSyncAt != nil
        } else {
            companionLinkHealthy = session.activationState == .activated && lastSuccessfulSyncAt != nil
        }
        #endif
    }

    // MARK: - WCSessionDelegate

    nonisolated public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            if let error {
                self.lastSyncNote = "激活失败：\((error as NSError).code)"
                self.refreshDiagnostic(session: session, note: self.lastSyncNote)
                self.resumeActivationWaiters(success: false)
                return
            }
            guard activationState == .activated else {
                self.resumeActivationWaiters(success: false)
                return
            }
            self.resumeActivationWaiters(success: true)
            self.flushPendingPushIfNeeded()
            // 首帧友好：只吞已有 applicationContext；完整对齐交给 HomeBootstrap
            let context = session.receivedApplicationContext
            if !context.isEmpty {
                self.ingestStatePayload(context)
            }
            self.refreshDiagnostic(session: session, note: self.lastSyncNote)
        }
    }

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated public func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.lastSentVersion = nil
            await self.reconcileWithCompanion()
        }
    }
    #endif

    nonisolated public func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.refreshDiagnostic(session: session, note: self.lastSyncNote)
            if session.isReachable {
                await self.reconcileWithCompanion()
            }
        }
    }

    #if os(watchOS)
    nonisolated public func sessionCompanionAppInstalledDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.lastSentVersion = nil
            await self.reconcileWithCompanion()
        }
    }
    #endif

    nonisolated public func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        Task { @MainActor in
            self.ingestStatePayload(applicationContext)
            self.refreshDiagnostic(session: session, note: self.lastSyncNote)
        }
    }

    nonisolated public func session(
        _ session: WCSession,
        didReceiveUserInfo userInfo: [String: Any] = [:]
    ) {
        Task { @MainActor in
            self.ingestStatePayload(userInfo)
            self.refreshDiagnostic(session: session, note: self.lastSyncNote)
        }
    }

    nonisolated public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any]
    ) {
        Task { @MainActor in
            if let type = message[Payload.typeKey] as? String, type == Payload.requestState {
                self.pushLocalStateIfNeeded()
                return
            }
            self.ingestStatePayload(message)
        }
    }

    nonisolated public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        // 尽快回复，避免 WCSession reply 超时
        Task { @MainActor in
            if let type = message[Payload.typeKey] as? String, type == Payload.requestState {
                self.replyWithLocalState(to: replyHandler)
                return
            }
            self.ingestStatePayload(message)
            self.replyWithLocalState(to: replyHandler)
        }
    }
}
