import Foundation

#if canImport(WidgetKit)
import WidgetKit
#endif

public enum CultivationWidgetReloader {
    public static let complicationKind = "CultivationComplication"

    public static func reloadComplications() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
        #endif
    }
}
