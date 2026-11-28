import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin bridge to the custom Windows frame implemented by the runner.
///
/// The runner keeps the native (DWM) rounded corners and shadow, but makes the
/// client area cover the whole window. Window chrome is therefore drawn by
/// Flutter, while drag/minimize/maximize/close stay native.
class WindowBridge {
  WindowBridge._();

  static const MethodChannel _channel = MethodChannel('valence/window');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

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
    await _invoke('toggleMaximize');
  }

  static Future<void> close() async {
    if (!isSupported) return;
    await _invoke('close');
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
