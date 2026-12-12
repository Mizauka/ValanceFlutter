import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_log.dart';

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
      final result = await _channel.invokeMethod<String>(
        'getSystemAccentColor',
      );
      if (result == null || result.trim().isEmpty) return null;
      return result.trim();
    } on Object catch (e) {
      appLog('SystemAccentBridge.getSystemAccentColor failed: $e');
      return null;
    }
  }

  /// Reads the physical screen bottom corner radius in logical dp on Android
  /// API 31+ (`RoundedCorner.POSITION_BOTTOM_LEFT/RIGHT`), falling back to
  /// `0.0` on Windows and unsupported platforms.
  static Future<double> getDeviceCornerRadius() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return 0.0;
    }
    try {
      final result = await _channel.invokeMethod<double>(
        'getDeviceCornerRadius',
      );
      if (result == null || !result.isFinite || result < 0) return 0.0;
      return result;
    } on Object catch (e) {
      appLog('SystemAccentBridge.getDeviceCornerRadius failed: $e');
      return 0.0;
    }
  }
}
