import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/domains/feelings_messages.dart';
import '../../../state/engine_store.dart';
import '../domain/feeling_advice_engine.dart';
import '../domain/feeling_correlator.dart';
import '../domain/feeling_models.dart';
import '../domain/feeling_prompt_builder.dart';

/// Reactive store for subjective feelings & mood entries (M2).
///
/// Coupling is strictly one-way: [FeelingsStore] observes [EngineStore] via the
/// read-only [EngineStore.snapshotAt] anti-corruption port, while [EngineStore]
/// has zero knowledge of feelings.
class FeelingsStore extends ChangeNotifier {
  FeelingsStore({required this.engine}) {
    engine.addListener(_onEngineChanged);
  }

  static const String storageKey = 'valence_feelings_json';

  final EngineStore engine;
  SharedPreferences? _prefs;

  final List<FeelingEntry> _entries = [];
  int _lastEngineRevision = -1;
  bool _dirtyAnalytics = true;
  FeelingAnalyticsSummary _cachedAnalytics = FeelingAnalyticsSummary.empty;
  List<FeelingAdviceItem> _cachedAdvice = const [];

  /// Entries ordered newest-first for timeline UIs.
  List<FeelingEntry> get entries => List.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;
  bool get isNotEmpty => _entries.isNotEmpty;
  int get length => _entries.length;
  FeelingEntry? get latestEntry => _entries.isEmpty ? null : _entries.first;

  FeelingAnalyticsSummary get analytics {
    _ensureAnalytics();
    return _cachedAnalytics;
  }

  List<FeelingAdviceItem> get advice {
    _ensureAnalytics();
    return _cachedAdvice;
  }

  /// Resolves the live hybrid [PharmacologicalSnapshot] at [timeH].
  PharmacologicalSnapshot liveSnapshotAt(double timeH) =>
      engine.snapshotAt(timeH);

  Future<void> init([SharedPreferences? sharedPrefs]) async {
    _prefs = sharedPrefs ?? await SharedPreferences.getInstance();
    final raw = _prefs?.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _entries.clear();
          for (final item in decoded) {
            if (item is Map) {
              try {
                _entries.add(
                  FeelingEntry.fromJson(Map<String, dynamic>.from(item)),
                );
              } catch (_) {}
            }
          }
          _sortEntries();
        }
      } catch (_) {}
    }
    _markDirtyAndNotify();
  }

  Future<FeelingEntry> addFeeling({
    required double valence,
    required double arousal,
    required double spread,
    List<VlQuadrantPoint> points = const [],
    List<VlQuadrantStroke> strokes = const [],
    List<String> tags = const [],
    String note = '',
    double? timeH,
    String? memberId,
  }) async {
    final effectiveTimeH =
        timeH ?? DateTime.now().millisecondsSinceEpoch / 3600000.0;
    final liveSnap = engine.snapshotAt(effectiveTimeH);
    final frozen = FrozenPkSnapshot.fromLive(liveSnap);

    final entry = FeelingEntry(
      id: generateUuid(),
      timeH: effectiveTimeH,
      valence: valence.clamp(-1.0, 1.0),
      arousal: arousal.clamp(-1.0, 1.0),
      spread: spread.clamp(0.0, 1.0),
      points: List.unmodifiable(points),
      strokes: List.unmodifiable(strokes),
      tags: List.unmodifiable(tags),
      note: note.trim(),
      frozenSnapshot: frozen.isEmpty ? null : frozen,
      memberId: memberId,
      createdAtIso: DateTime.now().toUtc().toIso8601String(),
    );

    _entries.add(entry);
    _sortEntries();
    _markDirtyAndNotify();
    await _persist();
    return entry;
  }

  Future<void> updateFeeling(FeelingEntry updated) async {
    final idx = _entries.indexWhere((e) => e.id == updated.id);
    if (idx < 0) return;
    final liveSnap = engine.snapshotAt(updated.timeH);
    final frozen = FrozenPkSnapshot.fromLive(liveSnap);
    _entries[idx] = updated.copyWith(
      valence: updated.valence.clamp(-1.0, 1.0),
      arousal: updated.arousal.clamp(-1.0, 1.0),
      spread: updated.spread.clamp(0.0, 1.0),
      note: updated.note.trim(),
      frozenSnapshot: frozen.isEmpty ? updated.frozenSnapshot : frozen,
    );
    _sortEntries();
    _markDirtyAndNotify();
    await _persist();
  }

  Future<void> deleteFeeling(String id) async {
    final before = _entries.length;
    _entries.removeWhere((e) => e.id == id);
    if (_entries.length == before) return;
    _markDirtyAndNotify();
    await _persist();
  }

  Future<void> clearAll() async {
    if (_entries.isEmpty) return;
    _entries.clear();
    _markDirtyAndNotify();
    await _persist();
  }

  List<Map<String, dynamic>> exportJsonList() => [
    for (final e in _entries) e.toJson(),
  ];

  /// Trust-boundary safe import: merges valid entries by ID and isolates any
  /// malformed records without throwing.
  Future<int> importJsonList(List<dynamic> rawList) async {
    final byId = <String, FeelingEntry>{for (final e in _entries) e.id: e};
    var imported = 0;
    for (final raw in rawList) {
      if (raw is! Map) continue;
      try {
        final parsed = FeelingEntry.fromJson(Map<String, dynamic>.from(raw));
        if (parsed.timeH > 0) {
          byId[parsed.id] = parsed;
          imported++;
        }
      } catch (_) {}
    }
    if (imported > 0) {
      _entries
        ..clear()
        ..addAll(byId.values);
      _sortEntries();
      _markDirtyAndNotify();
      await _persist();
    }
    return imported;
  }

  /// Generates a privacy-sanitized 7-day Markdown prompt for zero-cost
  /// external AI analysis (DeepSeek / ChatGPT / Gemini).
  String buildWeeklyPrompt(
    FeelingsMessages msg, {
    double? nowH,
    int windowDays = 7,
  }) {
    _ensureAnalytics();
    return buildWeeklyFeelingAnalysisPrompt(
      analytics: _cachedAnalytics,
      msg: msg,
      nowH: nowH ?? DateTime.now().millisecondsSinceEpoch / 3600000.0,
      windowDays: windowDays,
    );
  }

  void _onEngineChanged() {
    if (engine.revision == _lastEngineRevision) return;
    _dirtyAnalytics = true;
    if (_entries.isNotEmpty) {
      notifyListeners();
    }
  }

  void _ensureAnalytics() {
    if (!_dirtyAnalytics && engine.revision == _lastEngineRevision) return;
    _lastEngineRevision = engine.revision;
    _dirtyAnalytics = false;
    if (_entries.isEmpty) {
      _cachedAnalytics = FeelingAnalyticsSummary.empty;
      _cachedAdvice = const [];
      return;
    }
    final allDoses = <DoseRecord>[
      for (final d in engine.doses)
        DoseRecord(
          doseId: d.doseId,
          drugId: d.drugId,
          doseAmount: d.doseAmount,
          timestamp: d.timeH,
          route: d.routeOfAdministration,
          inputUnit: d.displayUnit,
          extras: d.extras,
          memberId: d.memberId,
        ),
    ];
    _cachedAnalytics = analyzeFeelings(
      entries: _entries,
      liveSnapshotAt: engine.snapshotAt,
      allDoses: allDoses,
      getDrug: engine.getDrug,
    );
    _cachedAdvice = evaluateFeelingAdvice(analytics: _cachedAnalytics);
  }

  void _sortEntries() {
    _entries.sort((a, b) => b.timeH.compareTo(a.timeH));
  }

  void _markDirtyAndNotify() {
    _dirtyAnalytics = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(storageKey, jsonEncode(exportJsonList()));
    } catch (_) {}
  }

  @override
  void dispose() {
    engine.removeListener(_onEngineChanged);
    super.dispose();
  }
}
