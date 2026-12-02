import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin bridge to the native Windows frameless runner.
///
/// The runner preserves native DWM frame insets (`AdjustWindowRectExForDpi`)
/// so Windows handles resizing, rounded corners, shadow, and Aero Snap
/// natively without Dart overlay hit-testing, while pushing maximize-state
/// updates back to Flutter on state transitions only.
enum WindowResizeEdge {
  left(10, SystemMouseCursors.resizeLeftRight),
  right(11, SystemMouseCursors.resizeLeftRight),
  top(12, SystemMouseCursors.resizeUpDown),
  topLeft(13, SystemMouseCursors.resizeUpLeftDownRight),
  topRight(14, SystemMouseCursors.resizeUpRightDownLeft),
  bottom(15, SystemMouseCursors.resizeUpDown),
  bottomLeft(16, SystemMouseCursors.resizeUpLeftDownRight),
  bottomRight(17, SystemMouseCursors.resizeUpRightDownLeft);

  const WindowResizeEdge(this.hitTest, this.cursor);

  final int hitTest;
  final MouseCursor cursor;
}

class WindowBridge {
  WindowBridge._();

  static const MethodChannel _channel = MethodChannel('valence/window');
  static final ValueNotifier<bool> _maximized = ValueNotifier<bool>(false);
  static final List<VoidCallback> _backListeners = <VoidCallback>[];
  static bool _initialized = false;
  static bool? _lastDark;
  static int? _lastBgArgb;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  static void addBackListener(VoidCallback listener) {
    ensureInitialized();
    if (!_backListeners.contains(listener)) {
      _backListeners.add(listener);
    }
  }

  static void removeBackListener(VoidCallback listener) {
    _backListeners.remove(listener);
  }

  /// Reactive maximized state updated directly by native `WM_SIZE` transitions
  /// instead of polling on every resize metric tick.
  static ValueListenable<bool> get maximizedListenable {
    ensureInitialized();
    return _maximized;
  }

  static void ensureInitialized() {
    if (_initialized || !isSupported) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onMaximizedChanged' && call.arguments is bool) {
        _maximized.value = call.arguments as bool;
      } else if (call.method == 'onSystemBack') {
        for (final cb in List<VoidCallback>.of(_backListeners)) {
          cb();
        }
      }
    });
    unawaited(
      isMaximized().then((value) {
        _maximized.value = value;
      }),
    );
  }

  static Future<void> syncTheme({
    required bool isDark,
    required Color backgroundColor,
  }) async {
    if (!isSupported) return;
    final argb = backgroundColor.toARGB32();
    if (_lastDark == isDark && _lastBgArgb == argb) return;
    _lastDark = isDark;
    _lastBgArgb = argb;
    try {
      await _channel.invokeMethod<void>('syncTheme', <String, Object>{
        'dark': isDark,
        'bgColor': argb,
      });
    } on MissingPluginException {
      // Running in widget tests or on a non-Windows host.
    } on PlatformException {
      // Window is already closing; ignore.
    }
  }

  static Future<void> startDragging() async {
    if (!isSupported) return;
    await _invoke('startDragging');
  }

  static Future<void> minimize() async {
    if (!isSupported) return;
    await _invoke('minimize');
  }

  static Future<void> toggleMaximize() async {
    if (!isSupported) return;
    ensureInitialized();
    try {
      final next = await _channel.invokeMethod<bool>('toggleMaximize');
      if (next != null) {
        _maximized.value = next;
      }
    } on MissingPluginException {
      // Running on a non-Windows host.
    } on PlatformException {
      // Window is already closing; ignore.
    }
  }

  static Future<void> close() async {
    if (!isSupported) return;
    await _invoke('close');
  }

  static Future<void> startResize(WindowResizeEdge edge) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('startResize', edge.hitTest);
    } on MissingPluginException {
      // Running on a non-Windows host.
    } on PlatformException {
      // Window is already closing; ignore.
    }
  }

  static Future<bool> isMaximized() async {
    if (!isSupported) return false;
    try {
      final value = await _channel.invokeMethod<bool>('isMaximized');
      return value ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // Running on a non-Windows host.
    } on PlatformException {
      // Window is already closing; ignore.
    }
  }
}
