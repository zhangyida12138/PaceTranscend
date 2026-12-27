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

        if isHealthKitConfigurationError(description: text, nsError: nsError) {
            return "此版本暂时无法连接健康，请保留存档并检查应用更新。"
        }
        if text.contains("authorization not determined")
            || text.contains("not determined")
            || (domain == "com.apple.healthkit" && code == 5)
        {
            return "请轻点「连接健康数据」完成授权"
        }
        if text.contains("authorization") && (text.contains("denied") || text.contains("not authorized"))
            || text.contains("sharingdenied")
        {
            return "健康权限未开启，请在 iPhone「健康 › 头像 › App」中允许「步履飞升」"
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

    /// 签名 / Entitlement / Usage Description 缺失等，会导致健康里永远不出现本 App。
    public static func isHealthKitConfigurationError(_ error: Error) -> Bool {
        isHealthKitConfigurationError(
            description: error.localizedDescription.lowercased(),
            nsError: error as NSError
        )
    }

    private static func isHealthKitConfigurationError(description text: String, nsError: NSError?) -> Bool {
        if text.contains("entitlement") { return true }
        if text.contains("healthkit") && text.contains("missing") { return true }
        if text.contains("usage description") || text.contains("info.plist") { return true }
        if text.contains("com.apple.developer.healthkit") { return true }
        if let nsError, nsError.domain.lowercased().contains("healthkit"), nsError.code == 4 {
            return true
        }
        return false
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

    /// 健康权限拒绝后的降级说明。
    public static let healthDeniedGuidance = CultivationCopy.healthDeniedGuidance

    /// Watch：健康列表尚未出现本 App 时的操作指引。
    public static let healthMissingFromHealthAppGuidance =
        "暂时无法连接健康，请在 iPhone 上打开步履飞升并检查健康权限。"

    /// 定位拒绝后的天气异象说明（转发 Core，避免 Weather 依赖 Health）。
    public static let locationDeniedOmen = CultivationCopy.locationDeniedOmen

    /// 通知未开时的奇遇提示。
    public static let notificationSoftHint = CultivationCopy.notificationSoftHint

    public static func debuffReason(for tag: CultivationStatusTag) -> String? {
        switch tag {
        case .innerDemon: return "熬夜或短睡扰心，灵力获取减半"
        case .meridianBlock: return "久坐淤堵，灵力略有损耗"
        case .blessedRealm: return "户外历练，今日同步的新增活动灵力 ×2"
        case .clearMind: return "昨夜入定得宜，睡眠倍率 ×1.2"
        case .strongBody: return "体质充盈，日修更丰"
        case .refining: return "今日已记录至少一分钟锻炼"
        case .continuousCultivation: return "连续闭合圆环，修为精进"
        case .breakWarning: return "多日未动圆环，再断一日或将掉境"
        case .nascentBreath: return "心肺耐力（VO2 Max）提升可转化为元神吐纳灵力"
        }
    }
}
