import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'i18n/i18n.dart';
import 'services/window_bridge.dart';
import 'state/app_preferences_store.dart' show VlFontScalePreference;
import 'state/app_scope.dart';
import 'state/reminder_service.dart';
import 'state/valence_theme_controller.dart';
import 'ui/valence_shell.dart';
import 'ui/widgets/privacy_blur_overlay.dart';
import 'ui/widgets/vault_lock_screen.dart';

const List<String> _deviceFontFallback = [
  'SF Pro Text',
  'SF Pro',
  'PingFang SC',
  'MiSans',
  'OPPO Sans',
  'HarmonyOS Sans SC',
  'HarmonyOS Sans',
  'Noto Sans SC',
  'Noto Sans CJK SC',
  'Microsoft YaHei UI',
  'Segoe UI',
  'sans-serif',
];

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Deferring the first frame hides the brief pre-init frame in profile/release
  // builds, but in debug mode an attached debugger pausing during boot leaves
  // the OS window completely blank; render immediately in debug mode instead.
  final deferFrame = !kDebugMode;
  if (deferFrame) {
    binding.deferFirstFrame();
  }
  runApp(ValenceBootstrapApp(deferredFirstFrame: deferFrame));
}

class ValenceBootstrapApp extends StatefulWidget {
  const ValenceBootstrapApp({super.key, this.deferredFirstFrame = false});

  final bool deferredFirstFrame;

  @override
  State<ValenceBootstrapApp> createState() => _ValenceBootstrapAppState();
}

class _ValenceBootstrapAppState extends State<ValenceBootstrapApp>
    with WidgetsBindingObserver {
  final ValenceAppController _controller = ValenceAppController();
  ReminderService? _reminders;
  bool _ready = false;
  bool _firstFrameReleased = false;

  void _releaseFirstFrameOnce() {
    if (!widget.deferredFirstFrame || _firstFrameReleased) return;
    _firstFrameReleased = true;
    WidgetsBinding.instance.allowFirstFrame();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_boot());
  }

  Future<void> _boot() async {
    Object? bootError;
    try {
      try {
        await _controller.init();
      } on Object catch (error) {
        bootError = error;
      }
      if (!mounted) return;
      _controller.theme.updatePlatformBrightness(
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
      );
      _reminders = ReminderService(_controller)..start();
      _controller.onSyncReminders = _reminders!.syncNativeSchedule;
      setState(() => _ready = true);
    } finally {
      _releaseFirstFrameOnce();
    }
    if (!mounted) return;
    if (bootError == null && !_controller.isVaultLocked) {
      unawaited(_controller.initializePlatformServices());
      if (_controller.engine.hasUnresolvedDoseDrugs) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(_controller.preloadDeferredJournalData());
        });
      }
    }

    if (bootError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller.toast.show(
          '${_controller.messages.errors.engineInitPrefix}$bootError',
          tone: VlToastTone.error,
        );
      });
    }
  }

  @override
  void didChangePlatformBrightness() {
    _controller.theme.updatePlatformBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    unawaited(_controller.refreshSystemAccentColor());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.refreshSystemAccentColor());
      if (!_controller.isVaultLocked) {
        _controller.engine.refreshActiveDdiWarnings();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (!_controller.isVaultLocked) {
        unawaited(_controller.engine.flush());
        unawaited(_controller.feelings.flush());
        unawaited(_controller.workbench.flush());
      }
    }
  }

  @override
  void dispose() {
    _releaseFirstFrameOnce();
    WidgetsBinding.instance.removeObserver(this);
    _reminders?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      final brightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
      final bg = brightness == Brightness.dark
          ? const Color(0xFF141414)
          : const Color(0xFFFFFFFF);
      return ColoredBox(color: bg);
    }
    return ValenceRootApp(controller: _controller);
  }
}

class ValenceRootApp extends StatefulWidget {
  const ValenceRootApp({super.key, required this.controller});

  final ValenceAppController controller;

  @override
  State<ValenceRootApp> createState() => _ValenceRootAppState();
}

class _ValenceRootAppState extends State<ValenceRootApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<bool> _inBackground = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.lockStatusListenable.addListener(_onLockStatusChanged);
  }

  @override
  void didUpdateWidget(covariant ValenceRootApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.lockStatusListenable.removeListener(
        _onLockStatusChanged,
      );
      widget.controller.lockStatusListenable.addListener(_onLockStatusChanged);
    }
  }

  void _onLockStatusChanged() {
    if (widget.controller.isVaultLocked) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }

  bool _shouldBlurForLifecycle(AppLifecycleState state) {
    final isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (isMobile) {
      return state != AppLifecycleState.resumed;
    }
    return state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inBackground.value = _shouldBlurForLifecycle(state);
  }

  @override
  void dispose() {
    widget.controller.lockStatusListenable.removeListener(_onLockStatusChanged);
    WidgetsBinding.instance.removeObserver(this);
    _inBackground.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ValenceScope(
      controller: controller,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          controller.theme,
          controller.locale,
          controller.prefs,
          controller.lockStatusListenable,
        ]),
        builder: (context, _) {
          final themeTokens = controller.theme is ValenceThemeController
              ? controller.theme.tokens
              : applyValenceSurfaceMode(
                  controller.theme.tokens,
                  controller.theme.surfaceMode,
                );
          final materialTheme = controller.theme is ValenceThemeController
              ? controller.theme.materialTheme
              : buildValanceMaterialTheme(themeTokens);
          if (WindowBridge.isSupported) {
            WindowBridge.ensureInitialized();
            unawaited(
              WindowBridge.syncTheme(
                isDark: controller.theme.resolvedTheme == VlResolvedTheme.dark,
                backgroundColor: themeTokens.bgBase,
              ),
            );
          }
          final allowPrivacyBlur =
              controller.prefs.blurInBackground && !controller.isVaultLocked;
          return MaterialApp(
            navigatorKey: _navigatorKey,
            debugShowCheckedModeBanner: false,
            title: controller.messages.documentTitle,
            theme: materialTheme,
            themeAnimationDuration: Duration.zero,
            scrollBehavior: const VlScrollBehavior(),
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final preference = controller.prefs.fontScalePreference;
              final isPhone =
                  VlScaleMetrics.fromWidth(media.size.width).tier ==
                  ViewportTier.phone;
              final tierBoost = isPhone ? 1.0 : 1.25;
              final rawScale = preference == VlFontScalePreference.system
                  ? media.textScaler.scale(1.0) / 1.25
                  : (preference.percent ?? 1.0) / 1.25;
              final scaler = TextScaler.linear(
                (rawScale * tierBoost).clamp(0.5, 2.0),
              );
              const fontStyle = TextStyle(
                fontFamilyFallback: _deviceFontFallback,
              );
              final doneLabel = controller.messages.dashboard.doneLabel;
              return MediaQuery(
                data: media.copyWith(textScaler: scaler),
                child: DefaultTextStyle.merge(
                  style: fontStyle,
                  child: VlThemeRippleHost(
                    key: const ValueKey('vl-root-theme-ripple'),
                    controller: controller.theme,
                    child: VlIosKeyboardAccessoryHost(
                      doneLabel: doneLabel,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          child ?? const SizedBox.shrink(),
                          ValueListenableBuilder<bool>(
                            valueListenable: _inBackground,
                            builder: (_, inBg, _) => PrivacyBlurOverlay(
                              active: inBg && allowPrivacyBlur,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
            home: Scaffold(
              resizeToAvoidBottomInset: false,
              body: controller.isVaultLocked
                  ? Builder(
                      builder: (ctx) => VlScaleScope(
                        scale: VlScaleMetrics.fromWidth(
                          MediaQuery.sizeOf(ctx).width,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            VaultLockScreen(controller: controller),
                            VlToastOverlay(
                              controller: controller.toast,
                              bottomOffset: 28,
                            ),
                          ],
                        ),
                      ),
                    )
                  : const ValenceShell(),
            ),
          );
        },
      ),
    );
  }
}
