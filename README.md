# The Valence Project · Flutter

Flutter port of **The Valence Project**, built on the
[`valance_ui`](https://github.com/Mizauka/ValanceUIFlutter) package. The
implementation keeps the Vue original's flat-geometric design language: square /
true-circle / pill geometry, M3 Expressive 35-shape morphs, zero shadows,
rice-white light and cool-slate dark surfaces, and the orange / teal accent pair.

## Journal data and licensing

The extended Journal database is split under `assets/data/journal/` into
general psychoactive substances, prescription psychiatric medicines, Class
II/Class I reference groups, and a hidden black-zone group.
Category visibility is opt-in and each category has its own risk notice.
DDI rules are split into `assets/data/ddi/base.json` and
`assets/data/ddi/journal.json`; the checker only exposes drug classes that are
present in an enabled category.

The client is licensed under GPL-3.0 (`LICENSE`); bundled drug data is
CC BY-SA 4.0 (`LICENSE-DATA`). Third-party MIT notices — including
[Oyama's HRT Tracker](https://github.com/SmirnovaOyama/Oyama-s-HRT-Tracker)
(Copyright (c) 2025 Joseph Smirnova Oyama, MIT License) via `ValencePKPD` and
`ValenceDrugDataList` — are preserved in
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).

## Run

```bash
git clone git@github.com:Mizauka/ValanceFlutter.git
cd ValanceFlutter
flutter pub get
flutter run -d windows        # or chrome / android / ios
```

The `valance_ui` dependency is fetched from
[ValanceUIFlutter](https://github.com/Mizauka/ValanceUIFlutter); the original
Vue monorepos are not needed.

Requirements: Flutter 3.50+ / Dart 3.14+ (Material 3 ships as the
`material_ui` package in this SDK line).

### Android

The project is configured for Android SDK 37, build-tools 36, NDK
`28.2.13676358` and CMake 3.22.1. With the Android SDK and an emulator/device
connected:

```bash
flutter devices
flutter run -d emulator-5554        # debug + hot reload
flutter build apk --release         # build/app/outputs/flutter-apk/app-release.apk
```

`flutter doctor` should report `Android toolchain` and `Connected device` as
healthy. The debug APK was verified on a Medium Phone API 37 emulator,
including hot reload and DevFS sync.

### Windows

The Windows runner uses a Flutter-drawn title bar with native drag, minimize,
maximize/restore and close actions. The window itself is still a normal DWM
window: Windows keeps drawing the rounded shell and drop shadow. The minimum
window size is the iPhone SE logical viewport, `375 × 667`.

### Windows debug troubleshooting

If `flutter run -d windows` stops with
`PathAccessException: Creation of temporary directory failed` for
`%LOCALAPPDATA%\Temp`, the built executable is probably inheriting a sandbox
Low mandatory-integrity label, which blocks writes to the Medium-integrity Temp
folder. Reset the project tree to Medium integrity and rebuild:

```powershell
icacls "<project>" /setintegritylevel "(OI)(CI)M"
icacls "<project>\flutter_app" /setintegritylevel "(OI)(CI)M"
icacls "<project>\flutter_app\build" /setintegritylevel "(OI)(CI)M" /T
flutter clean
flutter run -d windows
```

## What is implemented

- **Three responsive workbench tiers** — desktop 3-pane, dual 1–2 / 2–3 split
  with one shared ratio, and phone push-drawer + floating four-item dock +
  draggable dock sheet.
- **Full PK/PD engine** — one-compartment Bateman, exact two-compartment
  eigenvalues, three-compartment depot cascade with repeated-root limits,
  route-specific parameters, ratio interpolation, OU–Kalman + RTS smoothing,
  Widmark alcohol, HRT target bands, 3,041-journal-substance catalog.
- **Interactive SVG-class charts** — pixel-bucket decimation, 68 % / 95 %
  confidence bands, measured-lab markers, dose ticks, time-window scrubber,
  wheel / pinch zoom, pan, double-click reset, hover telemetry, CSV / JSON / TXT
  export.
- **Every workspace view** — curve, add dose, multi-drug plan presets, dose
  editor, calibration, inspector, drug detail, custom drug, plans, help / DDI,
  credits, settings.
- **Persistence and platform integration** — SharedPreferences storage,
  JSON import/export through native/browser file dialogs, Chromium File System
  Access folder sync with IndexedDB-persisted directory handles and
  re-authorization, PWA install prompt and Notification API on web, native
  folder sync on desktop, foreground plan-reminder scheduler with notification
  fallback to toasts, Android system-back gesture handling for overlays.
- **Localisation** — zh-CN / zh-TW / en / ja, system-locale detection,
  runtime switching with origin-aware circular theme reveal.
- **Bundled CJK font** — Noto Sans SC is shipped as an asset so CanvasKit web
  builds render Chinese/Japanese instead of tofu.

## Verification

```bash
flutter analyze
flutter test
flutter test --run-skipped --update-goldens test/visual_snapshots_test.dart
```

`test/visual_snapshots_test.dart` renders the desktop, dual and phone shells in
light/dark and the core panels/forms. Goldens are tagged `golden` because dates
and relative dose timestamps are intentionally live; the normal test run skips
them. `test/dose_flow_test.dart` exercises the real add-dose → save flow, and
`test/interact_test.dart` walks every activity section, workspace tab and mobile
destination.

A comparison harness lives in the repository root (`tools/cdp_shot.mjs`); it
captures the Vue app through Chrome DevTools Protocol at identical viewports for
side-by-side screenshots.
