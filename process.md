# PaceTranscend 工程进度（process）

> 在 **Mac + Xcode** 完成构建、签名、上架后，将结论追加到本文「变更记录」。  
> 最新验收与待办见 [双端优化清单](docs/OPTIMIZATION.md)。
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
| [docs/STATUS.md](docs/STATUS.md) | 历史待办快照 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | **分层与依赖铁律** |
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
| 单元测试 / SPM | 🔶 | 公式单测已加；SPM 见 STATUS E2 |
| 入门成仪（PRD v1.1） | ✅ | Onboarding / 仪式 / Watch 印诀 / 关于 / PrivacyInfo |

最新缺口见 [双端优化与验收清单](docs/OPTIMIZATION.md)。

---

## Xcode / 上架人工待办（速查）

- [ ] Signing：填写 `DEVELOPMENT_TEAM`，三 Target 同一 Team  
- [ ] 确认三 Target **App Groups** 均为 `group.com.pacetranscend.PaceTranscend`  
- [ ] 真机：健康、通知、**定位（天气）**、闭关、表盘、奇遇  
- [ ] ASC：隐私问卷（健康 + 定位/网络）、截图、审核说明  
- [ ] Mac：`xcodebuild test -scheme PaceTranscend -destination 'platform=iOS Simulator,name=iPhone 16'`  
- [ ] 远程：GitHub HTTPS 改 PAT 或 SSH 后再 `git push`  

---

## 变更记录

### 2026-12-28 — 每日灵阵

- 在山海行纪与每日目标之外增加无需健康授权的四印解阵，支持撤印、重试和领取记录同步。改进渡劫明细的读屏与字号。
- 增加全年阵题可解性、非法步骤、奖励曲线和跨设备存档回归测试。

### 2026-12-27 — 山海行纪

- 双端新增月度步数路线与八枚故事印记，手机增加足迹日历和明信片。49 项核心测试、双端四组未签名构建通过。详见[第七轮验收清单](docs/OPTIMIZATION.md)。

### 2026-12-27 — 手表训练时长目标与收功复核

- 新增自由训练与八档时长目标、达标触感、暂停与保存尾差复核、保存失败摘要。计时器不再轮询心率和能量。
- 45 项 SwiftPM 测试通过。训练结束与健康保存、触感及功耗仍需真机验证。

### 2026-12-27 — 每日目标与历史回看

- 新增个人目标、灵力来源、按七天分页的活动趋势、十二境图鉴与手表暂停训练。两端区分零值和暂无读数，前台跨日自动刷新。
- Xcode 下 41 项单元测试及双端 Debug、Release 未签名构建通过。引导和未连接健康的首页已用模拟器检查，真实健康数据、训练、签名与能耗待验证。

### 2026-12-27 — 洞府首页与灵力结算

- 首页突出境界目标、待劫积蓄与闭关入口。iPhone 可展开收益规则、点按状态标签、下拉同步。手表可直接查看今日活动和睡眠。双端诊断按需展开。
- 按当日累计值结算，修复零散步数漏算、回退后重复入账、反复刷新改变心率基线、圆满溢出丢失。感悟按日判定，存档兼容旧字段。
- Swift 5.10 的 29 项规则测试通过。Apple 端仍需验证小屏布局、辅助字号、权限切换、跨日刷新和配对同步。

### 2026-08-04 — 首屏加速 + 启动链整理
- Bootstrap：伴侣 / Health / 天气并行；通知延后；冷启动防抖；心跳延后 3s。
- 去掉 iPhone 300ms sleep；入场 ~180ms 可点；天气粒子待内容就绪。
- iPhone 法相后台降采样；WC 激活仅吞 context，完整对齐交给 bootstrap。

### 2026-08-03 — 同步硬伤纠偏 + 手表法相可读
- 撤销「有表时手机停写 HK」：同步失败时会永久分叉。
- CompanionSync：Data+JSON 双载荷、诊断条、前台心跳、进度优先合并。
- 手表法相改为上半身 `scaledToFill`；去掉厚玉简标题壳。

### 2026-08-03 — 十二境法相 + UI 打磨
- 十二大境界各一立绘；小境界只改印玺角标。
- Hero 印玺加大、Watch 立绘瘦身；待劫上主屏；去双卡外层玉简嵌套。
- Onboarding 品牌屏加法相锚点；进度条图例；语义色 token；闭关主钮接入 Chrome。

### 2026-08-03 — 法相进化 + VO2 元神吐纳
- 首页英雄区接入法相 Asset；VO2 Max 结算与「元神吐纳」标签。

### 2026-08-03 — 双端同步纠偏（进度优先 + 有表 HK 单端结算）
- 冲突改为：修为更高优先，同进度再 LWW；本机更高则回推。
- 有配对手表时手机不再 `applyHealthMetrics` 写存档，避免双端重复积分互盖。
- Bootstrap 先 `reconcileWithCompanion` 再健康结算。

### 2026-08-03 — WatchConnectivity 双端修为同步
- `CultivationCompanionSync`：有配对手表时双向推送 Snapshot；无表 no-op。
- `CultivationLocalStore`：`updatedAt`；`export` / `applyImported`；`onDidSave` 钩子。
- 表盘仍读手表 App Group。

### 2026-07-30 — 架构整理（可维护性）

- 新增 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)：Core / UI / Health / Weather / Features / Composition 依赖铁律。  
- 领域迁入 Core：`CultivationRealm`、`CultivationDayMetrics`、`TribulationChallenge`；色板留 UI 扩展。  
- `TribulationOutcome` 迁出 Overlay；Sync→Adventure 改 `onMetricsApplied` + `CultivationAppWiring`。  
- 双端启动收口 `CultivationHomeBootstrap`；Weather 文案改 `CultivationCopy`。  

### 2026-07-30 — 入门成仪（PRD v1.1）

- E-A Onboarding（iPhone 三屏 / Watch 单页）+ App Group 完成标记  
- E-B 入场微仪式（30 分钟节流 / reduceMotion）+ 渡劫 Overlay 成败/超时文案与印玺切换  
- E-C Watch「印诀」三态布局（未授权 / 日常 / 待劫）；奇遇不占主屏  
- E-D 关于 / 隐私页；E-E 权限拒绝降级；E-F 九境壳纹三档；E-G 天气交叉淡入；E-H 侧殿智能展开  
- E-I `PaceTranscendTests` 公式 / 曲线 / 渡劫 / 日界；E-J PrivacyInfo 营养标签补全  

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
