import SwiftUI
import HealthKit

private let sunrise = Color(red: 1, green: 0.83, blue: 0.53)

/// 归一化坐标的山水路线。绘制只依赖里程，表端不运行逐帧动画。
struct JourneyLandscape: View {
    let journey: MountainJourney
    var showTrail = true
    var scene: Int = 0

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x*w, y: y*h) }
            func disk(_ p: CGPoint, _ radius: CGFloat, _ color: Color) {
                let box = CGRect(x: p.x-radius, y: p.y-radius, width: radius*2, height: radius*2)
                context.fill(Path(ellipseIn: box), with: .color(color))
            }
            let night = scene == 3 || scene == 4
            let light: Color = night ? .white : sunrise
            let sky = Gradient(colors: night
                ? [Color(red: 0.045, green: 0.07, blue: 0.2), Color(red: 0.19, green: 0.32, blue: 0.52), .mint]
                : [Color(red: 0.06, green: 0.18, blue: 0.22), Color(red: 0.39, green: 0.56, blue: 0.55), sunrise])
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(sky, startPoint: .zero, endPoint: point(0, 0.84)))
            let sun = point(0.71 + 0.09*sin(CGFloat(scene)), 0.26 + 0.04*sin(CGFloat(scene)*2))
            disk(sun, h*0.19, light.opacity(0.08))
            disk(sun, h*0.135, light.opacity(0.16))
            disk(sun, h*0.10, light)
            for i in 0..<16 {
                disk(point(CGFloat((i*37+3)%98)/100, CGFloat((i*i*7+5)%26)/100), h*0.003, .white.opacity(0.6))
            }
            for layer in 0..<4 {
                var ridge = Path()
                ridge.move(to: point(0,1))
                for index in 0...120 {
                    let x = CGFloat(index)/120
                    let t = x*11 + CGFloat(layer)*2.06 + CGFloat(scene)*1.29
                    let detail = sin(4.7*t)*0.023 + sin(12*t)*0.009
                    let y = 0.48 + CGFloat(layer)*0.125 + sin(t)*0.104 + sin(t*2.25)*0.052 + detail
                    ridge.addLine(to: point(x, y))
                }
                ridge.addLine(to: point(1,1))
                ridge.closeSubpath()
                let tint = [Color(red: 0.33, green: 0.49, blue: 0.49), Color(red: 0.19, green: 0.37, blue: 0.39), Color(red: 0.09, green: 0.26, blue: 0.29), Color(red: 0.04, green: 0.15, blue: 0.18)][layer]
                let mist = Gradient(colors: [tint, tint.opacity(0.65)])
                context.fill(ridge, with: .linearGradient(mist, startPoint: point(0, 0.45), endPoint: point(0, 1)))
            }
            guard showTrail else { return }
            let dots = [point(0.05,0.93), point(0.18,0.82), point(0.41,0.87), point(0.63,0.76), point(0.87,0.81), point(0.78,0.56), point(0.52,0.61), point(0.24,0.52), point(0.37,0.30)]
            for i in 1..<dots.count {
                let a = dots[i-1], b = dots[i]
                var path = Path()
                path.move(to: a)
                path.addCurve(to: b, control1: CGPoint(x: (a.x+b.x)/2, y: a.y), control2: CGPoint(x: (a.x+b.x)/2, y: b.y))
                context.stroke(path, with: .color(.white.opacity(0.58)), style: StrokeStyle(lineWidth: h*0.008, dash: [3,4]))
                let part = i <= journey.unlocked ? 1.0 : i == journey.unlocked+1 ? journey.fraction : 0
                if part > 0 {
                    context.stroke(path.trimmedPath(from: 0, to: part), with: .color(sunrise), lineWidth: h*0.014)
                }
            }
            for (i, p) in dots.enumerated() where i > 0 {
                if i == max(1, journey.unlocked) { disk(p, h*0.059, sunrise.opacity(0.30)) }
                disk(p, h*0.033, .white.opacity(0.9))
                disk(p, h*0.026, CultivationChrome.ink)
                if i <= journey.unlocked { disk(p, h*0.02, sunrise) }
            }
        }
        .accessibilityHidden(true)
    }
}

struct MountainJourneyView: View {
    @Environment(\.scenePhase) private var phase
    @State private var offset = 0
    @State private var now = Date()
    @State private var loaded: JourneyRequest?
    @State private var data: MountainJourney?
    @State private var error = false
    private struct JourneyRequest: Equatable {
        let offset: Int
        let now: Date
    }

    var body: some View {
        let request = JourneyRequest(offset: offset, now: now)
        let month = JourneyMonth(now: now, monthsAgo: offset)
        ScrollView {
            VStack(spacing: 12) {
                if let date = month.dates.first {
                    HStack {
                        Button { offset += 1 } label: {
                            Image(systemName: "chevron.left").frame(width: 44, height: 44)
                        }
                        .disabled(offset >= JourneyMonth.maxOffset)
                        .accessibilityLabel("上个月")
                        Spacer(minLength: 0)
                        Text(date, format: .dateTime.year().month())
                            .font(.headline).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                        Spacer(minLength: 0)
                        Button { offset -= 1 } label: {
                            Image(systemName: "chevron.right").frame(width: 44, height: 44)
                        }
                        .disabled(offset == 0)
                        .accessibilityLabel("下个月")
                    }
                    .buttonStyle(.plain)
                    if offset > 0 {
                        Button("回到本月") { offset = 0; now = Date() }.font(.caption)
                    }
                }
                if loaded?.offset != offset || (loaded != request && data == nil) {
                    ProgressView("展开山河…").frame(minHeight: 120)
                } else if let data {
                    JourneyJournal(journey: data, month: month)
                        .id(month.dates.first)
                } else {
                    Image(systemName: "mountain.2").font(.title).foregroundStyle(sunrise)
                    Text(error ? "暂时无法读取步数" : "这个月还没有步数记录")
                    Text("请检查健康中的步数记录与读取权限，或查看其他月份。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if loaded == request {
                    Button { now = Date() } label: { Label("重新读取", systemImage: "arrow.clockwise") }
                        .frame(minHeight: 44)
                }
                Text("每月重启旅程。印记随这台设备的健康步数更新，不消耗灵力，也不记录位置。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            #if !os(watchOS)
            .padding(.horizontal)
            #endif
            .padding(.bottom)
        }
        .navigationTitle("山海行纪")
        .background(CultivationChrome.ink.ignoresSafeArea())
        .tint(sunrise)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = Date() }
        .onChange(of: phase) { _, value in if value == .active { now = Date() } }
        .task(id: request) {
            guard request != loaded else { return }
            do {
                let days = try await HealthKitAsyncQueries.practiceDays(.steps, store: HKHealthStore(), dates: month.dates, end: month.end)
                guard !Task.isCancelled else { return }
                data = days.contains { $0.value != nil } ? MountainJourney(days: days) : nil
                error = false
            } catch {
                guard !Task.isCancelled else { return }
                data = nil
                self.error = true
            }
            loaded = request
        }
    }
}

struct JourneyJournal: View {
    let journey: MountainJourney
    let month: JourneyMonth
    @State private var selection: JourneyStop?
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let stop = selection ?? journey.current ?? JourneyStop.route[0]
        VStack(alignment: .leading, spacing: 14) {
            JourneyLandscape(journey: journey)
                .aspectRatio(1.6, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .topLeading) {
                    Text("\(journey.unlocked) / \(JourneyStop.route.count) 印")
                        .font(.caption.bold()).padding(8)
                        .background(.black.opacity(0.45), in: Capsule()).padding(6)
                }

            Text("\(journey.steps) 步").font(.title2.bold().monospacedDigit())
            if let next = journey.next {
                Text("距\(next.name)还差 \(next.steps - journey.steps) 步")
                    .font(.subheadline)
                PracticeBar(ratio: journey.fraction, accent: sunrise)
                    .frame(height: 6)
                    .accessibilityElement()
                    .accessibilityLabel("前往" + next.name)
                    .accessibilityValue(Text(journey.fraction, format: .percent.precision(.fractionLength(0))))
            } else {
                Label("八印齐聚 · 山海圆满", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(sunrise)
            }
            Text("沿途印记").font(.headline)
            #if os(watchOS)
            let index = JourneyStop.route.firstIndex(of: stop) ?? 0
            HStack {
                Button { selection = JourneyStop.route[max(0, index - 1)] } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .disabled(index == 0)
                .accessibilityLabel("上一枚印记")
                Spacer(minLength: 0)
                Text("\(index + 1) / \(JourneyStop.route.count)").font(.caption.monospacedDigit())
                Spacer(minLength: 0)
                Button { selection = JourneyStop.route[min(JourneyStop.route.count - 1, index + 1)] } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .disabled(index == JourneyStop.route.count - 1)
                .accessibilityLabel("下一枚印记")
            }
            .buttonStyle(.plain)
            #else
            LazyVGrid(columns: [GridItem(.adaptive(minimum: size.isAccessibilitySize ? 124 : 68), spacing: 6)], spacing: 10) {
                ForEach(JourneyStop.route) { item in
                    let earned = journey.steps >= item.steps
                    Button { selection = item } label: {
                        VStack(spacing: 6) {
                            Image(systemName: earned ? item.icon : "lock.fill")
                                .font(.title3)
                                .frame(width: 42, height: 42)
                                .background(earned ? sunrise.opacity(0.15) : Color.white.opacity(0.05), in: Circle())
                                .overlay(Circle().stroke(item == stop ? sunrise : .clear, lineWidth: 1.5))
                            Text(item.name).font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(earned ? sunrise : Color.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.name)
                    .accessibilityValue(earned ? "已收集" : "尚未收集")
                    .accessibilityAddTraits(item == stop ? .isSelected : [])
                }
            }
            #endif
            VStack(alignment: .leading, spacing: 8) {
                Label(stop.name, systemImage: stop.icon)
                    .font(.headline).foregroundStyle(sunrise)
                Text("月累计 \(stop.steps) 步").font(.caption).foregroundStyle(.secondary)
                if journey.steps >= stop.steps {
                    Text(stop.verse).font(.body).lineSpacing(4)
                    #if os(iOS)
                    NavigationLink {
                        JourneyPostcardView(stop: stop)
                    } label: {
                        Label("制作行纪明信片", systemImage: "photo.on.rectangle.angled").frame(minHeight: 44)
                    }
                    #endif
                } else {
                    Text("还差 \(stop.steps - journey.steps) 步解锁此篇。").font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cultivationInsetCard()
            #if !os(watchOS)
            JourneyCalendar(journey: journey, blanks: month.leadingBlanks)
            #endif
        }
    }
}

#if !os(watchOS)
private struct JourneyCalendar: View {
    let journey: MountainJourney
    let blanks: Int
    @State private var picked: Date?
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("足迹日历").font(.headline)
            if let best = journey.bestDay, let count = best.value {
                Text("最高 \(count) 步 · 最长连续行走 \(journey.longestRun) 天")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if size.isAccessibilitySize {
                ForEach(journey.days) { day in
                    Text(description(day))
                }
            } else {
                let selected = picked ?? journey.days.last?.date
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 4) {
                    ForEach(["一","二","三","四","五","六","日"], id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                    ForEach(0..<blanks, id: \.self) { _ in Color.clear.frame(height: 1) }
                    ForEach(journey.days) { day in
                        let tint = min(1, Double(day.value ?? 0)/10000)
                        Button { picked = day.date } label: {
                            VStack(spacing: 2) {
                                Text(day.date, format: .dateTime.day()).font(.caption.monospacedDigit())
                                if day.value == nil {
                                    Text("–").font(.caption2)
                                } else {
                                    Capsule().fill(sunrise).frame(width: 2 + 18*tint, height: 3)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.mint.opacity(0.04 + tint*0.26), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected == day.date ? sunrise : .clear))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(description(day))
                        .accessibilityAddTraits(selected == day.date ? .isSelected : [])
                    }
                }
                if let day = journey.days.first(where: { $0.date == selected }) {
                    Text(description(day)).font(.subheadline)
                }
                Text("轻点日期查步数。短条越长代表步数越多，横线表示暂无记录。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func description(_ day: PracticeDay) -> String {
        day.date.formatted(.dateTime.month().day()) + " · " + (day.value.map { "\($0.formatted()) 步" } ?? "暂无记录")
    }
}
#endif

#if os(iOS)
private struct JourneyPostcardView: View {
    let stop: JourneyStop
    @State private var image: Image?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let image {
                    image.resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 18))
                        .accessibilityLabel(stop.name + "。" + stop.verse)
                    Text("明信片只含山水、印记和故事，不含日期、步数或姓名。")
                        .font(.footnote).foregroundStyle(.secondary)
                    ShareLink(item: image, preview: SharePreview(stop.name, image: image)) {
                        Label("分享明信片", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent).foregroundStyle(CultivationChrome.ink)
                } else if failed {
                    Text("暂时无法生成明信片")
                    Button("重试") { render() }
                } else {
                    ProgressView()
                }
            }.padding()
        }
        .navigationTitle("行纪明信片")
        .background(CultivationChrome.ink.ignoresSafeArea())
        .task { if image == nil { render() } }
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: JourneyPostcard(stop: stop))
        renderer.scale = 3
        if let result = renderer.uiImage { image = Image(uiImage: result) } else { failed = true }
    }
}
#endif

#if !os(watchOS)
struct JourneyPostcard: View {
    let stop: JourneyStop

    var body: some View {
        VStack(spacing: 0) {
            JourneyLandscape(journey: MountainJourney(days: []), showTrail: false, scene: JourneyStop.route.firstIndex(of: stop) ?? 0)
                .frame(height: 245)
                .overlay(alignment: .topLeading) {
                    Text("步履飞升   /   山海行纪").font(.system(size: 13, weight: .medium))
                        .tracking(2).padding(24)
                }
            VStack(spacing: 18) {
                Image(systemName: stop.icon).font(.system(size: 28))
                    .frame(width: 64, height: 64)
                    .background(CultivationChrome.ink, in: Circle())
                    .overlay(Circle().stroke(sunrise)).foregroundStyle(sunrise)
                Text(stop.name).font(.system(size: 32, weight: .semibold, design: .serif)).tracking(6)
                Text(stop.verse).font(.system(size: 17, design: .serif)).lineSpacing(8)
                    .multilineTextAlignment(.center).padding(.horizontal, 30)
            }
            .padding(.top, -32)
            Spacer()
        }
        .frame(width: 360, height: 510)
        .foregroundStyle(Color.white)
        .background(CultivationChrome.ink)
    }
}
#endif
