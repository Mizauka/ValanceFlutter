# The Valence Project · Flutter

[English](README.md) · **中文**

一个离线优先的药代动力学 / 药效动力学工作台，面向 HRT 与精神活性物质：模拟血药
浓度曲线、用真实化验值校准、跟踪耐受与相互作用、记录用药历史——以及在同一时间轴
上记下「当时是什么感觉」。

全部数据留在你自己的设备上。没有账号、没有统计、没有服务器。

> **这不是医疗建议。** 本项目是减害与自我观察工具，不是医疗器械。模型是对公开
> PK/PD 资料的简化近似，个体差异很大。不要用应用里的曲线决定剂量；任何医疗决定
> 请咨询有资质的临床医生。

## 一览

| | |
|---|---|
| 版本 | `3.0.0-alpha.7` |
| 平台 | Windows 10/11 · Android · iOS（未签名构建） · Web（Wasm + JS） |
| 引擎 | [`valence_pkpd`](https://github.com/Mizauka/ValencePKPD) — 纯 Dart，MIT |
| 设计系统 | [`valance_ui`](https://github.com/Mizauka/ValanceUIFlutter) — MIT |
| 数据集 | [`valence_drug_data_list`](https://github.com/Mizauka/ValenceDrugDataList) — 2,970 种物质，CC BY-SA 4.0 |
| 许可 | 应用 GPL-3.0 · 数据 CC BY-SA 4.0 · 包 MIT |

## 能做什么

### 模拟

- 一室 Bateman 吸收、精确二室特征根、三室储库级联（含重根/共点极限的保护分支）。
- 给药途径：口服、舌下（四档含服时长）、经皮凝胶（三个涂抹部位）、贴片（零阶
  释放，缺标称速率时退化为一级「假库」）、肌注油剂（快/慢双库）、静推、以及
  Widmark 酒精零级消除。
- 每个物质带分子量、酯/盐当量换算、分途径参数与异速体重缩放。
- 每个给药事件预编译成「时间 → 药量」函数；编辑一次，多年历史一次重算。

### 校准

- 比率校准，以及带 RTS 反向平滑的 OU–Kalman 校准。
- 在模拟曲线上叠加 68 % / 95 % 置信带，并用实测血检值作为锚点。
- 校准按物质族进行：一个酯的化验值会影响整个族。

### 理解

- 16 个物质类别、54 条药物相互作用规则。每条规则都带 `sources` 与 `reviewed_at`；
  只展示你已启用分类中的类别。
- 剂量分级（轻 / 常用 / 强 / 危险）、24 小时累计剂量负荷，以及给药表单上的高危
  拦截。
- 受体耐受 ODE（`dR/dt = kRec·(1−R) − kDown·S·R`），含恢复半衰期；维持类药物的
  靶点占有率；以及耐受时间轴。

### 记录

- 用药日志：途径、剂量单位、凝胶部位、贴片佩戴窗口、舌下档位。
- 周期方案与原生提醒（15 分钟补发窗口；Windows 下驻留托盘时仍然运行），并带
  依从性保护。
- **感受**：效价 / 唤醒 / 离散度三个坐标加情境标签，保存时冻结一份当时的药理快照。
- 把「那段时间的感觉」与「模型认为当时体内有什么」做相关，另有 26 条本地确定性
  建议规则（不调用 LLM、不联网）。
- 一个经过隐私清洗的每周 Markdown 提示词，由你自己复制到任意外部大模型；应用本身
  不会发送任何内容。

### 看见

- 血药浓度图、主观药效图、耐受时间轴。
- 像素桶抽稀、双指/滚轮缩放、平移、时间窗刷选、悬停遥测、给药刻度、化验点标记，
  以及 CSV / JSON / TXT 导出（存文件；没有文件对话框时复制到剪贴板）。
- 三档响应式：桌面三栏工作台；平板 1–2 / 2–3 双栏、共享分栏比例；手机为挤压式
  侧边栏 + 悬浮底栏 + 可拖拽停靠面板。
- 四语文案（zh-CN、zh-TW、en、ja）；6 套标准配色、带三种谐波模式的 Monet 取色、
  9 套 Pride 配色，以及 Monet / Simple / OLED 三种表面模式。

## 架构

```
valence_app                    本仓库（GPL-3.0）
├── valance_ui                 设计系统、图表外壳、手势（MIT）
├── valence_pkpd               PK/PD、DDI、校准、耐受（MIT）
└── valence_drug_data_list     数据集与清单（代码 MIT，数据 CC BY-SA）
        └── 通过契约测试与 valence_pkpd 对齐
```

应用通过 **Git tag** 依赖三个包，从不使用本地路径。`melos.yaml` 在开发时把它们
连成工作区，`scripts/bump.*` 在发版前统一改写 ref。

应用内部：

```
lib/
  engine/        # valence_pkpd 的再导出
  features/      # 感受模块（domain / state / ui）
  i18n/          # 四语文案 + 分领域消息包
  services/      # 平台桥（IO、窗口外观、系统取色）
  state/         # 状态：引擎、工作台、设置、颜色、持久化
  ui/            # 外壳、面板、页面、图表、控件
test/            # 引擎、状态、UI、契约、金样
```

引擎是不依赖 Flutter 的纯 Dart，可跑 `dart test`、可进 isolate、也可做 CLI。
数据集的正确性由 CI 里的契约测试保证：2,970 条记录全部经过引擎的严格解析。

## 平台

| 平台 | 状态 | 说明 |
|---|---|---|
| Windows 10/11 x64 | 已发布 | Flutter 绘制的标题栏 + 原生 DWM 外壳；驻留托盘时提醒照常运行；最小窗口 375 × 667 |
| Android | 已发布 | `arm64-v8a` 与 `x86_64` APK；系统返回、键盘避让、安全区适配 |
| iOS | 测试构建 | 未签名 IPA，供侧载测试；在 macOS runner 上构建，暂未上架 |
| Web（Wasm + JS） | 已发布 | 通过 GitHub Pages 部署；`--wasm` 编译（带 CanvasKit JS 回退），基于 `sqlite3mc.wasm` + IndexedDB 全库加密；支持浏览器文件导入/导出（不含文件夹同步与系统通知） |

## 构建与运行

要求：**Flutter 3.50.1（stable）/ Dart 3.14+**。这一代 SDK 的 Material 3 以
`material_ui` 包提供。

```bash
git clone https://github.com/Mizauka/ValanceFlutter.git
cd ValanceFlutter
flutter pub get
flutter run -d windows        # 或已连接的 Android / iOS 设备
```

首次 `pub get` 会从三个包的 Git tag 拉取依赖。

### Android

Android 构建使用 Flutter 3.50.1 stable 工具链自带的 SDK、build-tools、NDK 与
CMake 版本。

```bash
flutter devices
flutter run -d emulator-5554
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

### Windows

```bash
flutter run -d windows
flutter build windows --release
```

<details>
<summary>Windows 调试故障排查</summary>

如果构建以
`PathAccessException: Creation of temporary directory failed`
（针对 `%LOCALAPPDATA%\Temp`）中断，通常是可执行文件继承了沙箱的低完整性级别。
把工程树重置为中等完整性后重新构建：

```powershell
icacls "<project>" /setintegritylevel "(OI)(CI)M"
icacls "<project>\build" /setintegritylevel "(OI)(CI)M" /T
flutter clean
flutter run -d windows
```

</details>

### 验证

```bash
flutter analyze
flutter test
```

金样测试带 `golden` 标签，默认跳过（日期与相对给药时间是有意实时的）。更新金样：

```bash
flutter test --run-skipped --update-goldens test/visual_snapshots_test.dart
```

CI 中的 `verify` 任务会跑 `flutter analyze` 与完整测试套件，所有平台构建都依赖它；
推送 `v*` tag 时会把 Windows、Android、未签名 iOS 与 Web 产物发布到 GitHub Releases；
推送到 `main` 时会自动部署 Web 版本至 GitHub Pages。

## 数据与出处

内置数据集不是「随手编的」：每条记录都带模型类型、分途径参数、单位与 DDI 类别；
测试套件拒绝任何缺少正的表观分布容积、半衰期、吸收速率与生物利用度的记录。

| 数据集 | 内容 |
|---|---|
| `hrtDrugs.json` | 18 种 HRT 物质（雌二醇酯类、CPA、比卡鲁胺、睾酮酯类、黄体酮等） |
| `general/*.json` | 175 种非处方、补充剂与处方药 |
| `journal/common_psychoactive.json` | 17 种常见精神活性物质 |
| `journal/prescription_psychiatric.json` | 195 种精神科处方药 |
| `journal/china_class2.json` / `china_class1.json` | 100 / 1,087 条参考条目 |
| `journal/black_zone.json` | 1,378 条，默认隐藏 |

Journal 分类是**选择性开启**的，每类都有自己的风险提示；DDI 检查器只暴露你已启用
分类中的类别。

模型与数据来源，一并致谢：

- [Oyama's HRT Tracker](https://github.com/SmirnovaOyama/Oyama-s-HRT-Tracker)
  （MIT，© 2025 Joseph Smirnova Oyama）—— PK 模型结构与参数。
- LaoZhong-Mihari 的
  [HRT-Recorder](https://github.com/LaoZhong-Mihari/HRT-Recorder-PKcomponent-Test)
  —— 上述项目移植并扩展的最初 Swift PK 实现。
- [Transmtf-HRT-Tracker](https://github.com/TransmtfTeam/Transmtf-HRT-Tracker)
  （MIT，© 2025 Transmtf Team）—— 模型参考。
- [PsychonautWiki](https://psychonautwiki.org/)、TripSit、Wikipedia、Wikidata
  —— Journal 数据集的上游物质资料。
- [Transfeminine Science](https://transfemscience.org/)、
  [hrt.mahiro.uk](https://hrt.mahiro.uk/)、
  [Oyama Journal](https://journal.mahiro.uk/) —— 临床与 PK 参考。

本项目与上述项目没有隶属关系。

## 隐私

- 没有账号、没有统计、没有后端。唯一的网络行为是你主动点击的链接。
- 用户数据与隐私偏好均存入全库加密的 Drift SQLite 数据库（`SQLite3MultipleCiphers`，
  Web 端为 `sqlite3mc.wasm` + IndexedDB），由系统安全存储中的随机 256-bit 密钥
  （Web 端为不可导出的 WebCrypto 密钥）保护，并支持可选的应用口令锁；
  `SharedPreferences` 仅保留首帧主题与语言键。桌面端文件夹同步只写入你自己选择的目录，
  没有任何云端组件。
- 每周 AI 提示词在本地生成，只进剪贴板或文本文件；应用不会发送它。

## 状态

`3.0.0-alpha.7` —— alpha。数据信封已版本化，旧备份导入时会生成修复报告；但在
1.0 之前，存储格式、参数与界面仍可能偶发破坏性变更。构建未签名，暂未上架。

欢迎提交 issue 与复现报告，尤其是**带文献出处的模型修正**。

## 许可

- **应用代码** —— GNU GPL v3.0，见 [`LICENSE`](LICENSE)。
- **内置数据集** —— CC BY-SA 4.0，见 [`LICENSE-DATA`](LICENSE-DATA)。
- **生态包** —— MIT（`valance_ui`、`valence_pkpd`，以及
  `valence_drug_data_list` 的代码）。
- **第三方声明** —— [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md)。
