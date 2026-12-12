import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_drug_data_list/valence_drug_data_list.dart';

import '../engine/index.dart';
import '../services/database/valence_database.dart';
import 'engine_persistence.dart';
import 'legacy_prefs_migration.dart';
import 'zh_search_normalizer.dart';

List<DrugRecord> _parseDrugTexts(List<String> texts) {
  final records = <DrugRecord>[];
  for (final text in texts) {
    final decoded = jsonDecode(text);
    if (decoded is! List) continue;
    for (final raw in decoded) {
      if (raw is Map) {
        records.add(DrugRecord.fromRawJson(Map<String, dynamic>.from(raw)));
      }
    }
  }
  return records;
}

const int _isolateParseThresholdChars = 32768;

Future<List<DrugRecord>> _parseDrugTextsOffMain(List<String> texts) {
  var totalChars = 0;
  for (final text in texts) {
    totalChars += text.length;
  }
  // Avoid spawning background isolates in debug mode: IDE/DAP debuggers launch
  // with --pause-isolates-on-start, which pauses each spawned compute() worker
  // during startup while main awaits it (freezing on a blank first frame).
  if (kIsWeb || kDebugMode || totalChars < _isolateParseThresholdChars) {
    return Future<List<DrugRecord>>.value(_parseDrugTexts(texts));
  }
  return compute(_parseDrugTexts, texts);
}

enum EngineUndoKind { dose, labResult, plan }

class EngineUndoEntry {
  const EngineUndoEntry({
    required this.kind,
    required this.label,
    required this.deletedAt,
    this.dose,
    this.labResult,
    this.plan,
    this.planIndex,
  });

  final EngineUndoKind kind;
  final String label;
  final DateTime deletedAt;
  final DoseRecord? dose;
  final LabResult? labResult;
  final Plan? plan;
  final int? planIndex;
}

class DisplayDose {
  const DisplayDose({
    required this.doseId,
    required this.drugId,
    required this.doseAmount,
    required this.displayAmount,
    required this.displayUnit,
    required this.timestamp,
    required this.timeH,
    required this.routeOfAdministration,
    required this.drugName,
    this.extras,
    this.memberId,
  });

  final String doseId;
  final String drugId;
  final double doseAmount;
  final double displayAmount;
  final String displayUnit;
  final double timestamp; // epoch seconds
  final double timeH; // epoch hours
  final String routeOfAdministration;
  final String drugName;
  final DoseExtras? extras;
  final String? memberId;
}

class SubstanceSummary {
  const SubstanceSummary({
    required this.name,
    this.zhName,
    required this.groupId,
    required this.unit,
    required this.peak,
    required this.peakTimeH,
    required this.current,
    required this.hasCalibration,
    this.calibratedCurrent,
    this.calibratedPeak,
  });

  final String name;
  final String? zhName;
  final String groupId;
  final String unit;
  final double peak;
  final double peakTimeH;
  final double current;
  final bool hasCalibration;
  final double? calibratedCurrent;
  final double? calibratedPeak;
}

class EffectSummary {
  const EffectSummary({
    required this.drugId,
    required this.name,
    this.zhName,
    required this.hasExactDuration,
    required this.doseCount,
    required this.currentIntensity,
    required this.peakIntensity,
    required this.peakTimeH,
    required this.overTimeH,
    required this.phase,
    required this.latestRoute,
    this.currentReceptorR = 1.0,
    this.rawCurrentIntensity,
    this.rawPeakIntensity,
    this.pdMode = PdMode.acuteTolerance,
    this.targetGroup = PdTargetGroup.individual,
    this.therapeuticLow,
    this.therapeuticHigh,
    this.cautionLevel,
    this.currentSecondaryOccupancy,
    this.currentClinicalOnset,
  });

  final String drugId;
  final String name;
  final String? zhName;
  final bool hasExactDuration;
  final int doseCount;
  final double currentIntensity;
  final double peakIntensity;
  final double peakTimeH;
  final double overTimeH;
  final EffectPhase phase;
  final String latestRoute;
  final double currentReceptorR;
  final double? rawCurrentIntensity;
  final double? rawPeakIntensity;
  final PdMode pdMode;
  final PdTargetGroup targetGroup;
  final double? therapeuticLow;
  final double? therapeuticHigh;
  final double? cautionLevel;
  final double? currentSecondaryOccupancy;
  final double? currentClinicalOnset;

  bool get isMaintenance => pdMode == PdMode.occupancy;
}

class EngineStore extends ChangeNotifier {
  static const String userStorageKey = EnginePersistence.userStorageKey;
  static const String customDrugsStorageKey =
      EnginePersistence.customDrugsStorageKey;
  static const String customDrugSetsStorageKey =
      EnginePersistence.customDrugSetsStorageKey;
  static const String dosesStorageKey = EnginePersistence.dosesStorageKey;
  static const String plansStorageKey = EnginePersistence.plansStorageKey;
  static const String weightCacheKey = EnginePersistence.weightCacheKey;

  static const Map<JournalGroup, String> journalAssetPaths = {
    JournalGroup.common: ValenceDrugAssets.journalCommon,
    JournalGroup.prescription: ValenceDrugAssets.journalPrescription,
    JournalGroup.chinaClass2: ValenceDrugAssets.journalChinaClass2,
    JournalGroup.chinaClass1: ValenceDrugAssets.journalChinaClass1,
    JournalGroup.blackZone: ValenceDrugAssets.journalBlackZone,
  };

  static const List<String> ddiAssetPaths = ValenceDrugAssets.ddiAssets;

  final ValenceEngine _engine = ValenceEngine();
  final Expando<String> _searchIndexCache = Expando<String>();
  final Map<String, List<Map<String, dynamic>>> _customDrugSets = {};
  final Set<JournalGroup> _loadedJournalGroups = {};
  final Map<JournalGroup, Future<bool>> _journalLoads = {};
  bool _bundledAssetsEnabled = false;

  List<String> get customDrugSetNames => _customDrugSets.keys.toList()..sort();

  ValenceDatabase? _db;
  bool _ownsDb = false;
  bool _ready = false;
  bool _loading = false;
  String? _error;
  String? _ddiLoadError;
  int _revision = 0;
  int _lastRecomputedGroupCount = 0;
  final ValueNotifier<int> _plansRevision = ValueNotifier<int>(0);
  final EngineWriteQueue _writeQueue = EngineWriteQueue();
  PersistenceErrorHandler? onPersistenceError;
  List<Map<String, dynamic>> Function()? feelingsJsonProvider;
  void Function(DoseRecord dose)? onDoseAdded;

  static const Duration undoWindow = Duration(seconds: 5);
  EngineUndoEntry? _pendingUndo;

  ValueListenable<int> get plansRevisionListenable => _plansRevision;
  int get plansRevision => _plansRevision.value;

  EngineUndoEntry? get pendingUndo {
    final entry = _pendingUndo;
    if (entry == null) return null;
    if (DateTime.now().difference(entry.deletedAt) > undoWindow) {
      _pendingUndo = null;
      return null;
    }
    return entry;
  }

  bool get canUndoDelete => pendingUndo != null;

  void _bumpPlansRevision() {
    _plansRevision.value = _plansRevision.value + 1;
  }

  void _recordPendingUndo(EngineUndoEntry entry) {
    _pendingUndo = entry;
  }

  void clearPendingUndo() {
    _pendingUndo = null;
  }

  static const Duration defaultDebounce = Duration(milliseconds: 150);
  Timer? _recomputeTimer;
  final Set<String> _pendingDirtyGroups = {};
  bool _pendingFullRecompute = false;

  List<DrugRecord> _allDrugs = const [];
  List<DisplayDose> _doses = const [];
  List<LabResult> _labResults = const [];
  CalibrationModelType _calibModel = CalibrationModelType.ratio;
  List<Plan> _plans = const [];

  List<SimulationOutput> _rawResults = const [];
  Map<String, CalibrationBand> _calibrationBands = const {};
  List<SubstanceSummary> _summaries = const [];
  List<EffectSeries> _effectSeries = const [];
  List<EffectSeries> _chartEffectSeries = const [];
  List<EffectSummary> _effectSummaries = const [];
  List<SubstanceToleranceState> _toleranceStates = const [];
  DdiConfig _ddiConfig = DdiConfig.empty;
  List<ActiveDdiWarning> _activeDdiWarnings = const [];

  bool get isReady => _ready;
  bool get isLoading => _loading;
  String? get error => _error;
  String? get ddiLoadError => _ddiLoadError;
  bool get hasDdiLoadError => _ddiLoadError != null;
  int get revision => _revision;
  int get lastRecomputedGroupCount => _lastRecomputedGroupCount;
  bool get hasPendingRecompute => _recomputeTimer?.isActive ?? false;

  double get weight => _engine.getWeight();
  List<DrugRecord> get allDrugs => _allDrugs;
  bool get hasUnresolvedDoseDrugs =>
      _engine.getAllDoses().any((dose) => _engine.getDrug(dose.drugId) == null);

  List<DisplayDose> get doses => _doses;
  List<LabResult> get labResults => _labResults;
  CalibrationModelType get calibrationModel => _calibModel;
  List<Plan> get plans => _plans;

  List<SimulationOutput> get rawResults => _rawResults;
  Map<String, CalibrationBand> get calibrationBands => _calibrationBands;
  List<SubstanceSummary> get summaries => _summaries;
  List<EffectSeries> get effectSeries => _effectSeries;
  List<EffectSeries> get chartEffectSeries => _chartEffectSeries;
  List<EffectSummary> get effectSummaries => _effectSummaries;
  List<SubstanceToleranceState> get toleranceStates => _toleranceStates;
  bool get hasEffectDoses => _effectSeries.isNotEmpty;

  SubstanceToleranceState? toleranceStateFor(String drugId) {
    for (final s in _toleranceStates) {
      if (s.drugId == drugId) return s;
    }
    return null;
  }
  DdiConfig get ddiConfig => _ddiConfig;
  List<ActiveDdiWarning> get activeDdiWarnings => _activeDdiWarnings;

  /// Read-only cross-domain snapshot of concentrations, PD effects, target
  /// occupancy, receptor tolerance, active DDIs, and 24h doses at [epochH].
  ///
  /// Designed as the stable anti-corruption port for future Mood/Feelings and
  /// Multiplicity/Plurality modules.
  PharmacologicalSnapshot snapshotAt(
    double epochH, {
    bool applyTolerance = true,
  }) => buildPharmacologicalSnapshotAt(
    epochH: epochH,
    pkResults: _rawResults,
    calibrationBands: _calibrationBands,
    effectSeries: _effectSeries,
    toleranceStates: _toleranceStates,
    allDoses: _engine.getAllDoses(),
    resolveDrug: _engine.getDrug,
    ddiConfig: _ddiConfig,
    weightKg: _engine.getWeight(),
    applyTolerance: applyTolerance,
  );

  DrugRecord? getDrug(String id) => _engine.getDrug(id);

  String _getSearchBlob(DrugRecord d) {
    final cached = _searchIndexCache[d];
    if (cached != null) return cached;
    final blob = normalizeSearchText(
      [
        d.name,
        d.zhName ?? '',
        d.drugId,
        d.groupId,
        d.category ?? '',
        d.tags.join('\u0000'),
        d.aliases.join('\u0000'),
      ].join('\u0000'),
    );
    _searchIndexCache[d] = blob;
    return blob;
  }

  bool matchesDrugQuery(DrugRecord d, String queryLower) {
    if (queryLower.isEmpty) return true;
    final normalizedQuery = normalizeSearchText(queryLower);
    return _getSearchBlob(d).contains(normalizedQuery);
  }

  /// Clears all in-memory sensitive user records when locking the vault.
  void resetForLock() {
    _recomputeTimer?.cancel();
    _recomputeTimer = null;
    _engine.clearDoses();
    _engine.clearLabResults();
    for (final d in _engine.getAllDrugs().where(
      (d) => d.source == DrugSource.custom,
    )) {
      _engine.removeDrug(d.drugId);
    }
    _engine.setWeight(60.0);
    _engine.setCalibrationModel(CalibrationModelType.ratio);
    _customDrugSets.clear();
    _plans = const [];
    _doses = const [];
    _labResults = const [];
    _calibModel = CalibrationModelType.ratio;
    _rawResults = const [];
    _calibrationBands = const {};
    _summaries = const [];
    _effectSeries = const [];
    _chartEffectSeries = const [];
    _effectSummaries = const [];
    _toleranceStates = const [];
    _activeDdiWarnings = const [];
    _pendingUndo = null;
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    _ready = false;
    _bumpPlansRevision();
    notifyListeners();
  }

  Future<void> init({
    ValenceDatabase? database,
    SharedPreferences? prefs,
    List<dynamic>? presetDrugs,
    Map<String, dynamic>? ddiConfigJson,
    bool loadBundledAssets = true,
    Set<JournalGroup>? journalGroups,
  }) async {
    if (_ready || _loading) return;
    _loading = true;
    _error = null;
    _ddiLoadError = null;
    try {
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
      final db = _db!;
      _bundledAssetsEnabled = loadBundledAssets;
      final loadDdi = ddiConfigJson == null && loadBundledAssets;
      final loadDrugs = presetDrugs == null && loadBundledAssets;

      if (loadDdi || loadDrugs) {
        final assetFutures = <Future<dynamic>>[
          loadDdi ? _loadDdiConfigResult() : Future.value(null),
          loadDrugs
              ? rootBundle.loadString(ValenceDrugAssets.hrtDrugs)
              : Future.value(null),
          loadDrugs
              ? rootBundle.loadString(ValenceDrugAssets.generalOtcSupplements)
              : Future.value(null),
          loadDrugs
              ? rootBundle.loadString(ValenceDrugAssets.generalPrescription)
              : Future.value(null),
          loadDrugs
              ? _loadJournalAssets(journalGroups ?? JournalGroup.values.toSet())
              : Future.value(const <String>[]),
        ];
        final loaded = await Future.wait<dynamic>(assetFutures);

        if (loadDdi) {
          final ddiResult = loaded[0] as ({DdiConfig? config, String? error});
          if (ddiResult.config != null) {
            _ddiConfig = ddiResult.config!;
            _ddiLoadError = null;
          } else {
            _ddiConfig = DdiConfig.empty;
            _ddiLoadError =
                ddiResult.error ?? 'Empty or unreadable DDI dataset';
          }
        }
        if (loadDrugs) {
          final texts = <String>[
            loaded[1]! as String,
            loaded[2]! as String,
            loaded[3]! as String,
            ...loaded[4]! as List<String>,
          ];
          final records = await _parseDrugTextsOffMain(texts);
          _engine.registerDrugRecords(records);
        }
      }

      if (ddiConfigJson != null) {
        try {
          _ddiConfig = DdiConfig.fromJson(ddiConfigJson, strict: true);
          _ddiLoadError = null;
        } on Object catch (e) {
          _ddiConfig = DdiConfig.empty;
          _ddiLoadError = e.toString();
        }
      }
      if (presetDrugs != null) {
        _engine.registerDrugs(presetDrugs);
      }

      // 1. Load user profile & lab results from encrypted Drift DB
      final profile = await db.loadUserProfile();
      if (profile != null) {
        if (profile.weightKg >= 10 && profile.weightKg <= 400) {
          _engine.setWeight(profile.weightKg);
        }
        _engine.setCalibrationModel(
          CalibrationModelType.fromId(profile.calibrationModel),
        );
      }
      final labRows = await db.loadLabResults();
      for (final row in labRows) {
        try {
          final parsed = jsonDecode(row.payloadJson);
          if (parsed is Map) {
            _engine.addLabResult(
              LabResult.fromJson(Map<String, dynamic>.from(parsed)),
            );
          }
        } on Object catch (e) {
          debugPrint('EngineStore.init skipped malformed lab row: $e');
        }
      }

      // 2. Load custom drugs from encrypted Drift DB
      final customRows = await db.loadCustomDrugs();
      for (final row in customRows) {
        try {
          final parsed = jsonDecode(row.payloadJson);
          final res = EnginePersistence.parseUserDrugSafely(parsed);
          if (res.record != null) {
            _engine.registerDrugRecord(res.record!);
          }
        } on Object catch (e) {
          debugPrint('EngineStore.init skipped malformed custom drug: $e');
        }
      }

      // 3. Load custom drug sets from encrypted Drift DB
      final customSetRows = await db.loadCustomDrugSets();
      _customDrugSets.clear();
      for (final row in customSetRows) {
        try {
          final parsed = jsonDecode(row.payloadJson);
          if (parsed is List) {
            final items = parsed
                .whereType<Map>()
                .map((raw) => Map<String, dynamic>.from(raw))
                .toList();
            _customDrugSets[row.setName] = items;
            for (final item in items) {
              final res = EnginePersistence.parseUserDrugSafely(item);
              if (res.record != null) {
                _engine.registerDrugRecord(res.record!);
              }
            }
          }
        } on Object catch (e) {
          debugPrint('EngineStore.init skipped malformed custom set: $e');
        }
      }

      // 4. Load doses from encrypted Drift DB
      final doseRows = await db.loadDoses();
      for (final row in doseRows) {
        DoseExtras? extras;
        if (row.extrasJson != null && row.extrasJson!.isNotEmpty) {
          try {
            extras = EnginePersistence.parseDoseExtras(
              jsonDecode(row.extrasJson!),
            );
          } on Object catch (e) {
            debugPrint('EngineStore.init skipped malformed dose extras: $e');
          }
        }
        _engine.addDose(
          DoseRecord(
            doseId: row.doseId,
            drugId: row.drugId,
            doseAmount: row.doseAmountMg,
            timestamp: row.timestampH,
            route: row.route,
            inputUnit: row.inputUnit,
            extras: extras,
            memberId: row.memberId,
          ),
        );
      }

      // Resolve any deferred ancient ester-only legacy dose events
      final pendingLegacyDoses = await db.getKv(
        LegacyPrefsMigration.kvPendingLegacyDosesJson,
      );
      if (pendingLegacyDoses != null && pendingLegacyDoses.isNotEmpty) {
        EnginePersistence.ingestDosesJson(pendingLegacyDoses, _engine);
        await EnginePersistence.persistSlices(
          database: db,
          engine: _engine,
          customDrugSets: _customDrugSets,
          plans: _plans,
          writeQueue: _writeQueue,
          doses: true,
        );
        await db.deleteKv(LegacyPrefsMigration.kvPendingLegacyDosesJson);
      }

      // 5. Load plans from encrypted Drift DB
      final planRows = await db.loadPlans();
      final loadedPlans = <Plan>[];
      for (final row in planRows) {
        try {
          final parsed = jsonDecode(row.payloadJson);
          if (parsed is Map) {
            loadedPlans.add(Plan.fromJson(Map<String, dynamic>.from(parsed)));
          }
        } on Object catch (e) {
          debugPrint('EngineStore.init skipped malformed plan: $e');
        }
      }
      _plans = loadedPlans;
      if (_plans.isNotEmpty) {
        _bumpPlansRevision();
      }

      _ready = true;
      _recompute();
      notifyListeners();
    } on Object catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _loading = false;
    }
  }

  List<DisplayDose> _buildDisplayDoses() {
    final doses = _engine.getAllDoses();
    final weightKg = _engine.getWeight();
    return doses.map((d) {
      final drug = _engine.getDrug(d.drugId);
      RouteInfo? matchedRoute;
      if (drug != null) {
        for (final r in drug.routes) {
          if (r.route.toLowerCase() == d.route.toLowerCase()) {
            matchedRoute = r;
            break;
          }
        }
      }
      final displayUnit =
          d.inputUnit ?? matchedRoute?.unit ?? drug?.doseUnit ?? 'mg';
      final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
      var displayAmount = mgToDoseUnit(
        d.doseAmount,
        displayUnit,
        densityGPerMl: density,
        weightKg: weightKg,
      );
      if (d.route.toLowerCase() == 'patchapply' &&
          (d.extras?.releaseRateUgDay ?? 0) > 0 &&
          d.doseAmount <= 0) {
        displayAmount = d.extras!.releaseRateUgDay!;
      }

      return DisplayDose(
        doseId: d.doseId,
        drugId: d.drugId,
        doseAmount: d.doseAmount,
        displayAmount: displayAmount,
        displayUnit: displayUnit,
        timestamp: d.timestamp * 3600.0,
        timeH: d.timestamp,
        routeOfAdministration: d.route,
        drugName: (drug?.zhName != null && drug!.zhName!.isNotEmpty)
            ? drug.zhName!
            : (drug?.name ?? d.drugId),
        extras: d.extras,
        memberId: d.memberId,
      );
    }).toList();
  }

  Set<String>? _dirtyGroupSetForDrug(String drugId) {
    final drug = _engine.getDrug(drugId);
    if (drug == null) return null;
    return {resolveDrugGroupId(drug)};
  }

  /// Schedules a coalesced recompute after [delay] (default 150 ms) to keep
  /// burst edits (e.g., weight adjustments or rapid multi-dose tweaks) smooth
  /// on mobile devices.
  void scheduleRecompute({
    Duration delay = defaultDebounce,
    Set<String>? dirtyGroups,
  }) {
    if (dirtyGroups == null || dirtyGroups.isEmpty) {
      _pendingFullRecompute = true;
      _pendingDirtyGroups.clear();
    } else if (!_pendingFullRecompute) {
      _pendingDirtyGroups.addAll(dirtyGroups);
    }
    _recomputeTimer?.cancel();
    _recomputeTimer = Timer(delay, flushPendingRecompute);
  }

  /// Immediately executes any debounced recompute queued via [scheduleRecompute].
  void flushPendingRecompute() {
    _recomputeTimer?.cancel();
    _recomputeTimer = null;
    final full = _pendingFullRecompute;
    final groups = full || _pendingDirtyGroups.isEmpty
        ? null
        : Set<String>.of(_pendingDirtyGroups);
    _pendingFullRecompute = false;
    _pendingDirtyGroups.clear();
    _recompute(dirtyGroups: groups);
    notifyListeners();
  }

  @override
  void dispose() {
    _recomputeTimer?.cancel();
    _recomputeTimer = null;
    _plansRevision.dispose();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }

  void _recompute({Set<String>? dirtyGroups}) {
    _recomputeTimer?.cancel();
    _recomputeTimer = null;
    _pendingFullRecompute = false;
    _pendingDirtyGroups.clear();

    _revision += 1;
    _allDrugs = _engine.getAllDrugs();
    _doses = _buildDisplayDoses();
    _labResults = _engine.getLabResults();
    _calibModel = _engine.getCalibrationModel();

    final useSelective =
        dirtyGroups != null &&
        dirtyGroups.isNotEmpty &&
        _rawResults.isNotEmpty;

    final List<SimulationOutput> simList;
    final Map<String, CalibrationBand> bands;

    if (useSelective) {
      final updated = _engine.runSimulation(onlyGroupIds: dirtyGroups);
      _lastRecomputedGroupCount = dirtyGroups.length;
      final merged = <String, SimulationOutput>{
        for (final existing in _rawResults)
          if (!dirtyGroups.contains(existing.groupId))
            existing.groupId: existing,
        for (final next in updated) next.groupId: next,
      };
      final sortedIds = merged.keys.toList()..sort();
      simList = [for (final id in sortedIds) merged[id]!];

      bands = <String, CalibrationBand>{};
      for (final s in simList) {
        if (s.drugName.isEmpty || s.timeH.isEmpty) continue;
        if (dirtyGroups.contains(s.groupId)) {
          final b = _engine.getCalibrationBand(s);
          if (b != null) bands[s.drugName] = b;
        } else {
          final cached = _calibrationBands[s.drugName];
          if (cached != null) bands[s.drugName] = cached;
        }
      }
    } else {
      simList = _engine.runSimulation();
      _lastRecomputedGroupCount = simList.length;
      bands = <String, CalibrationBand>{};
      for (final s in simList) {
        if (s.drugName.isEmpty || s.timeH.isEmpty) continue;
        final b = _engine.getCalibrationBand(s);
        if (b != null) bands[s.drugName] = b;
      }
    }

    _rawResults = simList;
    _calibrationBands = bands;

    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    _summaries = simList.map((r) {
      var peak = 0.0;
      var peakIdx = 0;
      for (var i = 0; i < r.concentrations.length; i++) {
        final v = r.concentrations[i];
        if (v > peak) {
          peak = v;
          peakIdx = i;
        }
      }
      final peakTimeH = peakIdx < r.timeH.length ? r.timeH[peakIdx] : nowH;
      final current =
          interpolateConcentration(r.timeH, r.concentrations, nowH) ?? 0.0;
      final band = bands[r.drugName];
      double? calibratedPeak;
      double? calibratedCurrent;
      if (band != null && band.calibrated.length == r.timeH.length) {
        var cPeak = 0.0;
        for (final v in band.calibrated) {
          if (v > cPeak) cPeak = v;
        }
        calibratedPeak = cPeak;
        calibratedCurrent = interpolateConcentration(
          r.timeH,
          band.calibrated,
          nowH,
        );
      }

      return SubstanceSummary(
        name: r.drugName,
        zhName: r.zhName,
        groupId: r.groupId,
        unit: r.displayUnit.isNotEmpty ? r.displayUnit : 'mg/L',
        peak: peak,
        peakTimeH: peakTimeH,
        current: current,
        hasCalibration: band != null,
        calibratedCurrent: calibratedCurrent,
        calibratedPeak: calibratedPeak,
      );
    }).toList();

    final rawEffList = simulateEffectSeries(
      _engine.getAllDoses(),
      (id) => _engine.getDrug(id),
      pkResults: simList,
      weightKg: _engine.getWeight(),
    );
    _toleranceStates = computeToleranceStates(
      doses: _engine.getAllDoses(),
      resolveDrug: _engine.getDrug,
      referenceTimeH: nowH,
      pkResults: simList,
      effectSeries: rawEffList,
      weightKg: _engine.getWeight(),
    );
    final effList = applyToleranceToEffectSeries(rawEffList, _toleranceStates);
    final tolById = <String, SubstanceToleranceState>{
      for (final ts in _toleranceStates) ts.drugId: ts,
    };
    _effectSeries = effList;
    _chartEffectSeries = buildTargetEffectChartSeries(
      effList,
      toleranceStates: _toleranceStates,
    );
    _effectSummaries = effList.map((s) {
      final first = s.doses.isNotEmpty ? s.doses.first : null;
      final latest = s.doses.isNotEmpty ? s.doses.last : null;
      EffectDoseEvent? recentDose;
      for (final d in s.doses) {
        if (d.timeH <= nowH) recentDose = d;
      }
      final currentR = tolById[s.drugId]?.interpolateReceptorR(nowH) ?? 1.0;
      final rawCurrentIntensity = s.interpolateIntensity(
        nowH,
        applyTolerance: false,
      );
      final currentIntensity = s.interpolateIntensity(
        nowH,
        applyTolerance: true,
      );
      var peakIntensity = 0.0;
      var rawPeakIntensity = 0.0;
      var peakTimeH = first?.timeH ?? nowH;
      final rawArr = s.rawIntensity.isNotEmpty ? s.rawIntensity : s.intensity;
      for (var i = 0; i < s.intensity.length; i++) {
        if (s.intensity[i] > peakIntensity) {
          peakIntensity = s.intensity[i];
          peakTimeH = s.timeH[i];
        }
        if (i < rawArr.length && rawArr[i] > rawPeakIntensity) {
          rawPeakIntensity = rawArr[i];
        }
      }
      final overTimeH = s.effectiveOverTimeH();
      final phase = s.phaseAt(nowH, applyTolerance: true);
      final curSecOcc = s.secondaryOccupancy.isNotEmpty
          ? s.interpolateSecondaryOccupancy(nowH)
          : null;
      final curOnset = s.clinicalOnset.isNotEmpty
          ? s.interpolateClinicalOnset(nowH)
          : null;

      return EffectSummary(
        drugId: s.drugId,
        name: s.name,
        zhName: s.zhName,
        hasExactDuration: s.hasExactDuration,
        doseCount: s.doses.length,
        currentIntensity: currentIntensity,
        peakIntensity: peakIntensity,
        peakTimeH: peakTimeH,
        overTimeH: overTimeH,
        phase: phase,
        latestRoute: recentDose?.route ?? latest?.route ?? 'oral',
        currentReceptorR: currentR,
        rawCurrentIntensity: rawCurrentIntensity,
        rawPeakIntensity: rawPeakIntensity,
        pdMode: s.pdMode,
        targetGroup: s.targetGroup,
        therapeuticLow: s.therapeuticLow,
        therapeuticHigh: s.therapeuticHigh,
        cautionLevel: s.cautionLevel,
        currentSecondaryOccupancy: curSecOcc,
        currentClinicalOnset: curOnset,
      );
    }).toList();

    _activeDdiWarnings = evaluateActiveInteractions(
      _engine.getAllDoses(),
      _engine.getDrug,
      config: _ddiConfig,
      nowH: nowH,
      weightKg: _engine.getWeight(),
    );
  }

  void refreshActiveDdiWarnings({double? nowH, bool notify = true}) {
    final next = evaluateActiveInteractions(
      _engine.getAllDoses(),
      _engine.getDrug,
      config: _ddiConfig,
      nowH: nowH,
      weightKg: _engine.getWeight(),
    );
    var changed = next.length != _activeDdiWarnings.length;
    if (!changed) {
      for (var i = 0; i < next.length; i++) {
        if (next[i].id != _activeDdiWarnings[i].id ||
            next[i].severity != _activeDdiWarnings[i].severity ||
            next[i].participants.length !=
                _activeDdiWarnings[i].participants.length ||
            next[i].zhCnSummary != _activeDdiWarnings[i].zhCnSummary) {
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      _activeDdiWarnings = next;
      if (notify) {
        notifyListeners();
      }
    }
  }

  void refreshSimulation() {
    _recompute();
    notifyListeners();
  }

  /// Snapshot written to a user-selected sync folder, matching the original
  /// browser build's `data/` layout.
  /// Flushes pending state, including an attached external sync folder.
  Future<void> flush() => _persistAll();

  Map<String, String> exportFolderFiles() =>
      EnginePersistence.exportFolderFiles(
        engine: _engine,
        plans: _plans,
        feelingsJson: feelingsJsonProvider?.call(),
      );

  /// Synchronizes attached external sync folder (including plans & feelings)
  /// through the same serialized write queue as core slice persistence.
  Future<void> syncFolderOnly() => _persistSlices(syncFolder: true);

  Future<void> _persistUser() => _persistSlices(user: true);

  Future<({DdiConfig? config, String? error})> _loadDdiConfigResult() async {
    try {
      final raw = await Future.wait(ddiAssetPaths.map(rootBundle.loadString));
      final journalOnly = <String>{};
      final classes = <dynamic>[];
      final interactions = <dynamic>[];
      for (final text in raw) {
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw const FormatException('DDI asset root must be a JSON object');
        }
        journalOnly.addAll(
          (decoded['journal_only_classes'] as List? ?? const []).map(
            (value) => value.toString(),
          ),
        );
        classes.addAll(decoded['classes'] as List? ?? const []);
        interactions.addAll(decoded['interactions'] as List? ?? const []);
      }
      final config = DdiConfig.fromJson({
        'journal_only_classes': journalOnly.toList(),
        'classes': classes,
        'interactions': interactions,
      }, strict: true);
      return (config: config, error: null);
    } on Object catch (e) {
      return (config: null, error: e.toString());
    }
  }

  Future<List<String>> _loadJournalAssets(Set<JournalGroup> groups) async {
    final selected = [
      for (final entry in journalAssetPaths.entries)
        if (groups.contains(entry.key)) entry,
    ];
    if (selected.isEmpty) return const [];
    final raw = await Future.wait(
      selected.map((entry) => rootBundle.loadString(entry.value)),
    );
    for (final entry in selected) {
      _loadedJournalGroups.add(entry.key);
    }
    return raw;
  }

  /// Loads one Journal category on demand. The default startup only loads the
  /// enabled categories, so enabling a new category keeps the initial frame
  /// fast without reloading the already-loaded ones.
  Future<bool> ensureJournalGroupLoaded(JournalGroup group) {
    if (_loadedJournalGroups.contains(group)) return Future.value(true);
    final existing = _journalLoads[group];
    if (existing != null) return existing;
    final future = _loadJournalGroup(group);
    _journalLoads[group] = future;
    return future.whenComplete(() => _journalLoads.remove(group));
  }

  Future<bool> _loadJournalGroup(JournalGroup group) async {
    if (!_bundledAssetsEnabled) return true;
    final path = journalAssetPaths[group];
    if (path == null) return false;
    try {
      final raw = await rootBundle.loadString(path);
      final records = await _parseDrugTextsOffMain([raw]);
      _engine.registerDrugRecords(records);
      _loadedJournalGroups.add(group);
      _allDrugs = _engine.getAllDrugs();
      refreshActiveDdiWarnings(notify: false);
      notifyListeners();
      return true;
    } on Object catch (e) {
      debugPrint('EngineStore._loadJournalGroup($group) failed: $e');
      return false;
    }
  }

  /// Rebuilds derived PK/effect data after the background Journal preload
  /// finishes. Individual category loads only need to refresh the drug list.
  void finishDeferredJournalPreload() {
    _recompute();
    notifyListeners();
  }

  Future<int> importCustomDrugSet(String name, String text) async {
    final decoded = jsonDecode(text);
    final rawList = decoded is Map && decoded['drugs'] is List
        ? decoded['drugs'] as List
        : decoded is List
        ? decoded
        : null;
    if (rawList == null) {
      throw const FormatException('Expected a JSON array of drugs');
    }
    final drugs = rawList
        .whereType<Map>()
        .map((raw) => Map<String, dynamic>.from(raw))
        .where((raw) => raw['drug_id'] != null && raw['name'] != null)
        .toList();
    if (drugs.isEmpty) {
      throw const FormatException('No valid drugs found');
    }
    final setKey = name.trim().isEmpty ? 'Custom set' : name.trim();
    await deleteCustomDrugSet(setKey, notify: false);
    final slug = setKey
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final prepared = <Map<String, dynamic>>[];
    for (final raw in drugs) {
      final copy = Map<String, dynamic>.from(raw);
      final rawId = copy['drug_id'].toString();
      copy['drug_id'] =
          'custom_set_${slug.isEmpty ? 'import' : slug}_${rawId.replaceFirst(RegExp(r'^(journal|custom)_'), '')}';
      prepared.add(copy);
    }
    final registered = <Map<String, dynamic>>[];
    for (final raw in prepared) {
      final res = EnginePersistence.parseUserDrugSafely(raw);
      if (res.record != null) {
        _engine.registerDrugRecord(res.record!);
        registered.add(res.record!.toRawJson());
      }
    }
    if (registered.isEmpty) {
      throw const FormatException('No valid drugs found');
    }
    _customDrugSets[setKey] = registered;
    _recompute();
    notifyListeners();
    await _persistAll();
    return registered.length;
  }

  Future<void> deleteCustomDrugSet(String name, {bool notify = true}) async {
    final drugs = _customDrugSets.remove(name);
    if (drugs != null) {
      for (final raw in drugs) {
        _engine.removeDrug(raw['drug_id'].toString());
      }
    }
    if (notify) {
      _recompute();
      notifyListeners();
      await _persistAll();
    }
  }

  Future<void> _persistSlices({
    bool user = false,
    bool doses = false,
    bool customDrugs = false,
    bool customDrugSets = false,
    bool plans = false,
    bool syncFolder = false,
  }) async {
    await EnginePersistence.persistSlices(
      database: _db,
      engine: _engine,
      customDrugSets: _customDrugSets,
      plans: _plans,
      writeQueue: _writeQueue,
      feelingsJsonProvider: feelingsJsonProvider,
      user: user,
      doses: doses,
      customDrugs: customDrugs,
      customDrugSetsFlag: customDrugSets,
      plansFlag: plans,
      syncFolder: syncFolder,
      onError: onPersistenceError,
    );
  }

  Future<void> _persistAll() => _persistSlices(
    user: true,
    doses: true,
    customDrugs: true,
    customDrugSets: true,
    plans: true,
    syncFolder: true,
  );

  Future<void> setWeight(double kg, {bool debounce = false}) async {
    _engine.setWeight(kg);
    if (debounce) {
      scheduleRecompute();
    } else {
      _recompute();
      notifyListeners();
    }
    await _persistUser();
  }

  Future<DrugRecord> addDrug(Map<String, dynamic> rawDrug) async {
    final rec = _engine.registerDrug(rawDrug);
    _recompute(dirtyGroups: {resolveDrugGroupId(rec)});
    notifyListeners();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
    return rec;
  }

  Future<void> deleteDrug(String drugId) async {
    final prevGroup = _dirtyGroupSetForDrug(drugId);
    _engine.removeDrug(drugId);
    _recompute(dirtyGroups: prevGroup);
    notifyListeners();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
  }

  Future<void> addDose(DoseRecord dose) async {
    _engine.addDose(dose);
    _recompute(dirtyGroups: _dirtyGroupSetForDrug(dose.drugId));
    notifyListeners();
    onDoseAdded?.call(dose);
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> addDosesBatch(List<DoseRecord> list) async {
    if (list.isEmpty) return;
    final dirty = <String>{};
    var unknownDrug = false;
    for (final d in list) {
      _engine.addDose(d);
      final g = _dirtyGroupSetForDrug(d.drugId);
      if (g == null) {
        unknownDrug = true;
      } else {
        dirty.addAll(g);
      }
    }
    _recompute(dirtyGroups: unknownDrug ? null : dirty);
    notifyListeners();
    for (final d in list) {
      onDoseAdded?.call(d);
    }
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> updateDose(DoseRecord dose) async {
    final dirty = <String>{};
    for (final prev in _doses) {
      if (prev.doseId == dose.doseId) {
        final pg = _dirtyGroupSetForDrug(prev.drugId);
        if (pg != null) dirty.addAll(pg);
        break;
      }
    }
    final ng = _dirtyGroupSetForDrug(dose.drugId);
    if (ng != null) dirty.addAll(ng);
    _engine.updateDose(dose);
    _recompute(dirtyGroups: dirty.isEmpty ? null : dirty);
    notifyListeners();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> removeDose(String doseId) async {
    Set<String>? dirty;
    DoseRecord? removedRaw;
    for (final raw in _engine.getAllDoses()) {
      if (raw.doseId == doseId) {
        removedRaw = raw;
        break;
      }
    }
    String removedLabel = doseId;
    for (final prev in _doses) {
      if (prev.doseId == doseId) {
        dirty = _dirtyGroupSetForDrug(prev.drugId);
        removedLabel = prev.drugName;
        break;
      }
    }
    if (removedRaw != null) {
      _recordPendingUndo(
        EngineUndoEntry(
          kind: EngineUndoKind.dose,
          label: removedLabel,
          deletedAt: DateTime.now(),
          dose: removedRaw,
        ),
      );
    }
    _engine.removeDose(doseId);
    _recompute(dirtyGroups: dirty);
    notifyListeners();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<int> clearAllDoses() async {
    final count = _doses.length;
    _engine.clearDoses();
    _recompute();
    notifyListeners();
    await _persistSlices(doses: true, syncFolder: true);
    return count;
  }

  Future<void> setCalibrationModel(CalibrationModelType model) async {
    if (_calibModel == model) return;
    _engine.setCalibrationModel(model);
    _recompute();
    notifyListeners();
    unawaited(_persistUser());
  }

  Future<void> addLabResult(LabResult lab) async {
    _engine.addLabResult(lab);
    final dirty = lab.groupId.trim().isNotEmpty ? {lab.groupId.trim()} : null;
    _recompute(dirtyGroups: dirty);
    notifyListeners();
    unawaited(_persistUser());
  }

  Future<void> removeLabResult(String id) async {
    Set<String>? dirty;
    LabResult? removed;
    for (final l in _labResults) {
      if (l.id == id) {
        removed = l;
        if (l.groupId.trim().isNotEmpty) {
          dirty = {l.groupId.trim()};
        }
        break;
      }
    }
    if (removed != null) {
      _recordPendingUndo(
        EngineUndoEntry(
          kind: EngineUndoKind.labResult,
          label: '${removed.concValue} ${removed.unit}',
          deletedAt: DateTime.now(),
          labResult: removed,
        ),
      );
    }
    _engine.removeLabResult(id);
    _recompute(dirtyGroups: dirty);
    notifyListeners();
    unawaited(_persistSlices(user: true, syncFolder: true));
  }

  Future<void> clearLabResults() async {
    _engine.clearLabResults();
    _recompute();
    notifyListeners();
    unawaited(_persistUser());
  }

  Future<void> savePlan(Plan plan) async {
    final idx = _plans.indexWhere((p) => p.id == plan.id);
    if (idx >= 0) {
      final next = [..._plans];
      next[idx] = plan;
      _plans = next;
    } else {
      _plans = [plan, ..._plans];
    }
    _bumpPlansRevision();
    notifyListeners();
    await _persistSlices(plans: true, syncFolder: true);
  }

  Future<void> deletePlan(String planId) async {
    final idx = _plans.indexWhere((p) => p.id == planId);
    if (idx < 0) return;
    final removed = _plans[idx];
    _recordPendingUndo(
      EngineUndoEntry(
        kind: EngineUndoKind.plan,
        label: removed.name.isNotEmpty ? removed.name : removed.drugName,
        deletedAt: DateTime.now(),
        plan: removed,
        planIndex: idx,
      ),
    );
    _plans = [..._plans]..removeAt(idx);
    _bumpPlansRevision();
    notifyListeners();
    await _persistSlices(plans: true, syncFolder: true);
  }

  /// Restores the most recently deleted dose, lab result, or medication plan
  /// if still inside the undo window.
  Future<EngineUndoEntry?> undoLastDelete() async {
    final entry = pendingUndo;
    if (entry == null) return null;
    clearPendingUndo();
    switch (entry.kind) {
      case EngineUndoKind.dose:
        final dose = entry.dose;
        if (dose == null) return null;
        _engine.addDose(dose);
        _recompute(dirtyGroups: _dirtyGroupSetForDrug(dose.drugId));
        notifyListeners();
        unawaited(_persistSlices(doses: true, syncFolder: true));
        return entry;
      case EngineUndoKind.labResult:
        final lab = entry.labResult;
        if (lab == null) return null;
        _engine.addLabResult(lab);
        final dirty = lab.groupId.trim().isNotEmpty
            ? {lab.groupId.trim()}
            : null;
        _recompute(dirtyGroups: dirty);
        notifyListeners();
        unawaited(_persistSlices(user: true, syncFolder: true));
        return entry;
      case EngineUndoKind.plan:
        final plan = entry.plan;
        if (plan == null) return null;
        final next = [..._plans];
        final insertAt = (entry.planIndex ?? 0).clamp(0, next.length);
        next.insert(insertAt, plan);
        _plans = next;
        _bumpPlansRevision();
        notifyListeners();
        await _persistSlices(plans: true, syncFolder: true);
        return entry;
    }
  }

  Future<int> applyPlan(
    String planId, {
    PlanScheduleSlot? slot,
    double? startTimeMs,
  }) async {
    Plan? plan;
    for (final p in _plans) {
      if (p.id == planId) {
        plan = p;
        break;
      }
    }
    if (plan == null || !plan.isConfigured) return 0;

    final now = startTimeMs != null
        ? DateTime.fromMillisecondsSinceEpoch(startTimeMs.round())
        : DateTime.now();
    final targetSlot = slot ?? plan.nearestSlotForTime(now);
    if (targetSlot == null) return 0;
    final slotRoute = plan.routeForSlot(targetSlot);
    final isPatchRemove = slotRoute.toLowerCase() == 'patchremove';
    if (!isPatchRemove && targetSlot.doseAmount <= 0) return 0;

    final startH =
        (startTimeMs ?? DateTime.now().millisecondsSinceEpoch.toDouble()) /
        3600000.0;
    final weightKg = _engine.getWeight();
    final drug = _engine.getDrug(plan.drugId);
    final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
    final slotUnit = plan.doseUnitForSlot(targetSlot);
    final unit = slotUnit.isNotEmpty ? slotUnit : 'mg';
    final amountMg = isPatchRemove
        ? 0.0
        : doseToMg(
            targetSlot.doseAmount,
            unit,
            densityGPerMl: density,
            weightKg: weightKg,
          );

    await addDose(
      DoseRecord(
        doseId: generateUuid(),
        drugId: plan.drugId,
        doseAmount: amountMg,
        timestamp: startH,
        route: slotRoute,
        inputUnit: unit,
      ),
    );
    return 1;
  }

  String exportAllDataJson({Map<String, dynamic>? extraSections}) =>
      const JsonEncoder.withIndent('  ').convert(
        EnginePersistence.buildExportPayload(
          engine: _engine,
          plans: _plans,
          includeExtras: true,
          extraSections: extraSections,
        ),
      );

  /// Offloads pretty-printed JSON serialization to a background isolate on
  /// native platforms to avoid jank on large backup exports.
  Future<String> exportAllDataJsonAsync({
    Map<String, dynamic>? extraSections,
  }) => encodePrettyJsonOffMain(
    EnginePersistence.buildExportPayload(
      engine: _engine,
      plans: _plans,
      includeExtras: true,
      extraSections: extraSections,
    ),
  );

  Future<BackupImportReport> importAllDataJson(String jsonStr) async {
    final decoded = await decodeJsonOffMain(jsonStr);
    if (decoded is! Map) {
      throw const FormatException('Invalid JSON backup format');
    }
    return importDecodedBackupMap(Map<String, dynamic>.from(decoded));
  }

  Future<BackupImportReport> importDecodedBackupMap(
    Map<String, dynamic> rawMap,
  ) async {
    final validated = EnginePersistence.validateAndMigrateBackup(rawMap);
    final data = validated.data;
    final warnings = <String>[];

    // Trust boundary: user/historical custom drugs are parsed leniently with
    // per-entry isolation so a malformed drug NEVER aborts dose history import.
    var drugsImported = 0;
    var repairedDrugs = 0;
    var skippedDrugs = 0;
    if (data['customDrugs'] is List) {
      for (final raw in data['customDrugs'] as List) {
        final res = EnginePersistence.parseUserDrugSafely(raw);
        if (res.record != null) {
          _engine.registerDrugRecord(res.record!);
          drugsImported++;
          if (res.repaired) repairedDrugs++;
        } else {
          skippedDrugs++;
        }
        if (res.warning != null) warnings.add(res.warning!);
      }
    }

    var dosesImported = 0;
    var skippedDoses = 0;
    if (data['events'] is List) {
      final doseRes = EnginePersistence.ingestDoseEventsSafely(
        data['events'] as List,
        _engine,
      );
      dosesImported = doseRes.imported;
      skippedDoses = doseRes.skipped;
      warnings.addAll(doseRes.warnings);
    }

    final userSlice = ValenceUserData.fromJson(
      {
        if (data['weight'] != null) 'weight_kg': data['weight'],
        if (data['calibration'] != null) 'calibration': data['calibration'],
      },
      fallbackWeightKg: _engine.getWeight(),
      fallbackModel: _engine.getCalibrationModel(),
    );
    if (data['weight'] != null && userSlice.weightKg > 0) {
      _engine.setWeight(userSlice.weightKg);
    }
    var labsImported = 0;
    if (data['calibration'] is Map || data['calibration'] is String) {
      _engine.setCalibrationModel(userSlice.calibrationModel);
      for (final lab in userSlice.labResults) {
        _engine.addLabResult(lab);
        labsImported++;
      }
    }

    if (data['plans'] is List && (data['plans'] as List).isNotEmpty) {
      final merged = <String, Plan>{for (final p in _plans) p.id: p};
      for (final rawPlan in data['plans'] as List) {
        if (rawPlan is! Map) continue;
        try {
          final p = Plan.fromJson(Map<String, dynamic>.from(rawPlan));
          if (p.id.isNotEmpty) merged[p.id] = p;
        } on Object catch (e) {
          warnings.add('Skipped invalid plan entry: $e');
        }
      }
      _plans = merged.values.toList();
      _bumpPlansRevision();
    }

    _recompute();
    notifyListeners();
    await _persistAll();
    return BackupImportReport(
      doses: dosesImported,
      drugs: drugsImported,
      labs: labsImported,
      repairedDrugs: repairedDrugs,
      skippedDrugs: skippedDrugs,
      skippedDoses: skippedDoses,
      sourceVersion: validated.sourceVersion,
      warnings: List.unmodifiable(warnings),
    );
  }
}
