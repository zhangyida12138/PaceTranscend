# PaceTranscend 完成度与待办（STATUS）

> 对照 [DESIGN.md](DESIGN.md)、[../process.md](../process.md) 与当前代码整理。  
> 更新原则：功能合并进主线后，把本文件对应项改为 ✅，并在 `process.md` 变更记录留一行。

**快照日期**：2026-07-30（入门成仪迭代落地后）

---

## 总览

| 类别 | 完成度（估） | 说明 |
|------|----------------|------|
| 核心玩法（境界 / 灵力 / 渡劫 / 闭关） | ~90% | 可玩闭环已通 |
| 健康数据映射 | ~95% | VO2 吐纳已上；完整 GPS 洞天未做 |
| UI / 修仙气质 | ~95% | 矢量法相凡人→金光；入门 / Watch 印诀 / 壳纹 |
| 工程架构 | ~80% | 公式单测 Target 已加；尚无 SPM / CI |
| 上架与合规 | ~55% | PrivacyInfo / 关于页已补；需人工 Signing + ASC |

---

## 一、必须人工完成（阻塞上架）

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| H1 | Signing `DEVELOPMENT_TEAM` | ⏳ | 三 Target 目前为空，需同一 Team |
| H2 | App Groups 真机确认 | ⏳ | `group.com.pacetranscend.PaceTranscend` |
| H3 | 真机：健康 / 通知 / 定位授权 | ⏳ | iPhone + Watch 联调 |
| H4 | 真机：闭关 Live Workout | ⏳ | 仅手表可开阵 |
| H5 | 真机：表盘「灵气修为」 | ⏳ | 已禁 watchsimulator；PaceTranscend scheme 不再把 Watch 当独立 Run，避免装到模拟器 |
| H6 | App Store Connect 隐私问卷 | ⏳ | 健康 + **定位**（天气背景）+ 无追踪 |
| H7 | 截图 / 预览视频 / 审核备注 | ⏳ | 见 `pacetranscend-app-store` skill |
| H8 | GitHub 推送认证 | ⏳ | HTTPS 需 PAT 或改 SSH（本地可能已 ahead） |

---

## 二、产品设计有、实现缺口 / 简化

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| P1 | VO2 Max 玩法 | ✅ | 首次开悟 + 峰值提升结算；第六境×1.25；标签「元神吐纳」 |
| P2 | 洞天福地 = GPS / 环境音 | 🔶 | 现用「户外体能训练」代理，无精确地点 |
| P3 | 动态修仙形象（凡人→金光） | ✅ | 十二大境界各一法相 PNG；小境界仅角标印玺 |
| P4 | WatchConnectivity 双端同步 | ✅ | Data+JSON 双载荷；进度优先合并；前台 8s 心跳；双端同步状态条；无 iCloud 时「百分百」取决于伴侣安装链路 |
| P5 | iCloud / 云同步 | ❌ | 有意不做；DESIGN 亦标注本机 JSON |
| P6 | 完整多语言（EN 等） | ⏳ | 中文为主；`SWIFT_EMIT_LOC_STRINGS` 已开 |
| P7 | 应用内隐私政策 / 关于页 | ✅ | 侧殿「关于步履飞升」；Watch 极简关于 |
| P8 | 首次引导 Onboarding | ✅ | iPhone 三屏 / Watch 单页；App Group 标记 |

---

## 三、工程与质量缺口

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| E1 | 单元测试 | ✅ | `PaceTranscendTests`：公式 / 曲线 / 渡劫规则 / 日界 |
| E2 | 本地 SPM 分模块 | ⏳ | 分层已文档化（ARCHITECTURE）；仍靠 Compile Sources 勾选 |
| E3 | PrivacyInfo 营养标签细化 | ✅ | 健康 / 定位 / UserDefaults；无追踪 |
| E4 | Health / Location 拒绝后的降级引导 | ✅ | 健康设置深链；定位「异象随缘」；通知侧殿提示 |
| E5 | Coordinator / Store 协议化 | 🔶 | Sync↔Adventure 已解耦（Wiring）；单例协议化未做 |
| E6 | CI（xcodebuild） | ❌ | 无 GitHub Actions |

---

## 四、体验打磨（非阻塞）

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| U1 | 入场微仪式（印玺先显、玉简托入） | ✅ | 30 分钟节流；~180ms 可交互；首屏粒子延后 |
| U2 | 九境壳纹差异 | ✅ | 入门 / 中段 / 高段三档描边与角饰 |
| U3 | Watch「印诀」极简布局 | ✅ | 主 CTA 分态；待劫置顶；无奇遇面板 |
| U4 | 天气异象切换交叉淡入 | ✅ | 500ms crossfade；减弱动态瞬时；冷启动可暂停粒子 |
| U5 | 调试入口完全隔离 | 🔶 | `#if DEBUG`；Watch 长按印玺展开 |
| U6 | 侧殿默认折叠策略 | ✅ | 待劫 / 奇遇展开；session 尊重手动折叠 |
| U7 | 首屏加载加速 | ✅ | 并行 bootstrap、防抖、法相降采样、去掉人为 sleep |

---

## 五、已完成（便于对照，勿重复开工）

- 九境 / EXP / App Group 存档  
- HealthKit 灵力增量、睡眠/RHR 心境、体质倍率、HRV 渡劫加成  
- 深度睡眠「感悟」随机跳小境界  
- 熬夜 / 久坐 / 断修；状态标签；双色进度  
- 八重雷劫 + 冷却 / 超时（超时文案区分）  
- 闭关 `HKLiveWorkoutBuilder`；表盘 Widget  
- 本周奇遇 + 周六通知；iOS `BGAppRefresh`  
- App Icon；MIT LICENSE  
- 天气异象背景 + 定位可选；玉简 UI / 洞府首页；Shared 分层  
- **入门成仪**：Onboarding、入场仪式、Watch 印诀、关于/隐私、权限降级、壳纹、天气淡入、侧殿策略、公式单测、PrivacyInfo  

---

## 建议优先级

1. **本周**：H1–H5 真机与签名 → H6–H7 上架材料  
2. **上架前**：Mac 上 `xcodebuild test -scheme PaceTranscend -destination 'platform=iOS Simulator,name=iPhone 16'` 跑通单测  
3. **下一迭代**：见 PRD v1.2 预告（VO2 / 法相 等）  
4. **可选增强**：E2 SPM、E6 CI  

详细进度表仍维护在 [../process.md](../process.md)；本文专责「还缺什么」。
