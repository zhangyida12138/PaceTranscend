import Foundation

/// 将系统/HealthKit 错误转成用户可读文案，不暴露英文错误码。
public enum CultivationUserFacingMessage {
    public static func from(_ error: Error) -> String {
        from(description: error.localizedDescription, nsError: error as NSError)
    }

    public static func from(description raw: String, nsError: NSError? = nil) -> String {
        let text = raw.lowercased()
        let domain = nsError?.domain ?? ""
        let code = nsError?.code ?? 0

        if text.contains("authorization not determined")
            || text.contains("not determined")
            || (domain == "com.apple.healthkit" && code == 5)
        {
            return "尚未沟通灵脉，请先点「沟通灵脉」授权"
        }
        if text.contains("authorization") && (text.contains("denied") || text.contains("not authorized"))
            || text.contains("sharingdenied")
        {
            return "健康权限未开启，请在「设置 › 健康 › 数据访问」中允许本应用"
        }
        if text.contains("authorization") || text.contains("permission") {
            return "需要健康权限才能同步灵力"
        }
        if text.contains("protected health data") || text.contains("not available") {
            return "当前无法读取健康数据，请确认已登录「健康」并重试"
        }
        if text.contains("network") || text.contains("offline") || text.contains("internet") {
            return "网络异常，请稍后重试"
        }
        if text.contains("cancel") {
            return "已取消操作"
        }
        if text.contains("watch") && (text.contains("workout") || text.contains("闭关")) {
            return "闭关修炼需在 Apple Watch 上开启"
        }
        // 已是中文友好文案则原样展示
        if raw.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) }) {
            return raw
        }
        // 兜底：不回传原始英文 / 错误码
        return "操作未能完成，请稍后重试"
    }

    public static func syncFailure(_ error: Error) -> String {
        "同步失败：\(from(error))"
    }

    public static func authFailure(_ error: Error) -> String {
        "无法完成授权：\(from(error))"
    }

    public static func tribulationFailure(_ error: Error) -> String {
        "感应雷劫失败：\(from(error))"
    }
}
