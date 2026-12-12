import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture gate: release builds must never emit unguarded `print` or
/// `debugPrint` diagnostics. All runtime logging in `lib/` MUST route through
/// `appLog(...)` in `lib/services/app_log.dart` (which is `kDebugMode`-gated).
void main() {
  test(
    'no unguarded print or debugPrint calls exist outside lib/services/app_log.dart',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final logCallPattern = RegExp(r'(?<!\.)\b(print|debugPrint)\s*\(');
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized == 'lib/services/app_log.dart') continue;
        if (normalized.endsWith('.g.dart')) continue;

        final lines = entity.readAsLinesSync();
        for (var idx = 0; idx < lines.length; idx++) {
          final line = lines[idx];
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('*')) continue;
          if (logCallPattern.hasMatch(line)) {
            violations.add('$normalized:${idx + 1}: $trimmed');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found unguarded print/debugPrint calls in lib/. Use appLog(...) from lib/services/app_log.dart instead:\n${violations.join('\n')}',
      );
    },
  );
}
