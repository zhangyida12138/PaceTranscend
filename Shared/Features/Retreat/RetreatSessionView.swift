import SwiftUI

/// 闭关修炼全屏界面（iPhone / Apple Watch 共用）。
public struct RetreatSessionView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var retreat = RetreatWorkoutController()

    @State private var confirmEnd = false
    @State private var restoredSelection = false
    @AppStorage("retreat.targetMinutes") private var targetMinutes = 0
    @AppStorage("retreat.lastActivity") private var lastActivity = RetreatActivityKind.walking.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduced

    public init() {}

    public var body: some View {
        Group {
            switch retreat.phase {
            case .idle, .preparing:
                selectionView
            case .active, .paused:
                activeRetreatView
            case .ending:
                ProgressView("收功中…")
            case .completed:
                completedView
            case .failed(let message):
                failedView(message)
            }
        }
        .onAppear {
            guard !restoredSelection else { return }
            restoredSelection = true
            if !RetreatProgress.choices.contains(targetMinutes) { targetMinutes = 0 }
            if let saved = RetreatActivityKind(rawValue: lastActivity) { retreat.selectActivity(saved) }
        }
        .navigationTitle(retreat.isActive ? retreat.selectedActivity.rawValue : "闭关修炼")
        #if os(iOS) || os(watchOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationBarBackButtonHidden(retreat.phase == .preparing || retreat.isActive || retreat.phase == .ending)
        .confirmationDialog("结束本次训练并保存？", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("结束并保存") { Task { await retreat.endRetreat() } }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: - 选功

    private var selectionView: some View {
        #if os(iOS)
        Label("请在 Apple Watch 上开始闭关训练", systemImage: "applewatch")
        #else
        ScrollView {
            VStack(spacing: 16) {
                if retreat.phase == .preparing {
                    ProgressView("开阵中…")
                } else {
                    Button {
                        lastActivity = retreat.selectedActivity.rawValue
                        Task { await retreat.startRetreat(targetMinutes: targetMinutes) }
                    } label: {
                        Label("开始" + retreat.selectedActivity.rawValue, systemImage: "play.fill")
                    }
                    .buttonStyle(CultivationPrimaryButtonStyle(accent: store.majorRealm.primary, compact: true))
                }
                Picker("时长目标", selection: $targetMinutes) {
                    ForEach(RetreatProgress.choices, id: \.self) { minutes in
                        Text(minutes == 0 ? "自由训练" : "\(minutes) 分钟").tag(minutes)
                    }
                }
                .pickerStyle(.navigationLink)
                .disabled(retreat.phase != .idle)
                Text(targetMinutes > 0 ? "达标时轻触提醒，训练继续记录" : "选择功法 · 结束后保存到健康")
                    .font(.caption).foregroundStyle(.secondary)
                activityList.disabled(retreat.phase != .idle)
            }
            .padding(.horizontal, 4)
        }
        #endif
    }

    private var activityList: some View {
        VStack(spacing: 8) {
            ForEach(RetreatActivityKind.allCases) { kind in
                Button {
                    retreat.selectActivity(kind)
                } label: {
                    HStack {
                        Image(systemName: kind.systemImage)
                        Text(kind.rawValue)
                        Spacer()
                        if retreat.selectedActivity == kind {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(store.majorRealm.primary)
                        }
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .background(
                        RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                            .fill(retreat.selectedActivity == kind
                                  ? store.majorRealm.primary.opacity(0.14)
                                  : Color.white.opacity(0.05))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: CultivationChrome.insetCorner, style: .continuous)
                            .strokeBorder(
                                retreat.selectedActivity == kind
                                    ? CultivationChrome.gold.opacity(0.55)
                                    : CultivationChrome.gold.opacity(0.2),
                                lineWidth: 1
                            )
                    }
                }
                .buttonStyle(.plain)
                .accessibilityValue(retreat.selectedActivity == kind ? "已选中" : "未选中")
            }
        }
    }

    // MARK: - 修炼中

    private var activeRetreatView: some View {
        ScrollView {
            VStack(spacing: watchCompact ? 8 : 14) {
                Label(retreat.phase == .paused ? "已暂停" : "训练中", systemImage: retreat.phase == .paused ? "pause.fill" : CultivationStatusTag.refining.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.majorRealm.primary)

                Text(formattedElapsed(retreat.elapsed))
                    .font(.system(.title3, design: .rounded).monospacedDigit())

                targetProgress
                metricsRow

                ViewThatFits(in: .horizontal) {
                    HStack {
                        pauseControl
                        endControl
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack {
                        pauseControl
                        endControl
                    }
                }

                VStack(spacing: 4) {
                    Text("本场灵力")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(Int(retreat.sessionSpiritGained))")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(store.majorRealm.primary)
                        .monospacedDigit()
                }

                DualToneProgressView(
                    progress: store.progressUnit,
                    activeFraction: store.todayActiveSpiritFraction,
                    activeTint: store.majorRealm.primary
                )
                .padding(.horizontal, 4)

                ZStack {
                    RealmSealIconView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        size: sealSize,
                        showMistParticles: !watchCompact
                    )
                    .scaleEffect(retreat.spiritPulse != nil ? 1.06 : 1)
                    .animation(reduced ? nil : XiuxianMotion.tribulationPeak, value: retreat.spiritPulse)

                    if let pulse = retreat.spiritPulse {
                        Text("+\(Int(pulse))")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(store.majorRealm.primary)
                            .offset(y: -sealSize * 0.55)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var targetProgress: some View {
        if retreat.targetMinutes > 0 {
            let target = Double(retreat.targetMinutes * 60)
            VStack(spacing: 3) {
                ProgressView(value: min(1, max(0, retreat.elapsed / target)))
                    .tint(store.majorRealm.primary)
                    .accessibilityLabel("时长目标")
                if retreat.goalReached {
                    Label("已达成 \(retreat.targetMinutes) 分钟", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(store.majorRealm.primary)
                } else {
                    Text("还差 " + formattedElapsed(ceil(max(0, target - retreat.elapsed))))
                        .monospacedDigit()
                }
            }
            .font(.caption2)
        }
    }

    private var endControl: some View {
        Button { confirmEnd = true } label: {
            Text("结束").frame(minWidth: 44, minHeight: 32)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("结束训练并保存")
    }

    private var pauseControl: some View {
        Button {
            retreat.togglePause()
        } label: {
            Label(retreat.phase == .paused ? "继续" : "暂停",
                  systemImage: retreat.phase == .paused ? "play.fill" : "pause.fill")
        }
        .buttonStyle(.borderedProminent)
        .tint(retreat.phase == .paused ? Color.green : Color.orange)
    }

    private var metricsRow: some View {
        HStack(spacing: 8) {
            metricChip(title: "千卡", value: String(format: "%.0f", retreat.activeKcal))
            if let hr = retreat.heartRate {
                metricChip(title: "心率", value: String(format: "%.0f", hr))
            }

        }
        .font(.caption2)
    }

    private func metricChip(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - 收功

    private var sessionSummary: some View {
        VStack(spacing: 8) {
            Text(retreat.selectedActivity.rawValue)
            LabeledContent("有效时长", value: formattedElapsed(retreat.elapsed))
            targetProgress
            LabeledContent("活动能量", value: String(format: "%.0f 千卡", retreat.activeKcal))
            LabeledContent("本场灵力", value: String(format: "+%.1f", retreat.sessionSpiritGained))
                .foregroundStyle(store.majorRealm.primary)
            if let warning = store.persistenceWarning {
                Text(warning).font(.caption).foregroundStyle(.orange)
            }
        }
        .font(.subheadline.monospacedDigit())
    }

    private var completedView: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title)
                    .foregroundStyle(store.majorRealm.primary)
                Text("闭关圆满")
                    .font(.headline)
                Label("已保存到健康", systemImage: "checkmark.circle")
                    .font(.caption)
                sessionSummary
                Text("\(store.majorRealm.title) · \(store.minorStage.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("完成") {
                    retreat.resetToIdle()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(store.majorRealm.primary)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
        }
    }

    private func failedView(_ message: String) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Text("闭关中断")
                    .font(.headline)
                Text(CultivationUserFacingMessage.from(description: message))
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                if retreat.elapsed > 0 || retreat.sessionSpiritGained > 0 {
                    sessionSummary
                }
                Button("返回") {
                    retreat.resetToIdle()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(store.majorRealm.primary)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
        }
    }

    private var watchCompact: Bool {
        #if os(watchOS)
        true
        #else
        false
        #endif
    }

    private var sealSize: CGFloat {
        #if os(watchOS)
        48
        #else
        120
        #endif
    }

    private func formattedElapsed(_ interval: TimeInterval) -> String {
        let s = Int(interval) % 60
        let m = (Int(interval) / 60) % 60
        let h = Int(interval) / 3600
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        RetreatSessionView()
            .environmentObject(CultivationLocalStore.shared)
    }
}
#endif
