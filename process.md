# PaceTranscend 工程进度（process）

> 在 **Mac + Xcode** 完成构建、签名、上架后，将结论追加到本文「变更记录」。
> 产品规则以 [docs/DESIGN.md](docs/DESIGN.md) 为准；公式见 [.cursor/skills/pacetranscend/reference-formulas.md](.cursor/skills/pacetranscend/reference-formulas.md)。

---

## 项目概览

| 项 | 说明 |
|----|------|
| 工程 | `PaceTranscend.xcodeproj` |
| 形态 | iPhone 伴侣 + Apple Watch 主体验 + 表盘 Widget Extension |
| 存储 | 纯前端，`App Group` 内 `cultivation_state.json`，无后端 |
| App Group | `group.com.pacetranscend.PaceTranscend`（见 `CultivationPersistence`） |
| 平台 | iOS 17+、watchOS 10+、Xcode 15+ |
| 许可证 | [LICENSE](LICENSE)（MIT） |

---

## 功能完成度（对照设计稿）

| 功能 | 状态 | 说明 |
|------|------|------|
| 九大境界 / EXP / 本地存档 | ✅ | `CultivationLocalStore` |
| HealthKit → 灵力（千卡/步数/锻炼） | ✅ | 增量同步 |
| 睡眠 / RHR 心境倍率 | ✅ | |
| HRV 渡劫加成 | ✅ | 高于基线时进度 ×≤1.15 |
| 熬夜 / 久坐 / 断修惩罚 | ✅ | 2 点后入睡、2h 无站立、3 日无环掉境 |
| 双色灵力进度条 / 状态标签 | ✅ | 含洗髓中 / 走火入魔 / 经络淤堵 / 洞天福地 / 神清气爽 |
| 闭关修炼（HKLiveWorkoutBuilder） | ✅ | watchOS 实时；iOS 引导至手表 |
| 表盘复杂功能「灵气修为」 | ✅ | Widget Extension，30min Timeline |
| 八重雷劫自动判定 | ✅ | 14 日超时；7 日冷却 |
| 本周奇遇 + 周调度通知 | ✅ | 绑定圆环/锻炼/站立/睡眠；周六 10:00 邀请 |
| App 后台刷新 | ✅ | `BGAppRefreshTask`（iOS） |
| App Icon | ✅ | 双端 `AppIcon.appiconset` |
| 无障碍基础标签 | ✅ | 主界面印章 / 奇遇面板 |
| 完整多语言本地化 | ⏳ | 文案以中文为主；`SWIFT_EMIT_LOC_STRINGS` 已开 |
| Signing / ASC / 截图 / 真机验证 | ⏳ | 需在 Xcode / ASC 人工完成 |

---

## 八重雷劫（难度递增）

| 星 | 名称 | 条件摘要 |
|----|------|----------|
| 1 | 筑基劫 | 连续 3 日三环达标 |
| 2 | 培元劫 | 3 日三环 + 睡眠 ≥6h |
| 3 | 通窍劫 | 连续 4 日三环（阈值提高） |
| 4 | 金丹劫 | 24h ≥5km 或单次锻炼 ≥350kcal |
| 5 | 元神劫 | 24h 二区心率 ≥60min |
| 6 | 出窍劫 | 二区 ≥75min 或 24h ≥6km |
| 7 | 合体劫 | 5 日三环 + 睡眠 ≥7h |
| 8 | 飞升劫 | 7 日三环 +（24h ≥8km 或 二区 ≥90min） |

---

## Xcode / 上架人工待办

- [ ] Signing：填写 `DEVELOPMENT_TEAM`，三 Target 同一 Team
- [ ] 确认三 Target **App Groups** 均为 `group.com.pacetranscend.PaceTranscend`
- [ ] 真机：HealthKit 授权、通知授权、周调度与奇遇面板、表盘复杂功能
- [ ] App Store Connect：隐私问卷、截图、审核说明

---

## 变更记录

### 2026-07-30 — 清单缺口补齐

- Debuff：熬夜（2 点后入睡）、久坐（2h 无站立）、断修（3 日无环掉境）。
- HRV 渡劫进度加成；洞天福地（户外锻炼代理 ×2 灵力）；状态标签补全。
- 本周奇遇面板 + 周六本地通知；iOS `BGAppRefresh` 后台同步。
- App Icon、MIT LICENSE；更新 README / process。

### 2026-05-17 — 模拟器安装修复（Complications）

- 为 `PaceTranscend Complications` 增加显式 `Info.plist`（含完整 `NSExtension` 字典）。

### 2026-05-17 — 渡劫自动判定 / 表盘 / 闭关 / HealthKit 灵力

- 八重雷劫、Widget、HKLiveWorkoutBuilder、增量同步与心境倍率。

### 2026-05-12 — 工程初始化

- 可编译 Xcode 工程、App Group、隐私清单占位。
