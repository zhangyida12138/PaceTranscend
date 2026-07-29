import SwiftUI

#if os(iOS)
import UIKit

/// 自定义返回按钮后系统会关掉侧滑；此修饰符重新启用从左缘右滑返回。
private struct InteractivePopGestureEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    private final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            guard let nav = navigationController else { return }
            nav.interactivePopGestureRecognizer?.isEnabled = true
            nav.interactivePopGestureRecognizer?.delegate = self
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
#endif

public extension View {
    /// 左上角显示「返回」，并支持边缘右滑返回上一级。
    func cultivationNavigationBack() -> some View {
        #if os(iOS)
        modifier(CultivationNavigationBackModifier())
        #elseif os(watchOS)
        self.navigationBarBackButtonHidden(false)
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct CultivationNavigationBackModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("返回")
                        }
                    }
                }
            }
            .background(InteractivePopGestureEnabler())
    }
}
#endif
