import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

/// Emits diagnostic logs only in debug builds so release binaries never leak
/// internal error messages or storage diagnostics to system logs.
void appLog(String message) {
  if (kDebugMode) {
    debugPrint(message);
  }
}
