import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_drug_data_list/valence_drug_data_list.dart';

import '../engine/index.dart';
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import 'engine_persistence.dart';
import 'legacy_prefs_migration.dart';
import 'zh_search_normalizer.dart';

part 'engine_store_models.dart';
part 'engine_store_mutations.dart';

class EngineStore extends _EngineStoreBase with _EngineStoreMutationsMixin {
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
  static const Duration undoWindow = Duration(seconds: 5);
  static const Duration defaultDebounce = Duration(milliseconds: 150);
}

abstract class _EngineStoreBase extends ChangeNotifier {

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

  EngineUndoEntry? _pendingUndo;

  ValueListenable<int> get plansRevisionListenable => _plansRevision;
  int get plansRevision => _plansRevision.value;

  EngineUndoEntry? get pendingUndo {
    final entry = _pendingUndo;
    if (entry == null) return null;
    if (DateTime.now().difference(entry.deletedAt) > EngineStore.undoWindow) {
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
          appLog('EngineStore.init skipped malformed lab row: $e');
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
          appLog('EngineStore.init skipped malformed custom drug: $e');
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
          appLog('EngineStore.init skipped malformed custom set: $e');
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
            appLog('EngineStore.init skipped malformed dose extras: $e');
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
          appLog('EngineStore.init skipped malformed plan: $e');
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
    Duration delay = EngineStore.defaultDebounce,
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


  Future<({DdiConfig? config, String? error})> _loadDdiConfigResult();
  Future<List<String>> _loadJournalAssets(Set<JournalGroup> groups);

  void _notify() => notifyListeners();
}
