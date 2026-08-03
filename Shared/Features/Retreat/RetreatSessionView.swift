import SwiftUI

/// 闭关修炼全屏界面（iPhone / Apple Watch 共用）。
public struct RetreatSessionView: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var retreat = RetreatWorkoutController()

    public init() {}

    public var body: some View {
        Group {
            switch retreat.phase {
            case .idle, .preparing:
                selectionView
            case .active:
                activeRetreatView
            case .ending:
                ProgressView("收功中…")
            case .completed:
                completedView
            case .failed(let message):
                failedView(message)
            }
        }
        .navigationTitle("闭关修炼")
        #if os(iOS) || os(watchOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .cultivationNavigationBack()
    }

    // MARK: - 选功

    private var selectionView: some View {
        #if os(iOS)
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    Text("择一门功法，开启闭关。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Text("实时闭关依赖手表体能训练，请在 Apple Watch 上操作。")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    activityList
                }
                .padding()
            }

            VStack(spacing: 10) {
                if retreat.phase == .preparing {
                    ProgressView("开阵中…")
                } else {
                    Button {
                        Task { await retreat.startRetreat() }
                    } label: {
                        Text("开始闭关")
                    }
                    .buttonStyle(CultivationPrimaryButtonStyle(accent: store.majorRealm.primary))
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(CultivationChrome.ink.opacity(0.92))
        }
        #else
        ScrollView {
            VStack(spacing: 16) {
                Text("择一门功法，开启闭关。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                activityList

                if retreat.phase == .preparing {
                    ProgressView("开阵中…")
                } else {
                    Button {
                        Task { await retreat.startRetreat() }
                    } label: {
                        Text("开始闭关")
                    }
                    .buttonStyle(CultivationPrimaryButtonStyle(accent: store.majorRealm.primary, compact: true))
                }
            }
            .padding()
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
            }
        }
    }

    // MARK: - 修炼中

    private var activeRetreatView: some View {
        ScrollView {
            VStack(spacing: watchCompact ? 8 : 14) {
                Label("洗髓中", systemImage: CultivationStatusTag.refining.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.majorRealm.primary)

                ZStack {
                    RealmSealIconView(
                        major: store.majorRealm,
                        minor: store.minorStage,
                        size: sealSize,
                        showMistParticles: !watchCompact
                    )
                    .scaleEffect(retreat.spiritPulse != nil ? 1.06 : 1)
                    .animation(XiuxianMotion.tribulationPeak, value: retreat.spiritPulse)

                    if let pulse = retreat.spiritPulse {
                        Text("+\(Int(pulse))")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(store.majorRealm.primary)
                            .offset(y: -sealSize * 0.55)
                            .transition(.scale.combined(with: .opacity))
                    }
                }

                Text(retreat.selectedActivity.rawValue)
                    .font(.headline)

                Text(formattedElapsed(retreat.elapsed))
                    .font(.system(.title3, design: .rounded).monospacedDigit())

                metricsRow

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

                Button("收功", role: .destructive) {
                    Task { await retreat.endRetreat() }
                }
                .buttonStyle(.bordered)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
        }
    }

    private var metricsRow: some View {
        HStack(spacing: 8) {
            metricChip(title: "千卡", value: String(format: "%.0f", retreat.activeKcal))
            if let hr = retreat.heartRate {
                metricChip(title: "心率", value: String(format: "%.0f", hr))
            }
            metricChip(title: "修为", value: "\(Int(store.experience))")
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

    private var completedView: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title)
                    .foregroundStyle(store.majorRealm.primary)
                Text("闭关圆满")
                    .font(.headline)
                Text("本场吸纳灵力 \(Int(retreat.sessionSpiritGained))")
                    .font(.subheadline)
                Text("\(store.majorRealm.title) · \(store.minorStage.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("继续修行") {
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
