# 10 决策记录

每条记录回答一个问题：为什么这样设计。改契约时，如果推翻了之前的决定，新写一条，旧的那条标「已被 §10.N 取代」，不要删。

## §10.1 三个包走 Git tag，不走路径依赖

- 日期：2026-12-04
- 决定：`valance_ui`、`valence_pkpd`、`valence_drug_data_list` 在 `pubspec.yaml` 里只写 `git:` + `ref:`，不写 `path:`。
- 原因：CI 和发版要能复现同一个构建；本地 workspace 联调会让人不知不觉提交路径依赖，换台机器就断。`melos.yaml` 只在开发时连工作区，`scripts/bump.sh` 统一改写 ref 并在提交前重生成 CI-clean 的 lock。
- 影响：§20 不涉及；`.agents/rules/dependencies.md`。

## §10.2 备份信封版本与应用版本号解耦

- 日期：2026-12-04
- 决定：备份信封用自己的整数 `version`（当前 2），不跟随 `pubspec.yaml` 的 `3.0.0-alpha.x`。
- 原因：应用版本每个 alpha 都在动，数据结构并不是。绑在一起会让每次发版都像改了一次数据格式，导入端无法判断兼容性。
- 影响：§20.1、§20.2。

## §10.3 过新的备份直接拒绝，不做前向兼容

- 日期：2026-12-04
- 决定：`version > maxSupportedBackupVersion` 抛 `UnsupportedBackupVersionException`，不尝试读取。
- 原因：读不懂的字段静默丢弃，用户会以为导入成功，实际已经丢数据。宁可让用户升级应用，也不做半截导入。
- 影响：§20.2。

## §10.4 内置数据集严格失败，用户自定义药宽容恢复

- 日期：2026-12-04
- 决定：内置数据集解析失败必须让测试和构建挂掉；用户备份里的自定义药先严格解析，失败后按 §20.8 修复或跳过。
- 原因：内置数据是本仓能修的，坏了要立刻发现；用户的历史数据修不了源，一条坏记录不能让整份备份全部作废。
- 影响：§20.8、§30.4。

## §10.5 文案集中到 `lib/i18n/`，用架构测试守门

- 日期：2026-12-04
- 决定：所有 `VlLocale.*` 分支只能出现在 `lib/i18n/`；领域文案拆进 `lib/i18n/domains/`。
- 原因：散落在页面里的三目表达式没人能保证四语齐全，后续模块（Feelings 等）也会各写一套。用 `test/architecture/i18n_hygiene_test.dart` 把这条规则变成测试，比写在文档里可靠。
- 影响：`.agents/rules/i18n.md`。

## §10.6 客户端不提供 Web / PWA 目标（已被 §10.8 取代）

- 日期：待补
- 决定：Flutter 客户端只构建 Windows、Android、iOS；不做 Web。
- 原因：待补。
- 影响：`README.md` 的平台表；`PARITY.md` 里残留的 Web/PWA 描述已不适用。
- 状态：**已被 §10.8 取代。**

## §10.7 本地用户数据改用 Drift + SQLite3MultipleCiphers 全库加密

- 日期：2026-12-12
- 决定：
  1. 本地用户与隐私偏好数据（用药记录、体重与化验校准、自定义药物与集合、周期计划、情绪感受、库存、自定义物质颜色、已提醒槽位、隐私应用偏好与工作台布局）不再以明文 JSON 存入 `SharedPreferences`，统一迁入由 `drift` + `sqlite3`（`sqlite3mc` 构建钩子 / Web 端 `sqlite3mc.wasm`）驱动的全库加密 SQLite 数据库。
  2. 仅保留启动首帧外观所需的非敏感键（主题 `valence-theme-v1` 与语言 `valence-locale-v1`）在 `SharedPreferences`，确保解锁界面与首屏即时应用用户主题与语言。
  3. 密钥采用信封加密架构：随机生成 256-bit 数据库主密钥（DEK）执行 `PRAGMA key = "x'...'"`；默认将 DEK 存入平台安全存储（Windows Credential Manager / Android Keystore / iOS Keychain / Web 安全存储）实现无感加密；用户在设置中开启可选「应用密码锁」时，用 PBKDF2-HMAC-SHA256 + AES-256-GCM 口令派生密钥包裹 DEK 并删除未加密 DEK，启动时必须输入口令解锁。
  4. 升级首次打开时在单个数据库事务内自动迁移 `SharedPreferences` 中遗留的明文 JSON 键，提交成功后立即清除明文键。
  5. 手动导入/导出仍遵循 §20 v1/v2 JSON 备份信封；桌面文件夹同步维持现有行为。
- 原因：本地明文 JSON 存在隐私泄露风险，且单键整包覆盖缺乏事务性与表级查询能力；`sqlite3mc` 原生通过 Dart build hooks 覆盖全平台且兼容 Web Wasm，DEK 信封架构可在无需整库 `PRAGMA rekey` 的前提下安全开启/修改/关闭应用口令锁。
- 影响：§20.9、`lib/services/database/`、`lib/state/`、`lib/features/feelings/state/`、`pubspec.yaml`。

## §10.8 支持 Flutter Web（Wasm + JS）与 GitHub Pages 部署

- 日期：2026-12-12
- 决定：
  1. 取代 §10.6，将 Flutter Web（`--wasm` 编译，带 CanvasKit JS 自动回退）列为正式交付平台之一，由 `.github/workflows/pages.yml` 在 `main` 分支自动部署到 GitHub Pages，并由 `.github/workflows/build.yml` 的 `web` job 打包 `valence-web.zip` 随 Release 发布。
  2. Web 端复用与原生一致的全库加密架构（`sqlite3mc.wasm` + IndexedDB VFS + WebCrypto 不可导出密钥，见 §10.7）。
  3. 明确 Web 端能力边界：提供浏览器文件导入/导出（`file_selector`），不包含 PWA 安装提示、Web File System Access 文件夹同步、系统通知或原生托盘/后台调度。
- 原因：免安装在线体验和跨设备临时访问价值高，且 Flutter 3.50 Wasm + `sqlite3mc.wasm` 可在纯浏览器内完整保持本地加密与离线计算，无需引入后端。
- 影响：取代 §10.6；`CLAUDE.md`、`README.md`、`README.zh-CN.md`、`PARITY.md`、`.github/workflows/build.yml`、`.github/workflows/pages.yml`、`.agents/rules/dependencies.md`。
