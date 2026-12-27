# PaceTranscend（步履飞升）

在 **Apple Watch** 上运行的修仙主题健康养成：把圆环、睡眠、心率与运动数据映射为「灵力」「心境」与境界突破；配有 iPhone 伴侣与表盘复杂功能。进度保存在本机，可与配对设备同步。手机可选用 Open-Meteo 天气背景。

---

## 核心理念

**把自律变成仙力**——跑步是为了「结丹」历练，早睡是为了「滋养元神」。数值与玩法以设计文档为单一事实来源。

---

## 文档

| 资源 | 路径 |
|------|------|
| **本轮优化与验收清单** | [docs/OPTIMIZATION.md](docs/OPTIMIZATION.md) |
| **历史进度** | [docs/STATUS.md](docs/STATUS.md) |
| **下一迭代需求（v1.1 入门成仪）** | [docs/PRD-v1.1.md](docs/PRD-v1.1.md) |
| 完整产品设计 | [docs/DESIGN.md](docs/DESIGN.md) |
| 工程进度与变更记录 | [process.md](process.md) |
| Agent 实现指引 | [.cursor/skills/pacetranscend/SKILL.md](.cursor/skills/pacetranscend/SKILL.md) |
| 公式速查 | [.cursor/skills/pacetranscend/reference-formulas.md](.cursor/skills/pacetranscend/reference-formulas.md) |
| App Store / 隐私 | [.cursor/skills/pacetranscend-app-store/SKILL.md](.cursor/skills/pacetranscend-app-store/SKILL.md) |

---

## 已实现能力

- 手机每日个人目标、可选日期的七天趋势、十二境图鉴与静态首页模式
- 手表千步进度、最近训练类型、暂停与继续、训练结算摘要

- HealthKit → 灵力（千卡 / 步数 / 锻炼）+ 睡眠 / RHR 心境 + 体质倍率 + HRV 渡劫加成  
- 深度睡眠「感悟」、熬夜 / 久坐 / 断修；可点按的状态说明、下一境目标与收益明细
- 十一重雷劫、闭关修炼（手表 Live Workout）、表盘 Complications
- 本周奇遇 + 周调度通知；iOS `BGAppRefresh`  
- 天气异象背景（定位可选）；玉简 UI / 洞府首页布局  

**还缺什么？** 见 [双端优化与验收清单](docs/OPTIMIZATION.md)。

---

## 本地验证

在项目根目录运行以下检查。

- `bash scripts/check_shared.sh` 使用 macOS SDK 检查共享代码、隔离存档回归和法相资源。
- `bash scripts/check_xcode.sh` 需要完整 Xcode 和 watchOS SDK，运行 `swift test` 并检查手表与手机的 Debug、Release 未签名构建。

## 工程结构（Shared）

```
Shared/
  Core/       存档、公式、曲线、Widget 读写
  UI/         玉简 Chrome、印玺、首页块、动效壳
  Health/     HealthKit、Sync、文案、后台刷新
  Weather/    异象枚举、定位天气、背景动画
  Features/   Adventure · Tribulation · Retreat
```

---

## 运行（Xcode / Mac）

1. 用 **Xcode 15+** 打开 `PaceTranscend.xcodeproj`。  
2. **Signing & Capabilities**：三 Target 同一 **Team**；App Groups = `group.com.pacetranscend.PaceTranscend`。  
3. Scheme **PaceTranscend**（嵌入 Watch）；表盘添加「灵气修为」。  
4. 数据：App Group `cultivation_state.json`（无 Group 时回退 Documents）。  

轻点「连接健康数据」开始授权。手机首页右上角的设置可以开启实时天气和周六奇遇提醒，两个开关默认关闭。

---

## 技术说明

- **平台**：iOS 17+ 伴侣 + watchOS 10+；SwiftUI；WidgetKit。  
- **权限**：HealthKit；可选定位（天气异象，拒绝则随机背景）。  
- **存储**：App Group JSON；无后端。若日后 iCloud，需更新隐私政策与 ASC 问卷。  

---

## 许可证

[MIT License](LICENSE)
