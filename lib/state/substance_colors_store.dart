import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import 'legacy_prefs_migration.dart';

class NamedColorSwatch {
  const NamedColorSwatch({
    required this.hex,
    required this.zh,
    required this.en,
    required this.familyZh,
    required this.familyEn,
  });

  final String hex;
  final String zh;
  final String en;
  final String familyZh;
  final String familyEn;
}

class ColorPaletteFamily {
  const ColorPaletteFamily({
    required this.id,
    required this.zh,
    required this.en,
    required this.swatches,
  });

  final String id;
  final String zh;
  final String en;
  final List<NamedColorSwatch> swatches;
}

class _FamilySeed {
  const _FamilySeed(this.id, this.zh, this.en, this.hue, this.sat);
  final String id;
  final String zh;
  final String en;
  final double hue;
  final double sat;
}

class _StepLabel {
  const _StepLabel(this.zh, this.en, this.l, this.sDelta);
  final String zh;
  final String en;
  final double l;
  final double sDelta;
}

const List<_FamilySeed> _kFamilySeeds = [
  _FamilySeed('rose', '玫瑰红', 'Rose', 348, 48),
  _FamilySeed('coral', '珊瑚红', 'Coral', 8, 50),
  _FamilySeed('amber', '琥珀橘', 'Amber', 28, 52),
  _FamilySeed('ochre', '暖金黄', 'Ochre', 44, 46),
  _FamilySeed('olive', '橄榄绿', 'Olive', 78, 36),
  _FamilySeed('sage', '松柏绿', 'Sage', 142, 38),
  _FamilySeed('teal', '青黛绿', 'Teal', 174, 42),
  _FamilySeed('cerulean', '湖水蓝', 'Cerulean', 198, 46),
  _FamilySeed('cobalt', '钴蓝', 'Cobalt', 218, 48),
  _FamilySeed('indigo', '靛青', 'Indigo', 244, 42),
  _FamilySeed('violet', '薰衣草紫', 'Violet', 272, 40),
  _FamilySeed('plum', '梅子紫红', 'Plum', 312, 38),
  _FamilySeed('slate', '莫兰迪灰', 'Morandi Slate', 212, 16),
];

const List<_StepLabel> _kStepLabels = [
  _StepLabel('浅', 'Light', 74, -4),
  _StepLabel('柔', 'Soft', 66, -1),
  _StepLabel('正', 'Mid', 58, 2),
  _StepLabel('沉', 'Muted', 50, 0),
  _StepLabel('深', 'Deep', 42, -2),
  _StepLabel('暗', 'Dark', 34, -4),
];

final List<ColorPaletteFamily> kColorPaletteFamilies = [
  for (final fam in _kFamilySeeds)
    ColorPaletteFamily(
      id: fam.id,
      zh: fam.zh,
      en: fam.en,
      swatches: [
        for (final step in _kStepLabels)
          NamedColorSwatch(
            hex: hslToHex(
              fam.hue,
              (fam.sat + step.sDelta).clamp(10, 62).toDouble(),
              step.l,
            ).toUpperCase(),
            zh: '${step.zh}${fam.zh}',
            en: '${step.en} ${fam.en}',
            familyZh: fam.zh,
            familyEn: fam.en,
          ),
      ],
    ),
];

final List<NamedColorSwatch> kAllNamedSwatches = [
  for (final fam in kColorPaletteFamilies) ...fam.swatches,
];

String resolveSubstanceColorKey({
  DrugRecord? drug,
  String? groupId,
  String? drugId,
  String? name,
}) {
  if (drug != null) {
    final g = drug.groupId.trim();
    if (g.isNotEmpty) return g;
    final id = drug.drugId.trim();
    if (id.isNotEmpty) return id;
    final n = drug.name.trim();
    return n.isNotEmpty ? n : 'unknown';
  }
  final g = (groupId ?? '').trim();
  if (g.isNotEmpty) return g;
  final id = (drugId ?? '').trim();
  if (id.isNotEmpty) return id;
  final n = (name ?? '').trim();
  return n.isNotEmpty ? n : 'unknown';
}

class SubstanceColorsStore extends ChangeNotifier {
  static const String storageKey = 'valence-substance-colors-v3';
  static final RegExp _hexPattern = RegExp(r'^#[0-9a-fA-F]{6}$');

  final Map<String, String> _colorMap = {};
  final math.Random _rng = math.Random();
  ValenceDatabase? _db;
  bool _ownsDb = false;

  Map<String, String> get colorMap => Map.unmodifiable(_colorMap);

  void resetForLock() {
    _colorMap.clear();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    notifyListeners();
  }

  Future<void> init([
    SharedPreferences? prefs,
    ValenceDatabase? database,
  ]) async {
    if (database != null) {
      _db = database;
      _ownsDb = false;
    } else if (_db == null) {
      _db = ValenceDatabase.inMemory();
      _ownsDb = true;
    }
    if (prefs != null) {
      await LegacyPrefsMigration.migrateIfNeeded(_db!, prefs);
    } else if (_ownsDb) {
      final sp = await SharedPreferences.getInstance();
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sp);
    }
    try {
      final loaded = await _db!.loadSubstanceColors();
      _colorMap.clear();
      loaded.forEach((k, v) {
        if (_hexPattern.hasMatch(v)) {
          _colorMap[k] = v.toUpperCase();
        }
      });
      notifyListeners();
    } on Object catch (e) {
      appLog('SubstanceColorsStore.init failed to read colors: $e');
    }
  }

  Future<void> _persistColors() async {
    try {
      final db = _db;
      if (db == null || db.isClosed) return;
      await db.replaceAllSubstanceColors(_colorMap);
    } on Object catch (e) {
      if (_db == null || _db!.isClosed) return;
      appLog('SubstanceColorsStore._persistColors failed: $e');
    }
  }

  @override
  void dispose() {
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }

  static double _circularHueDistance(double a, double b) {
    final d = (a - b).abs() % 360.0;
    return d > 180.0 ? 360.0 - d : d;
  }

  String _pickDistinctRandomHex(Iterable<String> existingColors) {
    final existingHues = existingColors
        .where((c) => _hexPattern.hasMatch(c))
        .map((c) => hexToHsl(c).h)
        .toList();

    var bestHue = _rng.nextInt(360).toDouble();
    var bestDist = -1.0;

    final candidates = existingHues.isNotEmpty ? 18 : 1;
    for (var i = 0; i < candidates; i++) {
      final h = _rng.nextInt(360).toDouble();
      if (existingHues.isEmpty) {
        bestHue = h;
        break;
      }
      var minDist = 360.0;
      for (final eh in existingHues) {
        final dist = _circularHueDistance(h, eh);
        if (dist < minDist) minDist = dist;
      }
      if (minDist > bestDist) {
        bestDist = minDist;
        bestHue = h;
      }
    }

    final s = 42.0 + _rng.nextInt(13); // 42% - 54%
    final l = 52.0 + _rng.nextInt(9); // 52% - 60%
    return hslToHex(bestHue, s, l).toUpperCase();
  }

  /// Resolves or lazily assigns a calm color for [key] without triggering synchronous notifyListeners during build.
  String getSubstanceColor(String key) {
    final k = key.trim().isEmpty ? 'unknown' : key.trim();
    final existing = _colorMap[k];
    if (existing != null) return existing;
    final fresh = _pickDistinctRandomHex(_colorMap.values);
    _colorMap[k] = fresh;
    unawaited(_persistColors());
    return fresh;
  }

  Color getSubstanceFlutterColor(String key) =>
      hexToColor(getSubstanceColor(key));

  void setSubstanceColor(String key, String hex) {
    final k = key.trim();
    if (k.isEmpty) return;
    final normalized = hex.trim().toUpperCase();
    if (!_hexPattern.hasMatch(normalized)) return;
    _colorMap[k] = normalized;
    notifyListeners();
    unawaited(_persistColors());
  }

  String randomizeSubstanceColor(String key) {
    final k = key.trim();
    if (k.isEmpty) return '#C25970';
    final others = _colorMap.entries
        .where((e) => e.key != k)
        .map((e) => e.value);
    final fresh = _pickDistinctRandomHex(others);
    _colorMap[k] = fresh;
    notifyListeners();
    unawaited(_persistColors());
    return fresh;
  }

  void randomizeAllColors(List<String> keys) {
    final assigned = <String>[];
    for (final rawKey in keys) {
      final k = rawKey.trim();
      if (k.isEmpty) continue;
      final fresh = _pickDistinctRandomHex(assigned);
      _colorMap[k] = fresh;
      assigned.add(fresh);
    }
    notifyListeners();
    unawaited(_persistColors());
  }
}
