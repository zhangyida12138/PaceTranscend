import SwiftUI

/// 双端连接状态与按需展开的配对诊断。
public struct CultivationSyncStatusBanner: View {
    @ObservedObject private var companion = CultivationCompanionSync.shared
    @State private var detailsVisible = false
    @State private var reconciling = false
    var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 6) {
            Button {
                detailsVisible.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: companion.companionLinkHealthy ? "checkmark.circle" : "circle.dashed")
                        .foregroundStyle(companion.companionLinkHealthy ? CultivationChrome.mentalBoost : Color.orange)
                    Text(companion.companionLinkHealthy ? "已与配对设备同步" : "设备同步设置")
                    Spacer(minLength: 0)
                    Image(systemName: detailsVisible ? "chevron.up" : "chevron.down")
                }
                .font(compact ? .caption2 : .subheadline)
                .frame(minHeight: compact ? 32 : 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(detailsVisible ? "已展开" : "已折叠")
            if detailsVisible {
                if let time = companion.lastSuccessfulSyncAt {
                    Text("上次同步 \(time, style: .relative)前").font(.caption)
                }
                #if DEBUG
                Text(companion.diagnosticLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                #else
                Text(companion.isCompanionSyncEnabled ? "打开两端应用可以立即同步进度。" : "请在配对设备上安装并打开步履飞升。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #endif
                Button(reconciling ? "同步中…" : "同步修为") {
                    reconciling = true
                    Task {
                        await companion.reconcileWithCompanion()
                        reconciling = false
                    }
                }
                .disabled(reconciling || !companion.isCompanionSyncEnabled)
                .buttonStyle(CultivationSecondaryButtonStyle(accent: CultivationChrome.gold))
            }
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 6 : 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous)
                .fill(CultivationChrome.ink.opacity(0.72))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous)
                        .strokeBorder(
                            companion.companionLinkHealthy
                                ? CultivationChrome.mentalBoost.opacity(0.45)
                                : Color.orange.opacity(0.45),
                            lineWidth: 1
                        )
                }
        }
        .environment(\.colorScheme, .dark)
    }
}
