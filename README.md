# PaceTranscend（步履飞升）

在 **Apple Watch** 上运行的修仙主题健康养成：把圆环、睡眠、心率与运动数据映射为「灵力」「心境」与境界突破；配有 iPhone 伴侣与表盘复杂功能。数据纯本机 App Group，无后端。

---

## 核心理念

**把自律变成仙力**——跑步是为了「结丹」历练，早睡是为了「滋养元神」。数值与玩法以设计文档为单一事实来源。

---

## 文档

| 资源 | 路径 |
|------|------|
| **未完成 / 待办总表** | [docs/STATUS.md](docs/STATUS.md) |
| **下一迭代需求（v1.1 入门成仪）** | [docs/PRD-v1.1.md](docs/PRD-v1.1.md) |
| 完整产品设计 | [docs/DESIGN.md](docs/DESIGN.md) |
| 工程进度与变更记录 | [process.md](process.md) |
| Agent 实现指引 | [.cursor/skills/pacetranscend/SKILL.md](.cursor/skills/pacetranscend/SKILL.md) |
| 公式速查 | [.cursor/skills/pacetranscend/reference-formulas.md](.cursor/skills/pacetranscend/reference-formulas.md) |
| App Store / 隐私 | [.cursor/skills/pacetranscend-app-store/SKILL.md](.cursor/skills/pacetranscend-app-store/SKILL.md) |

---

## 已实现能力

- HealthKit → 灵力（千卡 / 步数 / 锻炼）+ 睡眠 / RHR 心境 + 体质倍率 + HRV 渡劫加成  
- 深度睡眠「感悟」、熬夜 / 久坐 / 断修；可点按的状态说明、下一境目标与收益明细
- 十一重雷劫、闭关修炼（手表 Live Workout）、表盘 Complications
- 本周奇遇 + 周调度通知；iOS `BGAppRefresh`  
- 天气异象背景（定位可选）；玉简 UI / 洞府首页布局  

**还缺什么？** 见 [docs/STATUS.md](docs/STATUS.md)（签名上架、单测、VO2、多语言等）。

---

## 本地验证

在含有 `Package.swift` 的目录用 Swift 5.9 或更高版本运行 `swift test`。测试覆盖灵力公式、分段同步、境界曲线、连修和渡劫规则。应用构建仍使用 `PaceTranscend.xcodeproj`。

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

「沟通灵脉」= 授权读取健康数据以计算修为（仅本机）。

---

## 技术说明

- **平台**：iOS 17+ 伴侣 + watchOS 10+；SwiftUI；WidgetKit。  
- **权限**：HealthKit；可选定位（天气异象，拒绝则随机背景）。  
- **存储**：App Group JSON；无后端。若日后 iCloud，需更新隐私政策与 ASC 问卷。  

---

## 许可证

[MIT License](LICENSE)
