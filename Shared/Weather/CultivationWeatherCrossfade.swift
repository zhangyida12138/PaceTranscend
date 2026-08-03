import SwiftUI

/// 天气异象交叉淡入：kind 变化时 400–600ms crossfade；减弱动态效果瞬时切换。
public struct CultivationWeatherCrossfadeBackdrop: View {
    let kind: WeatherBackdropKind
    var accent: Color = Color(red: 0.55, green: 0.92, blue: 0.78)
    /// 冷启动首帧可关粒子动画，减轻 GPU。
    var animate: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayed: WeatherBackdropKind
    @State private var previous: WeatherBackdropKind?
    @State private var incomingOpacity: Double = 1

    public init(
        kind: WeatherBackdropKind,
        accent: Color = Color(red: 0.55, green: 0.92, blue: 0.78),
        animate: Bool = true
    ) {
        self.kind = kind
        self.accent = accent
        self.animate = animate
        _displayed = State(initialValue: kind)
    }

    public var body: some View {
        ZStack {
            if let previous {
                CultivationWeatherBackdrop(kind: previous, accent: accent, animate: animate)
                    .opacity(1 - incomingOpacity)
            }
            CultivationWeatherBackdrop(kind: displayed, accent: accent, animate: animate)
                .opacity(incomingOpacity)
        }
        .onChange(of: kind) { _, newKind in
            guard newKind != displayed else { return }
            if reduceMotion {
                previous = nil
                displayed = newKind
                incomingOpacity = 1
                return
            }
            previous = displayed
            displayed = newKind
            incomingOpacity = 0
            withAnimation(.easeInOut(duration: 0.5)) {
                incomingOpacity = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                previous = nil
            }
        }
    }
}
