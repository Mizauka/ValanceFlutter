import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture gate: all localized UI copy and locale-conditional switches
/// MUST live inside `lib/i18n/` so future pillars (Feelings, Plurality) inherit
/// clean, centralized 4-locale bundles without scattered switch blocks.
void main() {
  test(
    'no hardcoded VlLocale branches exist outside lib/i18n/',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final localeBranchPattern = RegExp(
        r'\bVlLocale\.(en|zhCN|zhTW|ja)\b',
      );
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.contains('lib/i18n/')) continue;

        final lines = entity.readAsLinesSync();
        for (var idx = 0; idx < lines.length; idx++) {
          final line = lines[idx];
          if (localeBranchPattern.hasMatch(line)) {
            violations.add('$normalized:${idx + 1}: ${line.trim()}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found hardcoded VlLocale branches outside lib/i18n/. Move localized strings into lib/i18n/domains/:\n${violations.join('\n')}',
      );
    },
  );
}
