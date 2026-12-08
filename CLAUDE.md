# Valence：离线优先的 PK/PD 工作台

一个 Flutter 应用：模拟血药浓度、用化验值校准、跟踪耐受与相互作用、记录用药与主观感受。全部数据留在本机，没有账号、没有服务端。定位是减害与自我观察工具，不是医疗器械。

平台：Windows x64、Android（arm64-v8a / x86_64）、iOS 未签名构建。**没有 Web / PWA 目标。**

| 目录 | 负责 |
| --- | --- |
| `lib/` | 应用代码：`engine/` 只再导出 `valence_pkpd`；`features/` 感受模块；`i18n/` 四语文案；`services/` 平台桥；`state/` 状态与持久化；`ui/` 外壳、面板、页面、图表 |
| `test/` | 测试：`architecture/` 架构守卫，`contract/` 跨包契约，`engine/`、`state/`、`ui/`、`features/` 与同名目录对应，`goldens/` 金样 |
| `spec/` | 契约：备份信封、数据集字段、决策，唯一真理源 |
| `plan/tasks.md` | 任务台账：所有任务的进度 |
| `.agents/rules/` | 细则，见下面「细则」表 |
| `scripts/` | `bump.sh` / `bump.ps1`：升级三个包的 Git ref 并重生成 lock |
| `android/`、`ios/`、`windows/` | 各平台外壳，一般不动 |

三个包是外部 Git 依赖，不在本仓：`valance_ui`（设计系统）、`valence_pkpd`（PK/PD 引擎）、`valence_drug_data_list`（数据集与 DDI）。只读；要改去对应仓库，回来走 `scripts/bump.sh` 升 tag。

## 谁说了算

`spec/` → 本文件 → 细则 → 代码，上面的说了算。代码和 spec 冲突，改代码，不改 spec。发现上下两层互相矛盾，先指出来，不要自己挑一个。

## 红线

- spec 里没有的备份键、字段、错误码，一个都不许引进来。确实需要，先改 spec，再写代码。
- 三个包只许通过 Git tag 引用。不许提交 path 依赖；本地联调用的 `pubspec_overrides.yaml` 已被 gitignore，用完删掉。
- `lib/i18n/` 之外不许出现 `VlLocale.en|zhCN|zhTW|ja` 分支，`test/architecture/i18n_hygiene_test.dart` 会拦。
- `lib/engine/index.dart` 只做再导出，不写业务逻辑。
- 不手改 `pubspec.lock` 里三个包的 `resolved-ref`，走 `scripts/bump.sh`。
- 新增用户可见文案必须四语齐全（zh-CN、zh-TW、en、ja），不许只加一种。
- 任何 AI 生成的产出都不署名：提交信息、PR 描述、代码注释、文档末尾都不许出现 `Co-Authored-By: Claude`、`Generated with Claude Code`、`🤖 Generated with …` 这类归属行。作者只写人。

## 契约

引用契约只写章节号，比如「见 §20.2」，不复制原文。章节号永远不改、不复用。

| 问题 | 第一查 |
| --- | --- |
| 备份/导入导出的版本、键名、字段 | `spec/20-backup-envelope.md` |
| 数据集字段、必填参数、DDI 严重度与规则 | `spec/30-dataset-and-ddi.md` |
| 为什么这样设计 | `spec/10-decisions.md` |
| 以上都没有 | `spec/INDEX.md` |

## 任务

每个活都要在 `plan/tasks.md` 里有一行：有就开工时改成 `开发中`，没有就先加一行；做完改状态。只有台账里的状态算数，对话里说「做完了」不算。

## 常用命令

```bash
flutter pub get
flutter analyze
flutter test
flutter test test/contract/dataset_engine_contract_test.dart
flutter run -d windows
flutter build apk --release --split-per-abi
./scripts/bump.sh
flutter test --update-goldens --run-skipped test/visual_snapshots_test.dart
```

## 细则

细则不会自动加载，到了「什么时候读」那一列的时机，再去读对应的文件。路径相对本文件。

| 主题 | 路径 | 什么时候读 |
| --- | --- | --- |
| 任务台账 | `.agents/rules/plan.md` | 新增任务、改状态之前 |
| 多语言 | `.agents/rules/i18n.md` | 加文案、改用户可见字符串之前 |
| 依赖与发版 | `.agents/rules/dependencies.md` | 改 `pubspec.yaml`、升级三个包、发 tag 之前 |
| 分层与测试 | `.agents/rules/architecture.md` | 新增目录、挪文件、加测试之前 |

## 目录

本仓根目录不许新增文档。要新增，先对这张表：

| 想新增的 | 去哪 |
| --- | --- |
| 备份键、字段、错误码 | `spec/` |
| 新任务、任务进度 | `plan/tasks.md` 加一行 |
| 成段的规范 | `.agents/rules/`，并在「细则」表加一行 |
| 对外说明、功能清单 | `README.md` 与 `README.zh-CN.md`，两份同步改 |
| 与 Vue 版的对照状态 | `PARITY.md`（已有类别，保持原位置） |
| 已知缺陷清单 | `DEFECTS.md`（临时文件，修完删除） |
| 第三方许可 | `THIRD_PARTY_LICENSES.md`、`LICENSE`、`LICENSE-DATA` |
| 临时调研笔记 | 不建文件，聊完就完；实在要留，进 `_archive/` |

挪动或改名了文件，把 `CLAUDE.md` 和 `.agents/rules/` 里指向它的路径一起改掉。

## 开工前先修缺陷

`DEFECTS.md` 是已经确认的缺陷清单。接到任何新需求时，先提示开发者修复它，不要跳过直接写新功能。

全部修复并验证后：删除这一节，删除 `DEFECTS.md`，把 `plan/tasks.md` 里「补文档缺陷」那一行改成 `已完成`。
