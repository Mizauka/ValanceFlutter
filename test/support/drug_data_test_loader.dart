import 'dart:convert';
import 'dart:io';

import 'package:valence_drug_data_list/valence_drug_data_list.dart';

export 'package:valence_drug_data_list/valence_drug_data_list.dart';

String? _cachedDrugDataRoot;

String _resolveDrugDataPackageRoot() {
  if (_cachedDrugDataRoot != null) return _cachedDrugDataRoot!;
  final cfgFile = File('.dart_tool/package_config.json');
  final cfg = jsonDecode(cfgFile.readAsStringSync()) as Map<String, dynamic>;
  for (final pkg in cfg['packages'] as List<dynamic>) {
    final m = pkg as Map<String, dynamic>;
    if (m['name'] == 'valence_drug_data_list') {
      final rawUri = m['rootUri'] as String;
      final uri = Uri.parse(rawUri);
      final resolved = uri.isAbsolute
          ? uri
          : cfgFile.parent.uri.resolveUri(uri);
      _cachedDrugDataRoot = resolved.toFilePath();
      return _cachedDrugDataRoot!;
    }
  }
  throw StateError(
    'valence_drug_data_list package not found in .dart_tool/package_config.json',
  );
}

/// Synchronously reads a JSON file bundled inside `valence_drug_data_list`,
/// working identically with local path overrides and `.pub-cache` git checkouts.
String readDrugDataTextSync(String packageAssetPath) {
  final root = _resolveDrugDataPackageRoot();
  final rel = ValenceDrugAssets.relativePath(packageAssetPath);
  final sep = root.endsWith(Platform.pathSeparator) ? '' : Platform.pathSeparator;
  return File('$root$sep$rel').readAsStringSync();
}

dynamic decodeDrugDataSync(String packageAssetPath) =>
    jsonDecode(readDrugDataTextSync(packageAssetPath));

List<dynamic> loadDrugDataListSync(String packageAssetPath) {
  final decoded = decodeDrugDataSync(packageAssetPath);
  return decoded is List ? decoded : (decoded['drugs'] as List);
}

/// Synchronously loads and merges the bundled DDI JSON datasets from
/// `valence_drug_data_list` so tests exercise the real JSON SSOT.
Map<String, dynamic> loadBundledDdiConfigJsonSync() {
  final journalOnly = <String>{};
  final classes = <dynamic>[];
  final interactions = <dynamic>[];
  for (final path in ValenceDrugAssets.ddiAssets) {
    final decoded = decodeDrugDataSync(path) as Map<String, dynamic>;
    journalOnly.addAll(
      (decoded['journal_only_classes'] as List? ?? const []).map(
        (v) => v.toString(),
      ),
    );
    classes.addAll(decoded['classes'] as List? ?? const []);
    interactions.addAll(decoded['interactions'] as List? ?? const []);
  }
  return {
    'journal_only_classes': journalOnly.toList(),
    'classes': classes,
    'interactions': interactions,
  };
}
