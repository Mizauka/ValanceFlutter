import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show rootBundle;

/// Loads a bundled UTF-8 text asset without spawning a background `compute()`
/// isolate in debug mode.
///
/// Flutter's `rootBundle.loadString` offloads UTF-8 decoding for assets > 50 KB
/// to a `UTF8 decode for "<key>"` worker isolate, which IDE/DAP debuggers
/// launched with `--pause-isolates-on-start` pause at ENTRY during startup.
Future<String> loadBundledAssetString(String key) async {
  if (!kDebugMode) {
    return rootBundle.loadString(key);
  }
  final data = await rootBundle.load(key);
  return utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}
