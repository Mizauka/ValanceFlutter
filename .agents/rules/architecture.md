# 分层与测试

适用：新增目录、挪文件、加测试之前。

## 规则

- `lib/engine/index.dart` 只写一行再导出，不放任何业务逻辑。
- 底层不依赖上层：`engine/`、`services/`、`i18n/` 不许 import `state/` 或 `ui/`。
- `state/` 可以 import `engine/`、`i18n/`、`services/`、`features/feelings/state/`；不许 import `ui/`。
- `ui/` 和 `features/` 在最上层。`features/` 允许使用 `ui/widgets/` 里的通用控件（`flat_ui.dart` 等），反向只允许 `ui/` 引用 `features/` 的公开页面与模型。
- 新功能按 `features/<name>/domain`、`features/<name>/state`、`features/<name>/ui` 三层放；`features/feelings/` 是现有先例。
- 平台能力（文件、通知、窗口、系统取色）走 `lib/services/platform_bridge.dart` 和 `window_bridge.dart`，不在 UI 里直接调 MethodChannel 或 `Platform.isX`。
- 新增测试放到与 `lib/` 对应的目录：`test/engine/`、`test/state/`、`test/ui/`、`test/features/`。
- 架构守卫测试不许削弱：`test/architecture/i18n_hygiene_test.dart`、`test/architecture/logging_hygiene_test.dart`、`test/architecture/engineering_hardening_test.dart`。改规则要改测试，不能删断言。
- 跨包契约测试 `test/contract/dataset_engine_contract_test.dart` 必须在升级三个包之后单独跑一遍。
- 金样默认跳过（`dart_test.yaml` 的 `golden` tag）。更新用 `flutter test --update-goldens --run-skipped test/visual_snapshots_test.dart`，更新后要人工看一遍差异。
- 平台相关的 widget 测试要显式设 `devicePixelRatio` 和 `physicalSize`，不要依赖默认视口。

## 例子

别这样写：

```dart
// lib/ui/views/xxx.dart
if (Platform.isWindows) { /* 直接开文件对话框 */ }
```

这样写：

```dart
// lib/ui/views/xxx.dart
await PlatformBridge.instance.pickJsonFile();
```
