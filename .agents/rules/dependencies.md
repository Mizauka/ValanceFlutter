# 依赖与发版

适用：改 `pubspec.yaml`、升级三个外部包、打 tag 之前。

## 规则

- 三个外部包只写 Git tag：`valance_ui`、`valence_pkpd`、`valence_drug_data_list`。禁止提交 `path:` 依赖。
- 本地联调：用 `melos bootstrap` 把 `../ValanceUIFlutter` 等工作区连起来；临时覆盖写进 `pubspec_overrides.yaml`（已在 `.gitignore` 里），确认前删掉。
- 升级引用统一走 `./scripts/bump.sh`：
  - 默认 pin 各仓最新 tag，没有 tag 就退回 HEAD SHA；
  - `--sha` 用精确 SHA（夜间模式）；
  - `--commit` 顺带提交 `pubspec.yaml` + `pubspec.lock`；
  - `--skip-tests` 只跑 `flutter pub get` + `flutter analyze`。
- 脚本会临时移走 `pubspec_overrides.yaml`、重新 `flutter pub get`，保证生成的 lock 是 CI-clean 的。
- 不手改 `pubspec.lock` 里的 `resolved-ref`。
- 发版顺序：改 `pubspec.yaml` 的 `version` → 同步 `README.md` 与 `README.zh-CN.md` 的版本表和平台说明 → 打 `vX.Y.Z` tag → 推送。
- CI（`.github/workflows/build.yml`）在 tag 上产出 Windows x64 zip、Android APK（arm64-v8a / x86_64）、iOS 未签名 IPA 与 Web 静态包（`valence-web.zip`），并发布 GitHub Release；`.github/workflows/pages.yml` 在推送到 `main` 时构建并部署 Web（Wasm + JS）至 GitHub Pages。tag 名带 `-alpha` / `-beta` 时自动标 prerelease。
- 工具链固定：Flutter 3.50.1 stable、Java 17、Android SDK 36、build-tools 36.0.0、NDK 28.2.13676358、CMake 3.22.1。改这些要同步改 `.github/workflows/build.yml` 与 `.github/workflows/pages.yml`。

## 例子

别这样写：

```yaml
valance_ui:
  path: ../ValanceUIFlutter
```

这样写：

```yaml
valance_ui:
  git:
    url: https://github.com/Mizauka/ValanceUIFlutter.git
    ref: v0.5.0-alpha.20
```
