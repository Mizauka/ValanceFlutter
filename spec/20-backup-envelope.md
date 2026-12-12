# 20 备份信封

本仓导入/导出的 JSON 信封。实现在 `lib/state/engine_persistence.dart`，行为由 `test/engine/backup_compatibility_test.dart` 固定。

**信封版本与应用版本号无关。** 应用 `pubspec.yaml` 的 `3.0.0-alpha.x` 不影响这里的 `version`。

## §20.1 版本常量

| 常量 | 值 | 位置 |
| --- | --- | --- |
| `minSupportedBackupVersion` | `1` | `EnginePersistence` |
| `currentBackupVersion` | `2` | `EnginePersistence` |
| `maxSupportedBackupVersion` | `2` | `EnginePersistence` |

导出时写 `currentBackupVersion`。

## §20.2 读取顺序与校验

1. `meta` 是对象且含 `version` → 取 `meta.version`。
2. 否则看根上的 `version`；**存在但不是整数时静默忽略**，按 v1 处理。
3. 两者都没有 → 按 v1 处理（兼容 Vue / 早期 2.0 导出）。

取值规则：

- `int` 接受；`num` 且等于自己的四舍五入值也接受（`2.0` → `2`）。
- 其他类型 → `FormatException('Invalid backup meta.version: …')`。
- `< minSupportedBackupVersion` → `FormatException`。
- `> maxSupportedBackupVersion` → `UnsupportedBackupVersionException`，带 `foundVersion` 与 `maxSupportedVersion`，不尝试读取。

## §20.3 顶层结构

核心保留键（`coreBackupKeys`），其他顶层键不归本模块所有：

| 键 | 类型 | 导出条件 | 说明 |
| --- | --- | --- | --- |
| `meta` | object | 总是 | `version`、`exportedAt`（UTC ISO-8601）；v1 迁移后另有 `migratedFromVersion` |
| `weight` | number | 总是 | 体重 kg |
| `events` | array | 总是 | 剂量事件，见 §20.4 |
| `customDrugs` | array | `includeExtras` 且非空 | `DrugRecord.toRawJson()` |
| `calibration` | object | `includeExtras` | `model` + `labResults`，见 §20.6 |
| `plans` | array | `includeExtras` 且非空 | 周期方案 |

非核心的顶层键整体当作外部切片保留（`extractExternalBackupSections`），重新导出时原样带回（`extraSections`），不与核心键冲突。

## §20.4 剂量事件字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 否 | 缺失时生成 UUID |
| `route` | string | 否 | 缺失按 `oral` |
| `ester` | string | 否 | 药物名或 id，经 `engine.resolveDrugId` 解析 |
| `timeH` | number | 否 | 相对时间（小时），缺失按 `0.0` |
| `doseMG` | number | 否 | 剂量（mg），缺失按 `0.0` |
| `member_id` | string | 否 | 也可写在 `extras` 里 |
| `extras` | object | 否 | 见 §20.5 |

药物 id 解析顺序：`extras.drug_id` → `ester` 经引擎解析。两者都拿不到，该事件跳过并记一条警告。

## §20.5 剂量附加字段（`extras`）

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `drug_id` | string | 首选药物 id |
| `input_unit` | string | 用户输入的原始单位 |
| `member_id` | string | 成员归属 |
| `sublingual_tier` | string | 舌下档位 id |
| `sublingual_hold_min` | number | 含服时长（分钟） |
| `sublingual_theta` | number | 舌下吸收系数 |
| `gel_site` | string | 凝胶涂抹部位 id |
| `release_rate_ug_day` | number | 贴片标称释放速率；`<= 0` 丢弃 |
| `patch_wear_h` | number | 贴片佩戴时长；`<= 0` 丢弃 |

旧导出里的 camelCase 也认：`sublingualTier`、`gelSite`、`sublingualTheta`、`releaseRateUGPerDay`、`patchWearH`。数字型旧档位按枚举下标收敛到合法范围。

全部字段都缺失或无效时，`extras` 解析为 `null`。

## §20.6 校准与化验

```json
"calibration": {
  "model": "<CalibrationModelType.id>",
  "labResults": [ "<LabResult.toJson()>" ]
}
```

## §20.7 v1 → v2 迁移

导入 v1 时自动迁移：

1. `weight_kg` → `weight`（仅当 `weight` 为空）。
2. `calibration` 是字符串，或为空但存在根上的 `lab_results` / `calib_model` → 经 `ValenceUserData.fromJson` 重建为 `{model, labResults}`。
3. 写 `meta.version = 2`、`meta.migratedFromVersion = 1`。

## §20.8 导入的宽容恢复与诊断

**内置数据集严格失败**（见 §30.4）；**用户自带的自定义药**先严格解析，失败再尝试恢复：

| 情况 | 处理 |
| --- | --- |
| `drug_id` 与 `name` 都为空 | 跳过，记警告 |
| `drug_id` 为空 | 由 `name` 生成 `custom_recovered_<slug>`，slug 为空则用 UUID |
| `name` 为空 | 用 `drug_id` 顶替 |
| 没有可用的数值参数且不是 `tracked_only` | 降级为 `tracked_only` + `model_type: tracked_only` |
| 恢复后仍解析失败 | 跳过，记警告 |

剂量事件逐条独立导入：单条坏数据只跳过该条，不影响后续事件。

导入报告 `BackupImportReport` 字段：

| 字段 | 说明 |
| --- | --- |
| `doses` / `drugs` / `labs` | 成功导入数 |
| `repairedDrugs` | 被修复的自定义药数 |
| `skippedDrugs` / `skippedDoses` | 跳过数 |
| `sourceVersion` | 源信封版本 |
| `warnings` | 逐条警告 |
| `hasDiagnostics` | 上面任一非零，或 `warnings` 非空 |

## §20.9 本地存储键（历史迁移键）

自 §10.7 起，下列 `SharedPreferences` 键仅作为旧版升级时的**一次性只读迁移源**；应用在首次打开加密 Drift 数据库并完成事务迁移后会自动删除这些明文键，不再向其中写入明文 JSON：

| 常量 | 键 |
| --- | --- |
| `userStorageKey` | `valence_user_json` |
| `customDrugsStorageKey` | `valence_custom_drugs_json` |
| `customDrugSetsStorageKey` | `valence_custom_drug_sets_json` |
| `dosesStorageKey` | `valence_doses_json` |
| `plansStorageKey` | `valence_plans_json` |
| `weightCacheKey` | `valence-weight-kg` |
