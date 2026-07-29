# PaceTranscend（步履飞升）

在 **Apple Watch** 上运行的修仙主题健康养成：把圆环、睡眠、心率与运动数据映射为「灵力」「心境」与境界突破；配有 iPhone 伴侣与表盘复杂功能。数据纯本机 App Group，无后端。

---

## 核心理念

**把自律变成仙力**——跑步是为了「结丹」历练，早睡是为了「滋养元神」。数值与玩法以设计文档为单一事实来源。

---

## 文档与 Cursor Skills

| 资源 | 路径 |
|------|------|
| 完整产品设计方案 | [docs/DESIGN.md](docs/DESIGN.md) |
| 工程进度 | [process.md](process.md) |
| Agent 实现指引 | [.cursor/skills/pacetranscend/SKILL.md](.cursor/skills/pacetranscend/SKILL.md) |
| 公式与数值速查 | [.cursor/skills/pacetranscend/reference-formulas.md](.cursor/skills/pacetranscend/reference-formulas.md) |
| App Store / 隐私清单 | [.cursor/skills/pacetranscend-app-store/SKILL.md](.cursor/skills/pacetranscend-app-store/SKILL.md) |

---

## 已实现能力

- HealthKit → 灵力（千卡 / 步数 / 锻炼）+ 睡眠 / RHR 心境 + HRV 渡劫加成
- 熬夜 / 久坐 / 断修惩罚；状态标签；双色进度条
- 八重雷劫自动判定、闭关修炼（手表 Live Workout）、表盘 Complications
- 本周奇遇（绑定圆环 / 运动目标）+ 周调度本地通知
- iOS 后台刷新（`BGAppRefreshTask`）

---

## 工程与运行（Xcode / Mac）

1. 用 **Xcode 15+** 打开 `PaceTranscend.xcodeproj`。
2. 在 **Signing & Capabilities** 为三 Target 选择同一 **Team**，确认 **App Groups** 含 `group.com.pacetranscend.PaceTranscend`。
3. 运行 Scheme **PaceTranscend**（嵌入 Watch App）；表盘复杂功能可在真机表盘中添加「灵气修为」。
4. 修为数据：App Group 内 `cultivation_state.json`（未开通 App Group 时回退 Documents）。

---

## 技术说明

- **平台**：iOS 17+ 伴侣 + watchOS 10+ 主体验；SwiftUI；WidgetKit Complications。
- **数据**：HealthKit（活动能量、步数、睡眠、静息心率、HRV、体能训练、`HKLiveWorkoutBuilder` 等）。
- **存储**：App Group JSON；无后端。若日后增加 iCloud，需同步更新隐私政策与 App Store 问卷。

---

## 许可证

[MIT License](LICENSE)
