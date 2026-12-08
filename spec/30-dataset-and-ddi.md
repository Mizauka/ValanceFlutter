# 30 数据集与 DDI

数据集与 DDI 配置的正文在外部包 `valence_drug_data_list`，引擎在 `valence_pkpd`。这里只写本仓依赖的部分：解析严格度、必填字段、本仓会读的键。

## §30.1 数据集资产

- 契约测试覆盖 8 个数据集：核心资产（`coreDrugAssets`）+ 按组登记的日志资产（`journalAssetsByGroupId`）。
- README 记的数据规模是 2,970 种物质；以包内实际内容为准。
- 每个数据集都是一个 JSON 数组或 `{ "drugs": [...] }`；字段命名 snake_case。

## §30.2 `DrugRecord` 必填字段

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `drug_id` | string | 非空；**跨全部数据集全局唯一** |
| `name` | string | 非空 |
| `routes` | array | 非空 |
| `parameters` | object | 见 §30.3 |
| `model_type` | string | `multiCompartment`、`trackedOnly` 等，见 `ModelType` |
| `tracked_only` | bool | 仅记录、不参与 PK 模拟 |

用户自定义药在引擎里标记为 `DrugSource.custom`，导出时走 `toRawJson()`。

## §30.3 参数要求

除 `tracked_only` / `ModelType.trackedOnly` 外：

| 条件 | 要求 |
| --- | --- |
| 所有 PK 记录 | `volume_of_distribution > 0` |
| `model_type == multiCompartment` | `k1_fast`、`k1_slow`、`hydrolysis_k2`、`formation_frac`、`depot_clearance` 全部 `> 0` |
| 其他模型 | `half_life > 0`、`ka > 0`、`bioavailability ∈ (0, 1]` |

以上由 `test/contract/dataset_engine_contract_test.dart` 逐条断言。

## §30.4 严格解析

- 内置数据集一律 `DrugRecord.fromRawJson(map, strict: true)`：缺字段或类型不对直接 `FormatException`，**不允许静默回退**。
- 用户备份里的自定义药是唯一例外，按 §20.8 先严格、后宽容。
- 改数据集时，契约测试必须整体通过；单条数据修不好就留在原仓修，不要在本仓加兼容分支。

## §30.5 剂量分级与 24 小时负荷

- 分级：轻 / 常用 / 强 / 危险。
- 给药表单按已登记剂量和 24 小时累计负荷做高危拦截。
- 具体阈值和判定函数在 `valence_pkpd`，本仓不重复定义。要在本仓展示新档位，先确认引擎已有对应 API。

## §30.6 DDI 配置加载

- 配置来自 `valence_drug_data_list` 的内置资源，经 `DdiConfig.fromJson(json, strict: true)` 解析（`lib/state/engine_store.dart`）。
- 解析失败或资源缺失时退化为 `DdiConfig.empty`，UI 显示为空，不让应用崩溃。
- README 记的现状是 16 个类别、54 条规则；数字随包版本变，以包内实际内容为准。
- 界面只展示用户已启用分类中的类别。

## §30.7 严重度

`DdiSeverity` 取值（按严重度从低到高）：

| 值 | 含义 |
| --- | --- |
| `lowRisk` | 低风险 |
| `caution` | 谨慎 |
| `danger` | 危险 |
| `unsafe` | 禁用 |
| `synergy` | 协同 |

颜色与文案分别由 `ddiSeverityColor` / `ddiSeverityLabel` 决定，不要在页面里另写一套映射。

## §30.8 DDI 规则字段

每条规则至少带：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `severity` | `DdiSeverity` | 见 §30.7 |
| `sources` | array | 来源文献或链接；UI 在详情里展示 |
| `reviewed_at` | string | 最近复核日期 |

缺少 `sources` 或 `reviewed_at` 的规则不允许进数据集。
