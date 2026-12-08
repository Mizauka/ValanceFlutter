# 已知缺陷

本文件记录已经确认、还没修的问题。修完并验证后，按 `CLAUDE.md` 末尾「开工前先修缺陷」一节的说明归档。

修复顺序建议按编号来：先发版和 CI，再文档一致性，最后代码整洁。

## 发版与 CI

| # | 缺陷 | 位置 | 建议改法 |
| --- | --- | --- | --- |
| 1 | CI 权限过宽 | `.github/workflows/build.yml:10-11` 在 workflow 级给了 `contents: write`，PR 构建也带写权限 | 顶层改成 `contents: read`，只在 `release` job 单独声明 `contents: write` |
| 2 | iOS 构建定义重复 | `.github/workflows/ios-unsigned.yml` 和 `build.yml` 的 `ios-unsigned` job 重复；只有前者有 `Route pub SSH dependencies through HTTPS` 这一步 | 二选一保留，并补齐 SSH→HTTPS 改写步骤 |
| 3 | README 版本号过期 | `README.md:22,244` 与 `README.zh-CN.md:19,220` 仍写 `3.0.0-alpha.3`，`pubspec.yaml:5` 是 `3.0.0-alpha.4+17` | 四处一起改成当前版本，并确认英文版和中文版一致 |
| 4 | Flutter SDK 下限写低了 | `pubspec.yaml:9` 写 `flutter: ">=3.24.0"`，但 `sdk: ^3.14.0` 和 CI 固定的 3.50.1 实际要求 3.50 一代 | 改成 `>=3.50.0`，和 README、CI 对齐 |

## 文档一致性

| # | 缺陷 | 位置 | 建议改法 |
| --- | --- | --- | --- |
| 5 | PARITY.md 的 Web 条目已失效 | `PARITY.md:18,23,34` 讲 PWA、CanvasKit web、IndexedDB、File System Access，和 README「Flutter 客户端不包含 Web/PWA 目标」冲突 | 删除，或按当前平台事实重写 |
| 6 | PARITY.md 的提醒机制描述与实际不符 | `PARITY.md:27-30` 说只有前台 60 s 间隔、没有后台原生服务；README 说原生提醒、Windows 托盘驻留时照常运行 | 按 `lib/state/reminder_service.dart` 的实际实现重写 |
| 7 | PARITY.md 引用了不存在的文件 | `PARITY.md:47` 引用 `tools/cdp_shot.mjs`，但 `tools/` 目录不存在 | 删掉这句，或补脚本并写清用途和运行方式 |

## 代码整洁

| # | 缺陷 | 位置 | 建议改法 |
| --- | --- | --- | --- |
| 8 | 超大 Dart 文件 | `mobile_vertical_timeline_home.dart` 3025 行、`vertical_timeline_model.dart` 1730、`feelings_messages.dart` 1583、`vertical_timeline_cards.dart` 1487、`engine_store.dart` 1443 | 先拆 timeline 三个，按职责拆成 model / painter / cards / view 四层 |
| 9 | release 构建可能仍在打日志 | `lib/` 下 38 处 `print` / `debugPrint`，只有 6 处出现 `kDebugMode` / `kReleaseMode` | 逐处确认；需要保留的加 `kDebugMode` 包裹，或统一走一个可关闭的 logger |

## 验收

全部改完后至少跑一遍：

```bash
flutter analyze
flutter test
flutter test test/contract/dataset_engine_contract_test.dart
```

涉及 CI 的改动，另开分支推一次 PR，确认 `verify` job 通过、PR 构建没有多余权限。
