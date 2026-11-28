import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads the host OS's single primary accent color (Windows DWM accent /
/// Android Material You `system_accent1_500`) as a `#RRGGBB` hex string so
/// `ValanceUIFlutter`'s Monet engine can regenerate primary/secondary tokens.
class SystemAccentBridge {
  SystemAccentBridge._();

  static const MethodChannel _channel = MethodChannel('valence/system_theme');

  static Future<String?> getSystemAccentColor() async {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.windows &&
        defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final result = await _channel.invokeMethod<String>('getSystemAccentColor');
      if (result == null || result.trim().isEmpty) return null;
      return result.trim();
    } catch (_) {
      return null;
    }
  }
}
