import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'state/app_scope.dart';
import 'state/reminder_service.dart';
import 'ui/valence_shell.dart';
import 'ui/widgets/window_resize_frame.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
    if (!mounted) return;
    _controller.theme.updatePlatformBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    _reminders = ReminderService(_controller)..start();
    setState(() => _ready = true);
    if (bootError != null) {
      _controller.toast.show(
        '${_controller.messages.errors.engineInitPrefix}$bootError',
        tone: VlToastTone.error,
      );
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
      return ListenableBuilder(
        listenable: _controller.theme,
        builder: (context, _) {
          final tokens = _controller.theme.tokens;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            themeAnimationDuration: Duration.zero,
            theme: _controller.theme.materialTheme,
            home: Scaffold(
              backgroundColor: tokens.bgBase,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: tokens.primary.base,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'VALENCE',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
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
        listenable: Listenable.merge([controller.theme, controller.locale]),
        builder: (context, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: controller.messages.documentTitle,
            theme: controller.theme.materialTheme,
            themeAnimationDuration: Duration.zero,
            scrollBehavior: const VlScrollBehavior(),
            builder: (context, child) => VlThemeRippleHost(
              key: const ValueKey('vl-root-theme-ripple'),
              controller: controller.theme,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Scaffold(
              resizeToAvoidBottomInset: false,
              body: WindowResizeFrame(child: ValenceShell()),
            ),
          );
        },
      ),
    );
  }
}
