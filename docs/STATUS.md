# PaceTranscend 完成度与待办（STATUS）

> 对照 [DESIGN.md](DESIGN.md)、[../process.md](../process.md) 与当前代码整理。  
> 更新原则：功能合并进主线后，把本文件对应项改为 ✅，并在 `process.md` 变更记录留一行。

**快照日期**：2026-07-30

---

## 总览

| 类别 | 完成度（估） | 说明 |
|------|----------------|------|
| 核心玩法（境界 / 灵力 / 渡劫 / 闭关） | ~90% | 可玩闭环已通 |
| 健康数据映射 | ~85% | VO2 / 完整 GPS 洞天未做 |
| UI / 修仙气质 | ~75% | 玉简壳已上；微仪式 / 多语言未做 |
| 工程架构 | ~70% | Shared 已分层；尚无 SPM / 单测 |
| 上架与合规 | ~30% | 需人工 Signing + ASC |

---

## 一、必须人工完成（阻塞上架）

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| H1 | Signing `DEVELOPMENT_TEAM` | ⏳ | 三 Target 目前为空，需同一 Team |
| H2 | App Groups 真机确认 | ⏳ | `group.com.pacetranscend.PaceTranscend` |
| H3 | 真机：健康 / 通知 / 定位授权 | ⏳ | iPhone + Watch 联调 |
| H4 | 真机：闭关 Live Workout | ⏳ | 仅手表可开阵 |
| H5 | 真机：表盘「灵气修为」 | ⏳ | Complications |
| H6 | App Store Connect 隐私问卷 | ⏳ | 健康 + **定位**（天气背景）+ 无追踪 |
| H7 | 截图 / 预览视频 / 审核备注 | ⏳ | 见 `pacetranscend-app-store` skill |
| H8 | GitHub 推送认证 | ⏳ | HTTPS 需 PAT 或改 SSH（本地可能已 ahead） |

---

## 二、产品设计有、实现缺口 / 简化

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| P1 | VO2 Max 玩法 | ❌ | 设计稿第六境叙事；HK 类型未做成独立玩法 |
| P2 | 洞天福地 = GPS / 环境音 | 🔶 | 现用「户外体能训练」代理，无精确地点 |
| P3 | 动态修仙形象（凡人→金光） | 🔶 | 现为境界印玺动画，非角色立绘 |
| P4 | WatchConnectivity 双端实时同步 | ❌ | 现靠 App Group 文件；双端同开时可能短暂不一致 |
| P5 | iCloud / 云同步 | ❌ | 有意不做；DESIGN 亦标注本机 JSON |
| P6 | 完整多语言（EN 等） | ⏳ | 中文为主；`SWIFT_EMIT_LOC_STRINGS` 已开 |
| P7 | 应用内隐私政策 / 关于页 | ❌ | 上架建议补静态页或外链 |
| P8 | 首次引导 Onboarding | ⏳ | 仅有首次健康授权；无价值说明页 |

---

## 三、工程与质量缺口

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| E1 | 单元测试 | ❌ | 无 Test target；公式 / 日界 / 渡劫缺回归 |
| E2 | 本地 SPM 分模块 | ⏳ | Shared 已目录分层，仍靠 Compile Sources 勾选 |
| E3 | PrivacyInfo 营养标签细化 | ⏳ | 现仅 `NSPrivacyTracking=false`；定位 / 网络（Open-Meteo）建议补全 |
| E4 | Health / Location 拒绝后的降级引导 | 🔶 | 有文案；设置深链与「仅随机天气」说明可再打磨 |
| E5 | Coordinator / Store 协议化 | ⏳ | 全局单例，Preview / 单测不便 |
| E6 | CI（xcodebuild） | ❌ | 无 GitHub Actions |

---

## 四、体验打磨（非阻塞）

| ID | 项 | 状态 | 说明 |
|----|----|------|------|
| U1 | 入场微仪式（印玺先显、玉简托入） | ❌ | UI 复评 P2 |
| U2 | 九境壳纹差异 | ❌ | 现共用玉简 token |
| U3 | Watch「印诀」极简布局 | 🔶 | 已瘦身，奇遇等仍可再砍 |
| U4 | 天气异象切换交叉淡入 | ❌ | 现直接换 kind |
| U5 | 调试入口完全隔离 | 🔶 | `#if DEBUG` 已包住；Release 需再确认无残留 |
| U6 | 侧殿默认折叠策略 A/B | ⏳ | 待劫 / 奇遇时自动展开 |

---

## 五、已完成（便于对照，勿重复开工）

- 九境 / EXP / App Group 存档  
- HealthKit 灵力增量、睡眠/RHR 心境、体质倍率、HRV 渡劫加成  
- 深度睡眠「感悟」随机跳小境界  
- 熬夜 / 久坐 / 断修；状态标签；双色进度  
- 八重雷劫 + 冷却 / 超时  
- 闭关 `HKLiveWorkoutBuilder`；表盘 Widget  
- 本周奇遇 + 周六通知；iOS `BGAppRefresh`  
- App Icon；MIT LICENSE  
- 天气异象背景 + 定位可选；玉简 UI / 洞府首页；Shared 分层（Core/UI/Health/Weather/Features）

---

## 建议优先级

1. **本周**：H1–H5 真机与签名 → H6–H7 上架材料  
2. **上架前**：E3 PrivacyInfo、P7 隐私/关于、H8 远程推送  
3. **下一迭代**：E1 单测、P8 Onboarding、U1 微仪式  
4. **可选增强**：P1 VO2、P4 WatchConnectivity、E2 SPM  

详细进度表仍维护在 [../process.md](../process.md)；本文专责「还缺什么」。
