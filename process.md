# PaceTranscend 工程进度（process）

> 在 **Mac + Xcode** 完成构建、签名、上架后，将结论追加到本文「变更记录」。  
> **未完成清单**以 [docs/STATUS.md](docs/STATUS.md) 为准（会持续更新）。  
> 产品规则以 [docs/DESIGN.md](docs/DESIGN.md) 为准；公式见 [.cursor/skills/pacetranscend/reference-formulas.md](.cursor/skills/pacetranscend/reference-formulas.md)。

---

## 项目概览

| 项 | 说明 |
|----|------|
| 工程 | `PaceTranscend.xcodeproj` |
| 形态 | iPhone 伴侣 + Apple Watch 主体验 + 表盘 Widget Extension |
| 存储 | 纯前端，`App Group` 内 `cultivation_state.json`，无后端 |
| App Group | `group.com.pacetranscend.PaceTranscend`（见 `CultivationPersistence`） |
| Shared 分层 | `Core` / `UI` / `Health` / `Weather` / `Features/{Adventure,Tribulation,Retreat}` |
| 平台 | iOS 17+、watchOS 10+、Xcode 15+ |
| 许可证 | [LICENSE](LICENSE)（MIT） |

---

## 文档索引

| 文档 | 用途 |
|------|------|
| [docs/STATUS.md](docs/STATUS.md) | **未完成 / 待办总表** |
| [docs/DESIGN.md](docs/DESIGN.md) | 产品设计单一事实来源 |
| [README.md](README.md) | 仓库入口与运行说明 |
| [.cursor/skills/pacetranscend/](.cursor/skills/pacetranscend/) | Agent 实现与公式 |
| [.cursor/skills/pacetranscend-app-store/](.cursor/skills/pacetranscend-app-store/) | 上架与隐私检查 |

---

## 功能完成度（摘要）

| 功能 | 状态 | 说明 |
|------|------|------|
| 九大境界 / EXP / 本地存档 | ✅ | `CultivationLocalStore` |
| HealthKit → 灵力（千卡/步数/锻炼） | ✅ | 增量同步 |
| 睡眠 / RHR 心境 + 体质倍率 | ✅ | 含深度睡眠「感悟」 |
| HRV 渡劫加成 | ✅ | 高于基线时进度 ×≤1.15 |
| 熬夜 / 久坐 / 断修惩罚 | ✅ | |
| 双色进度 / 状态标签 | ✅ | |
| 闭关修炼（HKLiveWorkoutBuilder） | ✅ | watchOS；iOS 引导至手表 |
| 表盘「灵气修为」 | ✅ | Widget Extension |
| 八重雷劫 | ✅ | 14 日超时；7 日冷却 |
| 本周奇遇 + 通知 | ✅ | |
| 天气异象背景 | ✅ | 定位可选；拒绝则随机 |
| 玉简 UI / 洞府首页 | ✅ | CultivationChrome + HomeSections |
| 多语言 | ⏳ | 见 STATUS P6 |
| Signing / ASC / 真机 | ⏳ | 见 STATUS H1–H8 |
| 单元测试 / SPM | ⏳ | 见 STATUS E1–E2 |

完整缺口表 → [docs/STATUS.md](docs/STATUS.md)。

---

## Xcode / 上架人工待办（速查）

- [ ] Signing：填写 `DEVELOPMENT_TEAM`，三 Target 同一 Team  
- [ ] 确认三 Target **App Groups** 均为 `group.com.pacetranscend.PaceTranscend`  
- [ ] 真机：健康、通知、**定位（天气）**、闭关、表盘、奇遇  
- [ ] ASC：隐私问卷（健康 + 定位/网络）、截图、审核说明  
- [ ] 远程：GitHub HTTPS 改 PAT 或 SSH 后再 `git push`  

---

## 变更记录

### 2026-07-30 — 文档整理与架构分层

- 新增 [docs/STATUS.md](docs/STATUS.md) 未完成总表；本文件与 README 对齐索引。  
- Shared 物理分层：Core / UI / Health / Weather / Features。  
- UI：天气异象、玉简壳、洞府首页；体质文案；沟通灵脉说明。

### 2026-07-30 — 清单缺口补齐

- Debuff、HRV、洞天福地（户外代理）、奇遇通知、BGAppRefresh、App Icon、MIT LICENSE。

### 2026-05-17 — 模拟器安装修复（Complications）

- Complications 显式 `Info.plist`（完整 `NSExtension`）。

### 2026-05-17 — 渡劫 / 表盘 / 闭关 / HealthKit 灵力

- 八重雷劫、Widget、HKLiveWorkoutBuilder、增量同步与心境倍率。

### 2026-05-12 — 工程初始化

- 可编译 Xcode 工程、App Group、隐私清单占位。
