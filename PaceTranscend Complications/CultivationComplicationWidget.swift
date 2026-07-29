import SwiftUI
import WidgetKit

struct CultivationComplicationEntry: TimelineEntry {
    let date: Date
    let state: CultivationWidgetState
}

struct CultivationComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> CultivationComplicationEntry {
        CultivationComplicationEntry(date: .now, state: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (CultivationComplicationEntry) -> Void) {
        completion(CultivationComplicationEntry(date: .now, state: CultivationWidgetStateReader.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CultivationComplicationEntry>) -> Void) {
        let state = CultivationWidgetStateReader.load()
        let entry = CultivationComplicationEntry(date: .now, state: state)
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct CultivationComplicationWidget: Widget {
    let kind = CultivationWidgetReloader.complicationKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CultivationComplicationProvider()) { entry in
            CultivationComplicationEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("灵气修为")
        .description("当前境界与距离圆满的灵气百分比。")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryCorner,
            .accessoryInline,
            .accessoryRectangular
        ])
    }
}

struct CultivationComplicationEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CultivationComplicationEntry

    private var state: CultivationWidgetState { entry.state }
    private var realm: MajorRealm { MajorRealm.clampedMajor(state.major) }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circularView
        case .accessoryCorner:
            cornerView
        case .accessoryInline:
            Text(state.inlineText)
        case .accessoryRectangular:
            rectangularView
        default:
            circularView
        }
    }

    private var circularView: some View {
        Gauge(value: gaugeValue) {
            Image(systemName: state.symbolName)
        } currentValueLabel: {
            Text(state.compactPercentText)
                .font(.caption2.weight(.semibold))
        }
        .gaugeStyle(.accessoryCircular)
        .tint(realm.primary)
    }

    private var cornerView: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(alignment: .leading, spacing: 0) {
                Text(state.compactPercentText)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                Text(state.awaitingTribulation ? "劫" : "%")
                    .font(.caption2)
            }
        }
        .widgetLabel {
            Text(state.majorTitle)
        }
    }

    private var rectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Image(systemName: state.symbolName)
                    .foregroundStyle(realm.primary)
                Text("\(state.majorTitle) · \(state.minorTitle)")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            if state.awaitingTribulation {
                Text("圆满待劫")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView(value: gaugeValue)
                    .tint(realm.primary)
                Text("灵气 \(state.progressPercent)%")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var gaugeValue: Double {
        state.awaitingTribulation ? 1 : Double(state.progressPercent) / 100.0
    }
}

#if DEBUG
#Preview(as: .accessoryCircular) {
    CultivationComplicationWidget()
} timeline: {
    CultivationComplicationEntry(date: .now, state: .placeholder)
}

#Preview(as: .accessoryRectangular) {
    CultivationComplicationWidget()
} timeline: {
    CultivationComplicationEntry(date: .now, state: .placeholder)
}
#endif
