import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'services/window_bridge.dart';
import 'state/app_preferences_store.dart' show VlFontScalePreference;
import 'state/app_scope.dart';
import 'state/reminder_service.dart';
import 'ui/valence_shell.dart';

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
  binding.deferFirstFrame();
  runApp(const ValenceBootstrapApp());
}

class ValenceBootstrapApp extends StatefulWidget {
  const ValenceBootstrapApp({super.key});

  @override
  State<ValenceBootstrapApp> createState() => _ValenceBootstrapAppState();
}

class _ValenceBootstrapAppState extends State<ValenceBootstrapApp>
    with WidgetsBindingObserver {
  final ValenceAppController _controller = ValenceAppController();
  ReminderService? _reminders;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_boot());
  }

  Future<void> _boot() async {
    Object? bootError;
    try {
      await _controller.init();
    } catch (error) {
      bootError = error;
    }
    if (!mounted) {
      WidgetsBinding.instance.allowFirstFrame();
      return;
    }
    _controller.theme.updatePlatformBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    _reminders = ReminderService(_controller)..start();
    _controller.onSyncReminders = _reminders!.syncNativeSchedule;
    setState(() => _ready = true);
    WidgetsBinding.instance.allowFirstFrame();
    if (bootError == null) {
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
      _controller.engine.refreshActiveDdiWarnings();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_controller.engine.flush());
      unawaited(_controller.workbench.flush());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reminders?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const SizedBox.shrink();
    }
    return ValenceRootApp(controller: _controller);
  }
}

class ValenceRootApp extends StatelessWidget {
  const ValenceRootApp({super.key, required this.controller});

  final ValenceAppController controller;

  @override
  Widget build(BuildContext context) {
    return ValenceScope(
      controller: controller,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          controller.theme,
          controller.locale,
          controller.prefs,
        ]),
        builder: (context, _) {
          if (WindowBridge.isSupported) {
            WindowBridge.ensureInitialized();
            unawaited(
              WindowBridge.syncTheme(
                isDark: controller.theme.resolvedTheme == VlResolvedTheme.dark,
                backgroundColor: controller.theme.tokens.bgBase,
              ),
            );
          }
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: controller.messages.documentTitle,
            theme: controller.theme.materialTheme,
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
              final doneLabel = switch (controller.locale.locale) {
                VlLocale.en => 'Done',
                VlLocale.zhTW => '完成',
                VlLocale.ja => '完了',
                VlLocale.zhCN => '完成',
              };
              return MediaQuery(
                data: media.copyWith(textScaler: scaler),
                child: DefaultTextStyle.merge(
                  style: fontStyle,
                  child: VlThemeRippleHost(
                    key: const ValueKey('vl-root-theme-ripple'),
                    controller: controller.theme,
                    child: VlIosKeyboardAccessoryHost(
                      doneLabel: doneLabel,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              );
            },
            home: const Scaffold(
              resizeToAvoidBottomInset: false,
              body: ValenceShell(),
            ),
          );
        },
      ),
    );
  }
}
