import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/domains/feelings_messages.dart';
import '../../../services/app_log.dart';
import '../../../services/database/valence_database.dart';
import '../../../state/engine_persistence.dart';
import '../../../state/engine_store.dart';
import '../../../state/legacy_prefs_migration.dart';
import '../domain/feeling_advice_engine.dart';
import '../domain/feeling_correlator.dart';
import '../domain/feeling_models.dart';
import '../domain/feeling_prompt_builder.dart';

enum _DraftActionKind { point, stroke }

/// Shared reactive draft for composing a feeling entry seamlessly across
/// Dock-to-Sheet, Full-Screen Canvas PushPage, Note Editor PushPage, and
/// desktop sidebar/workspace views without losing state.
class FeelingDraft extends ChangeNotifier {
  final List<VlQuadrantPoint> _points = [];
  final List<VlQuadrantStroke> _strokes = [];
  final List<_DraftActionKind> _history = [];
  final Set<String> _selectedTags = {};

  VlQuadrantPoint? _overrideCentroid;
  double? _overrideSpread;
  String _note = '';
  DateTime _timestamp = DateTime.now();

  List<VlQuadrantPoint> get points => List.unmodifiable(_points);
  List<VlQuadrantStroke> get strokes => List.unmodifiable(_strokes);
  Set<String> get selectedTags => Set.unmodifiable(_selectedTags);
  VlQuadrantPoint? get overrideCentroid => _overrideCentroid;
  double? get overrideSpread => _overrideSpread;
  String get note => _note;
  DateTime get timestamp => _timestamp;

  VlQuadrantMetrics get computed =>
      computeVlQuadrantMetrics(points: _points, strokes: _strokes);

  bool get hasSelection => computed.isNotEmpty || _overrideCentroid != null;

  double get effectiveValence =>
      _overrideCentroid != null ? _overrideCentroid!.x : computed.valence;

  double get effectiveArousal =>
      _overrideCentroid != null ? _overrideCentroid!.y : computed.arousal;

  double get effectiveSpread =>
      (_overrideSpread ?? computed.spread).clamp(0.0, 1.0);

  double get targetTimeH => _timestamp.millisecondsSinceEpoch / 3600000.0;

  void addPoint(VlQuadrantPoint pt) {
    _points.add(pt);
    _history.add(_DraftActionKind.point);
    _overrideCentroid = null;
    _overrideSpread = null;
    notifyListeners();
  }

  void addStroke(VlQuadrantStroke stroke) {
    _strokes.add(stroke);
    _history.add(_DraftActionKind.stroke);
    _overrideCentroid = null;
    _overrideSpread = null;
    notifyListeners();
  }

  void undo() {
    if (_history.isEmpty) {
      if (_overrideCentroid != null || _overrideSpread != null) {
        _overrideCentroid = null;
        _overrideSpread = null;
        notifyListeners();
      }
      return;
    }
    final last = _history.removeLast();
    if (last == _DraftActionKind.point && _points.isNotEmpty) {
      _points.removeLast();
    } else if (last == _DraftActionKind.stroke && _strokes.isNotEmpty) {
      _strokes.removeLast();
    }
    _overrideCentroid = null;
    _overrideSpread = null;
    notifyListeners();
  }

  void clearCanvas() {
    _points.clear();
    _strokes.clear();
    _history.clear();
    _overrideCentroid = null;
    _overrideSpread = null;
    notifyListeners();
  }

  void setValence(double v) {
    _overrideCentroid = VlQuadrantPoint(v.clamp(-1.0, 1.0), effectiveArousal);
    notifyListeners();
  }

  void setArousal(double a) {
    _overrideCentroid = VlQuadrantPoint(effectiveValence, a.clamp(-1.0, 1.0));
    notifyListeners();
  }

  void setSpread(double s) {
    _overrideCentroid ??= VlQuadrantPoint(effectiveValence, effectiveArousal);
    _overrideSpread = s.clamp(0.0, 1.0);
    notifyListeners();
  }

  void toggleTag(String tagId) {
    if (_selectedTags.contains(tagId)) {
      _selectedTags.remove(tagId);
    } else {
      _selectedTags.add(tagId);
    }
    notifyListeners();
  }

  void setNote(String text) {
    if (_note == text) return;
    _note = text;
    notifyListeners();
  }

  void setTimestamp(DateTime dt) {
    _timestamp = dt;
    notifyListeners();
  }

  void reset() {
    _points.clear();
    _strokes.clear();
    _history.clear();
    _selectedTags.clear();
    _overrideCentroid = null;
    _overrideSpread = null;
    _note = '';
    _timestamp = DateTime.now();
    notifyListeners();
  }
}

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
  static const Duration undoWindow = Duration(seconds: 5);

  final EngineStore engine;
  final FeelingDraft draft = FeelingDraft();
  final EngineWriteQueue _writeQueue = EngineWriteQueue();
  ValenceDatabase? _db;
  bool _ownsDb = false;
  PersistenceErrorHandler? onPersistenceError;
  Future<void> Function()? onPersisted;

  final List<FeelingEntry> _entries = [];
  FeelingEntry? _pendingUndoEntry;
  DateTime? _pendingUndoAt;
  int _revision = 0;
  int _lastEngineRevision = -1;
  bool _dirtyAnalytics = true;
  FeelingAnalyticsSummary _cachedAnalytics = FeelingAnalyticsSummary.empty;
  List<FeelingAdviceItem> _cachedAdvice = const [];
  int _cachedAdviceMinute = -1;
  int _cachedAdviceEngineRev = -1;
  int _cachedAdviceFeelingsRev = -1;

  /// Monotonically incremented whenever entries are loaded, added, updated, or deleted.
  int get revision => _revision;

  /// Entries ordered newest-first for timeline UIs.
  List<FeelingEntry> get entries => List.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;
  bool get isNotEmpty => _entries.isNotEmpty;
  int get length => _entries.length;
  FeelingEntry? get latestEntry => _entries.isEmpty ? null : _entries.first;
  FeelingEntry? get pendingUndoEntry {
    final at = _pendingUndoAt;
    if (_pendingUndoEntry == null || at == null) return null;
    if (DateTime.now().difference(at) > undoWindow) {
      _pendingUndoEntry = null;
      _pendingUndoAt = null;
      return null;
    }
    return _pendingUndoEntry;
  }

  DateTime? get pendingUndoAt =>
      pendingUndoEntry == null ? null : _pendingUndoAt;
  bool get canUndoDelete => pendingUndoEntry != null;

  FeelingEntry? getById(String id) {
    for (final e in _entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  FeelingAnalyticsSummary get analytics {
    _ensureAnalytics();
    return _cachedAnalytics;
  }

  List<FeelingAdviceItem> get advice =>
      adviceAt(DateTime.now().millisecondsSinceEpoch / 3600000.0);

  /// Evaluates Status Watch advice anchored strictly at [nowH] ("Now"),
  /// cached at 1-minute resolution alongside engine and feeling revisions.
  List<FeelingAdviceItem> adviceAt(double nowH) {
    _ensureAnalytics();
    final minuteKey = (nowH * 60.0).floor();
    if (_cachedAdviceMinute == minuteKey &&
        _cachedAdviceEngineRev == engine.revision &&
        _cachedAdviceFeelingsRev == _revision) {
      return _cachedAdvice;
    }
    _cachedAdviceMinute = minuteKey;
    _cachedAdviceEngineRev = engine.revision;
    _cachedAdviceFeelingsRev = _revision;
    _cachedAdvice = evaluateFeelingAdvice(
      analytics: _cachedAnalytics,
      liveSnapshot: engine.snapshotAt(nowH),
      nowH: nowH,
    );
    return _cachedAdvice;
  }

  /// Resolves the live hybrid [PharmacologicalSnapshot] at [timeH].
  PharmacologicalSnapshot liveSnapshotAt(double timeH) =>
      engine.snapshotAt(timeH);

  /// Clears all in-memory sensitive feeling records when locking the vault.
  void resetForLock() {
    _entries.clear();
    _pendingUndoEntry = null;
    _pendingUndoAt = null;
    draft.reset();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    _markDirtyAndNotify();
  }

  Future<void> init([
    SharedPreferences? sharedPrefs,
    ValenceDatabase? database,
  ]) async {
    if (database != null) {
      _db = database;
      _ownsDb = false;
    } else if (_db == null) {
      _db = ValenceDatabase.inMemory();
      _ownsDb = true;
    }
    if (sharedPrefs != null) {
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sharedPrefs);
    } else if (_ownsDb) {
      final sp = await SharedPreferences.getInstance();
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sp);
    }
    try {
      final rows = await _db!.loadFeelings();
      _entries.clear();
      for (final row in rows) {
        try {
          final decoded = jsonDecode(row.payloadJson);
          if (decoded is Map) {
            _entries.add(
              FeelingEntry.fromJson(Map<String, dynamic>.from(decoded)),
            );
          }
        } on Object catch (e) {
          appLog('FeelingsStore.init skipped malformed entry: $e');
        }
      }
      _sortEntries();
    } on Object catch (e) {
      appLog('FeelingsStore.init failed to read stored feelings: $e');
    }
    _markDirtyAndNotify();
  }

  /// Persists the current shared [draft] and resets it cleanly.
  Future<FeelingEntry> saveDraft({String? memberId}) async {
    final saved = await addFeeling(
      valence: draft.effectiveValence,
      arousal: draft.effectiveArousal,
      spread: draft.effectiveSpread,
      points: draft.points,
      strokes: draft.strokes,
      tags: draft.selectedTags.toList(growable: false),
      note: draft.note,
      timeH: draft.targetTimeH,
      memberId: memberId,
    );
    draft.reset();
    return saved;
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
    unawaited(_persist());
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
    unawaited(_persist());
  }

  Future<void> deleteFeeling(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final removed = _entries.removeAt(idx);
    _pendingUndoEntry = removed;
    _pendingUndoAt = DateTime.now();
    _markDirtyAndNotify();
    unawaited(_persist());
  }

  Future<FeelingEntry?> undoLastDelete() async {
    final entry = pendingUndoEntry;
    if (entry == null) return null;
    _pendingUndoEntry = null;
    _pendingUndoAt = null;
    _entries.add(entry);
    _sortEntries();
    _markDirtyAndNotify();
    unawaited(_persist());
    return entry;
  }

  /// Waits for all queued encrypted database writes to finish.
  Future<void> flush() => _writeQueue.enqueue(() async {});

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
      } on Object catch (e) {
        appLog('FeelingsStore.importJsonList skipped entry: $e');
      }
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
      additionalDdiWarnings: engine.activeDdiWarnings,
    );
  }

  void _onEngineChanged() {
    if (engine.revision == _lastEngineRevision) return;
    _dirtyAnalytics = true;
    _cachedAdviceEngineRev = -1;
    notifyListeners();
  }

  void _ensureAnalytics() {
    if (!_dirtyAnalytics && engine.revision == _lastEngineRevision) return;
    _lastEngineRevision = engine.revision;
    _dirtyAnalytics = false;
    _cachedAdviceMinute = -1;
    if (_entries.isEmpty) {
      _cachedAnalytics = FeelingAnalyticsSummary.empty;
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
  }

  void _sortEntries() {
    _entries.sort((a, b) => b.timeH.compareTo(a.timeH));
  }

  void _markDirtyAndNotify() {
    _revision++;
    _dirtyAnalytics = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    await _writeQueue.enqueue(() async {
      try {
        final db = _db;
        if (db != null && !db.isClosed) {
          final rows = [
            for (final entry in _entries)
              DbFeelingsCompanion.insert(
                id: entry.id,
                timeH: entry.timeH,
                valence: entry.valence,
                arousal: entry.arousal,
                spread: entry.spread,
                memberId: Value(entry.memberId),
                note: Value(entry.note),
                payloadJson: jsonEncode(entry.toJson()),
              ),
          ];
          await db.replaceAllFeelings(rows);
        }
        final after = onPersisted;
        if (after != null) {
          unawaited(after());
        }
      } on Object catch (e) {
        if (_db == null || _db!.isClosed) return;
        appLog('FeelingsStore._persist failed: $e');
        onPersistenceError?.call('feelings._persist', e);
      }
    });
  }

  @override
  void dispose() {
    engine.removeListener(_onEngineChanged);
    draft.dispose();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }
}
