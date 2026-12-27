import SwiftUI
import HealthKit

struct ActivitySources: View {
    let metrics: CultivationDayMetrics
    let accent: Color
    @State var expanded = false

    var body: some View {
        let sources = ActivitySpiritBreakdown(ActiveSpiritInputs(
            activeKcal: metrics.activeKcal, exerciseMinutes: metrics.exerciseMinutes, steps: metrics.steps
        ))
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 10) {
                if PracticeMetric.energy.reading(metrics) != nil {
                    source(.energy, sources.energy, sources.total, .orange)
                }
                if PracticeMetric.exercise.reading(metrics) != nil {
                    source(.exercise, sources.exercise, sources.total, .mint)
                }
                if PracticeMetric.steps.reading(metrics) != nil {
                    source(.steps, sources.walking, sources.total, .cyan)
                }
                if metrics.steps > 0 {
                    let remaining = ActivitySpiritBreakdown.stepsRemaining(Int(metrics.steps))
                    Text("再走 \(remaining) 步，基础灵力 +\(ActivitySpiritBreakdown.stepReward)")
                        .foregroundStyle(accent)
                }
                Text("按今日活动读数估算，不含日修、倍率和奇遇。实际到账以修为进度为准。")
                    .foregroundStyle(.secondary)
            }
            .font(.footnote)
            .padding(.vertical, 6)
        } label: {
            HStack {
                Label("活动基础灵力", systemImage: "sparkles")
                Spacer()
                Text(sources.total, format: .number.precision(.fractionLength(0...1)))
                    .monospacedDigit().foregroundStyle(accent)
            }
            .frame(minHeight: 44)
            .font(.subheadline.weight(.medium))
        }
        .tint(accent)
    }

    private func source(_ metric: PracticeMetric, _ amount: Double, _ total: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            HStack {
                Label(metric.rawValue, systemImage: metric.icon)
                Spacer()
                Text(amount, format: .number.precision(.fractionLength(0...1))).monospacedDigit()
            }
            PracticeBar(ratio: total > 0 ? amount / total : 0, accent: color)
                .frame(height: 5)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PracticePanel: View {
    let metrics: CultivationDayMetrics?
    let accent: Color
    @AppStorage("practice.metric") private var metric = PracticeMetric.steps
    @AppStorage("practice.steps") private var steps = 6000
    @AppStorage("practice.exercise") private var exercise = 30
    @AppStorage("practice.energy") private var energy = 300
    @State private var edit = false

    private var target: Binding<Int> {
        switch metric {
        case .steps: $steps
        case .exercise: $exercise
        case .energy: $energy
        }
    }

    var body: some View {
        let goal = max(1, target.wrappedValue)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("今日目标", systemImage: metric.icon)
                    .font(.headline)
                Spacer()
                Button { edit.toggle() } label: {
                    Label(edit ? "完成" : "调整", systemImage: edit ? "checkmark" : "slider.horizontal.3")
                        .font(.subheadline)
                        .frame(minHeight: 44)
                }
                .foregroundStyle(accent)
                .buttonStyle(.plain)
            }
            if edit {
                Picker("目标类型", selection: $metric) {
                    ForEach(PracticeMetric.allCases) { item in Text(item.rawValue).tag(item) }
                }
                .pickerStyle(.segmented)
                Stepper("每天 \(goal) \(metric.unit)", value: target, in: metric.range, step: metric.increment)
                Text("目标自动保存在这台手机上，不影响灵力结算。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let metrics, let value = metric.reading(metrics) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        amount(value, goal)
                        Spacer()
                        remaining(value, goal)
                    }
                    VStack(alignment: .leading) {
                        amount(value, goal)
                        remaining(value, goal)
                    }
                }
                let ratio = min(1, Double(value) / Double(goal))
                PracticeBar(ratio: ratio, accent: accent)
                    .frame(height: 8)
                    .accessibilityElement()
                    .accessibilityLabel(metric.rawValue + "目标")
                    .accessibilityValue(Text(ratio, format: .percent.precision(.fractionLength(0))))
            } else {
                Text("今日目标 \(goal) \(metric.unit) · 暂无读数").font(.subheadline).foregroundStyle(.secondary)
            }
            if let metrics, metrics.steps > 0 || metrics.exerciseMinutes > 0 || metrics.activeKcal > 0 {
                Divider()
                ActivitySources(metrics: metrics, accent: accent)
            }
            NavigationLink {
                PracticeWeek(initial: metric, goals: [.steps: steps, .exercise: exercise, .energy: energy], accent: accent)
            } label: {
                HStack {
                    Label("近七天趋势", systemImage: "chart.bar.fill")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .cultivationInsetCard()
    }

    private func amount(_ value: Int, _ goal: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value, format: .number).font(.title.bold())
            Text("/ \(goal) \(metric.unit)").font(.subheadline).foregroundStyle(.secondary)
        }
        .monospacedDigit()
    }

    @ViewBuilder private func remaining(_ value: Int, _ goal: Int) -> some View {
        if value >= goal {
            Label("已达成", systemImage: "checkmark.circle.fill").foregroundStyle(accent)
        } else {
            Text("还差 \(goal - value) \(metric.unit)").foregroundStyle(.secondary)
        }
    }
}

struct PracticePeriodPicker: View {
    let period: PracticePeriod
    @Binding var weeksAgo: Int
    let refresh: () -> Void

    var body: some View {
        HStack {
            Button { weeksAgo += 1 } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("前七天")
            .disabled(weeksAgo >= PracticePeriod.maxOffset)
            Spacer()
            if let first = period.dates.first, let last = period.dates.last {
                let range = Text(first..<last, format: .interval.year().month().day())
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                if weeksAgo > 0 {
                    Button {
                        weeksAgo = 0
                        refresh()
                    } label: {
                        VStack(spacing: 3) {
                            range.foregroundStyle(.primary)
                            Text("回到最近七天").font(.caption)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                } else {
                    range
                }
            }
            Spacer()
            Button { weeksAgo -= 1 } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .accessibilityLabel("后七天")
            .disabled(weeksAgo == 0)
        }
    }
}

private struct PracticeWeek: View {
    let goals: [PracticeMetric: Int]
    let accent: Color
    @State private var metric: PracticeMetric
    @State private var days: [PracticeDay] = []
    @State private var chosen: Date?
    @State private var loading = true
    @State private var failed = false
    @State private var weeksAgo = 0
    @State private var anchor = Date()
    @Environment(\.scenePhase) private var phase

    private struct Request: Equatable {
        let metric: PracticeMetric
        let period: PracticePeriod
        let refreshedAt: Date
    }

    init(initial: PracticeMetric, goals: [PracticeMetric: Int], accent: Color) {
        _metric = State(initialValue: initial)
        self.goals = goals
        self.accent = accent
    }

    var body: some View {
        let period = PracticePeriod(now: anchor, weeksAgo: weeksAgo)
        let request = Request(metric: metric, period: period, refreshedAt: anchor)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Picker("趋势指标", selection: $metric) {
                    ForEach(PracticeMetric.allCases) { m in Text(m.rawValue).tag(m) }
                }.pickerStyle(.segmented)
                PracticePeriodPicker(period: period, weeksAgo: $weeksAgo) { anchor = Date() }
                    .tint(accent)
                if loading {
                    ProgressView("读取记录…").frame(maxWidth: .infinity, minHeight: 180)
                } else if failed || days.allSatisfy({ $0.value == nil }) {
                    ContentUnavailableView {
                        Label(failed ? "暂时无法读取" : "暂无记录", systemImage: "chart.bar")
                    } description: {
                        Text("请确认健康中有此项数据，且已允许步履飞升读取。")
                    } actions: {
                        Button("重新读取") { anchor = Date() }
                    }
                } else {
                    PracticeChart(metric: metric, goal: max(1, goals[metric] ?? 1), accent: accent, days: days, chosen: $chosen)
                }
                Text("日均值只统计有记录的日期，达标天数按当前目标回看。")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }
        .navigationTitle("每周趋势")
        .background(CultivationChrome.ink.ignoresSafeArea())
        .toolbar {
            Button { anchor = Date() } label: { Label("重新读取", systemImage: "arrow.clockwise") }
                .disabled(loading)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in anchor = Date() }
        .onChange(of: phase) { _, phase in
            if phase == .active { anchor = Date() }
        }
        .task(id: request) {
            loading = true
            failed = false
            let previousChoice = chosen
            days = []
            do {
                let result = try await HealthKitAsyncQueries.practiceDays(request.metric, store: HKHealthStore(), period: request.period)
                guard !Task.isCancelled else { return }
                days = result
                chosen = days.first(where: { $0.date == previousChoice })?.date
                    ?? days.last(where: { $0.value != nil })?.date
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
            loading = false
        }
    }

}

struct PracticeChart: View {
    let metric: PracticeMetric
    let goal: Int
    let accent: Color
    let days: [PracticeDay]
    @Binding var chosen: Date?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let summary = PracticeDay.summary(days, goal: goal)
        let peak = max(goal, days.compactMap(\.value).max() ?? 0)
        return VStack(alignment: .leading, spacing: 16) {
            Text("日均 \(summary.average) \(metric.unit)").font(.title2.bold())
            Text("有记录 \(summary.count) 天 · 达标 \(summary.reached) 天")
                .font(.subheadline).foregroundStyle(.secondary)
            if !textSize.isAccessibilitySize {
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(days) { day in
                        Button { chosen = day.date } label: {
                            VStack(spacing: 8) {
                                ZStack(alignment: .bottom) {
                                    Capsule().fill(.white.opacity(0.06)).frame(width: 18, height: 130)
                                    if let v = day.value {
                                        Capsule().fill(v >= goal ? accent : CultivationChrome.gold)
                                            .frame(width: 18, height: max(2, 130 * CGFloat(v) / CGFloat(peak)))
                                    } else {
                                        Text("—").foregroundStyle(.secondary)
                                    }
                                }
                                Text(day.date, format: .dateTime.day()).font(.caption.monospacedDigit())
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .contentShape(Rectangle())
                            .background(chosen == day.date ? accent.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(day.date.formatted(date: .abbreviated, time: .omitted))
                        .accessibilityValue(description(day))
                        .accessibilityAddTraits(chosen == day.date ? .isSelected : [])
                    }
                }
                .overlay(alignment: .top) {
                    GeometryReader { proxy in
                        Path { path in
                            path.move(to: .zero)
                            path.addLine(to: CGPoint(x: proxy.size.width, y: 0))
                        }
                        .stroke(accent.opacity(0.65), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    .frame(height: 1)
                    .offset(y: 8 + 130 * (1 - CGFloat(goal) / CGFloat(peak)))
                    .allowsHitTesting(false)
                }
                if let selected = days.first(where: { $0.date == chosen }) {
                    LabeledContent(selected.date.formatted(.dateTime.month().day()), value: description(selected))
                }
            } else {
                ForEach(days) { day in
                    VStack(alignment: .leading) {
                        Text(day.date, format: .dateTime.month().day())
                        Text(description(day)).foregroundStyle(.secondary)
                    }
                }
            }
            Label("每日目标 \(goal) \(metric.unit)", systemImage: "checkmark.circle").foregroundStyle(accent)
            if !textSize.isAccessibilitySize {
                Text("轻点日期查看当天记录，虚线表示目标。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .cultivationInsetCard()
    }

    private func description(_ day: PracticeDay) -> String {
        guard let v = day.value else { return "暂无记录" }
        return "\(v) \(metric.unit)" + (v >= goal ? " · 已达标" : "")
    }
}

struct RealmAtlas: View {
    @ObservedObject var store: CultivationLocalStore
    @Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("已解锁 \(store.major) / \(CultivationCurve.maxMajor) 境")
                    .font(.headline).foregroundStyle(CultivationChrome.gold)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: textSize.isAccessibilitySize ? 250 : 142), spacing: 14)], spacing: 18) {
                    ForEach(MajorRealm.allCases, id: \.rawValue) { realm in
                        NavigationLink {
                            detail(realm)
                        } label: {
                            VStack(spacing: 8) {
                                portrait(realm)
                                Text(realm.title).font(.headline)
                                Text(realm.rawValue == store.major ? "当前 · " + store.minorStage.title : realm.rawValue < store.major ? "已修成" : "尚未解锁")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }.padding()
        }
        .navigationTitle("十二境图鉴")
        .background(CultivationChrome.ink.ignoresSafeArea())
    }

    private func portrait(_ realm: MajorRealm) -> some View {
        Rectangle().fill(realm.primary.opacity(0.09)).aspectRatio(2.0 / 3, contentMode: .fit)
            .overlay {
                if realm.rawValue <= store.major {
                    Image(realm.fashiImageName).resizable().scaledToFit()
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: realm.symbolName).font(.largeTitle).foregroundStyle(realm.primary)
                        Image(systemName: "lock.fill").foregroundStyle(.secondary)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(realm.primary.opacity(realm.rawValue == store.major ? 1 : 0.2), lineWidth: 2) }
            .accessibilityHidden(true)
    }

    private func detail(_ realm: MajorRealm) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                portrait(realm).frame(maxWidth: 320).frame(maxWidth: .infinity)
                if let challenge = TribulationChallenge.whenBreakingFrom(major: realm.rawValue) {
                    Label("突破本境 · " + challenge.name, systemImage: "cloud.bolt.fill").font(.headline)
                    Text(challenge.subtitle)
                    Text("圆满后通过此劫，进入" + MajorRealm.clampedMajor(realm.rawValue + 1).title)
                        .foregroundStyle(.secondary)
                } else {
                    Text("最终境界 · 圆满后无需渡劫")
                }
            }.padding()
        }
        .navigationTitle(realm.title)
        .background(CultivationChrome.ink.ignoresSafeArea())
    }
}
