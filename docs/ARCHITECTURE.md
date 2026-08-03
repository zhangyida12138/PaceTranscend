# PaceTranscend 架构（可维护性规范）

> 单一事实来源：改分层或加模块时，先改本文，再改代码与 `STATUS.md`。  
> 对照实现：`Shared/`、`.cursor/skills/pacetranscend/SKILL.md`。

---

## 1. 目标分层（依赖只能向下）

```
┌─────────────────────────────────────────────────────────┐
│  App Targets（PaceTranscend / Watch / Complications）    │
│  只做 DI、Scene、平台入口                                 │
└───────────────────────────┬─────────────────────────────┘
                            │
┌───────────────────────────▼─────────────────────────────┐
│  Composition（组合根）                                    │
│  CultivationAppWiring / CultivationHomeBootstrap         │
│  唯一允许「横向」连接 Health ↔ Features ↔ Weather 的地方   │
└───────────────────────────┬─────────────────────────────┘
          ┌─────────────────┼─────────────────┐
          ▼                 ▼                 ▼
     ┌─────────┐      ┌──────────┐      ┌──────────┐
     │ Health  │      │ Weather  │      │ Features │
     │ HK 同步  │      │ 异象背景  │      │ 奇遇/渡劫 │
     │ 后台刷新 │      │          │      │ UI·闭关… │
     └────┬────┘      └────┬─────┘      └────┬─────┘
          │                │                 │
          └────────────────┼─────────────────┘
                           ▼
                    ┌─────────────┐
                    │     UI      │  Chrome / 印玺色板 / Overlay 视图
                    │（可依赖 Core）│  不得被 Core 反向依赖
                    └──────┬──────┘
                           ▼
                    ┌─────────────┐
                    │    Core     │  境界 / 公式 / 存档 / DTO / 规则
                    │ Foundation  │  禁止 import SwiftUI / HealthKit
                    └─────────────┘
```

### 允许 / 禁止

| 从 \ 到 | Core | UI | Health | Weather | Features | Composition |
|---------|------|----|--------|---------|----------|-------------|
| Core | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| UI | ✅ | ✅ | ❌* | ❌ | ❌* | ❌ |
| Health | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ |
| Weather | ✅ | ✅† | ❌ | ✅ | ❌ | ❌ |
| Features | ✅ | ✅ | ✅‡ | ❌ | ✅ | ❌ |
| Composition | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

\* UI 卡片（如 `CultivationQiPulseCard`）目前仍观察 Sync，属过渡态；新代码优先把「授权块」放 Feature 或 Composition。  
† Weather 背景可用 Chrome token（纯视觉）。  
‡ Features 的 HK 判定（渡劫 Evaluator）可读 Health 查询层。

---

## 2. Core 放什么

| 类型 | 文件 | 说明 |
|------|------|------|
| 境界领域 | `CultivationRealm.swift` | `MajorRealm` / `MinorRealmStage` + RGB，无 `Color` |
| 升级曲线 | `CultivationCurve.swift` | `maxMajor` 单一来源 |
| 公式 | `CultivationSpiritFormulas.swift` | 灵力 / 心境 / 体质 |
| 渡劫规则 | `CultivationTribulationRules.swift` + `TribulationChallenge.swift` | 纯规则与目录 |
| 留存规则 | `CultivationRetentionRules.swift` | 连修 / 断修阈值 |
| 日指标 DTO | `CultivationDayMetrics.swift` | 无 HealthKit |
| 存档 | `CultivationLocalStore` / `CultivationPersistence` | App Group JSON；`updatedAt` 供伴侣 LWW |
| 文案常量 | `CultivationCopy.swift` | 跨域文案，避免 Weather→Health |
| 会话事件 | `CultivationSessionEvents.swift` | Notification 名 |

**色板**：`UI/RealmAppearance.swift` 仅为 `MajorRealm` 的 `Color` 扩展 + `XiuxianMotion`。

**渡劫结果枚举**：`Features/Tribulation/TribulationOutcome.swift`（Health 可引用枚举；Overlay 只消费）。

---

## 3. Composition 职责

1. **`CultivationAppWiring.installDefaultFeatureBridges()`**  
   - 将 `Sync.onMetricsApplied` 接到 `AdventureCoordinator`  
   - 激活 `CultivationCompanionSync`，并将 `LocalStore.onDidSave` 接到伴侣推送  
   - **禁止** 在 Health 内 `import` / 直接调用 Adventure  
2. **`CultivationHomeBootstrap`**  
   - iPhone / Watch 共用前台启动与 `scenePhase == .active` 刷新  
   - 入口 View 只传 `Options.iPhone` / `.watch`  
   - 前台先 `reconcileWithCompanion()`，再本地健康结算（无配对手表时 no-op）  
3. **`CultivationCompanionSync`**  
   - WatchConnectivity；有表双向推送完整修为 Snapshot  
   - 冲突：境界/灵力更高者优先；同进度再按 `updatedAt` LWW；本机更高时回推  
   - 有表时 iPhone 不把 HealthKit 写入 Store（手表结算后同步）；无表手机独立结算  
   - Core 不依赖 WatchConnectivity；Complications **不编译**本文件  

---

## 4. Target 编译边界

| Target | 应依赖 |
|--------|--------|
| iOS / Watch App | Shared 全量（过渡期） |
| Complications | **仅 Core**（Realm / Curve / Persistence / Widget 读写）+ UI 色板扩展 |
| PaceTranscendTests | **仅 Core 纯 Swift**（公式 / 曲线 / 渡劫 / 留存 / Realm） |

新增 Shared 文件时：按上表勾选 Compile Sources；长期目标见 STATUS E2（本地 SPM）。

---

## 5. 单例约定（过渡）

当前仍使用 `*.shared`（Store / Sync / Adventure / Weather）。  

**规则**：

- 新 Feature **优先**构造注入；需要全局时由 Composition Wiring 注册。  
- Preview / 单测：通过协议化（STATUS E5）替换，禁止在 Core 内写死其它 Feature 单例。

---

## 6. 改动检查清单

加功能前自问：

1. 领域类型是否进了 Core（而非 UI）？  
2. Health 是否又直接调用了 Features？→ 改走 Wiring / 事件。  
3. Core 是否出现了 `import SwiftUI` / `HealthKit`？→ 拆出。  
4. iPhone / Watch 是否复制了同一段 bootstrap？→ 收到 `CultivationHomeBootstrap`。  
5. Complications 是否被迫链接大块 UI？→ 只留色板扩展。

---

## 7. 已完成的架构整理（本次）

- `MajorRealm` / `MinorRealmStage` → Core；UI 仅色板  
- `TribulationOutcome` → Features/Tribulation  
- `TribulationChallenge` + `CultivationDayMetrics` → Core  
- Sync ↔ Adventure 解耦（`onMetricsApplied` + AppWiring）  
- Weather 文案改用 `CultivationCopy`  
- 双端 Bootstrap 收口到 Composition  
- LocalStore 去掉 `import SwiftUI`
