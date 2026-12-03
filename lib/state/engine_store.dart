import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/index.dart';
import '../services/platform_bridge.dart';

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
  static const String userStorageKey = 'valence_user_json';
  static const String customDrugsStorageKey = 'valence_custom_drugs_json';
  static const String customDrugSetsStorageKey =
      'valence_custom_drug_sets_json';
  static const String dosesStorageKey = 'valence_doses_json';
  static const String plansStorageKey = 'valence_plans_json';
  static const String weightCacheKey = 'valence-weight-kg';

  static const Map<JournalGroup, String> journalAssetPaths = {
    JournalGroup.common: 'assets/data/journal/common_psychoactive.json',
    JournalGroup.prescription:
        'assets/data/journal/prescription_psychiatric.json',
    JournalGroup.chinaClass2: 'assets/data/journal/china_class2.json',
    JournalGroup.chinaClass1: 'assets/data/journal/china_class1.json',
    JournalGroup.blackZone: 'assets/data/journal/black_zone.json',
  };

  static const List<String> ddiAssetPaths = [
    'assets/data/ddi/base.json',
    'assets/data/ddi/journal.json',
  ];

  final ValenceEngine _engine = ValenceEngine();
  final Expando<String> _searchIndexCache = Expando<String>();
  final Map<String, List<Map<String, dynamic>>> _customDrugSets = {};
  final Set<JournalGroup> _loadedJournalGroups = {};
  final Map<JournalGroup, Future<bool>> _journalLoads = {};
  bool _bundledAssetsEnabled = false;

  List<String> get customDrugSetNames => _customDrugSets.keys.toList()..sort();

  SharedPreferences? _prefs;
  bool _ready = false;
  bool _loading = false;
  String? _error;
  int _revision = 0;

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
  DdiConfig _ddiConfig = DdiConfig.defaultConfig;
  List<ActiveDdiWarning> _activeDdiWarnings = const [];

  bool get isReady => _ready;
  bool get isLoading => _loading;
  String? get error => _error;
  int get revision => _revision;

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

  DrugRecord? getDrug(String id) => _engine.getDrug(id);

  String _getSearchBlob(DrugRecord d) {
    final cached = _searchIndexCache[d];
    if (cached != null) return cached;
    final blob = [
      d.name,
      d.zhName ?? '',
      d.drugId,
      d.groupId,
      d.category ?? '',
      d.tags.join('\u0000'),
      d.aliases.join('\u0000'),
    ].join('\u0000').toLowerCase();
    _searchIndexCache[d] = blob;
    return blob;
  }

  bool matchesDrugQuery(DrugRecord d, String queryLower) {
    if (queryLower.isEmpty) return true;
    return _getSearchBlob(d).contains(queryLower);
  }

  Future<void> init({
    SharedPreferences? prefs,
    List<dynamic>? presetDrugs,
    Map<String, dynamic>? ddiConfigJson,
    bool loadBundledAssets = true,
    Set<JournalGroup>? journalGroups,
  }) async {
    if (_ready || _loading) return;
    _loading = true;
    _error = null;
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
      _bundledAssetsEnabled = loadBundledAssets;
      final loadDdi = ddiConfigJson == null && loadBundledAssets;
      final loadDrugs = presetDrugs == null && loadBundledAssets;

      if (loadDdi || loadDrugs) {
        final assetFutures = <Future<dynamic>>[
          loadDdi ? _loadDdiConfig() : Future.value(null),
          loadDrugs
              ? rootBundle.loadString('assets/data/hrtDrugs.json')
              : Future.value(null),
          loadDrugs
              ? rootBundle.loadString(
                  'assets/data/general/general_otc_supplements.json',
                )
              : Future.value(null),
          loadDrugs
              ? rootBundle.loadString(
                  'assets/data/general/general_prescription.json',
                )
              : Future.value(null),
          loadDrugs
              ? _loadJournalAssets(journalGroups ?? JournalGroup.values.toSet())
              : Future.value(const <String>[]),
        ];
        final loaded = await Future.wait<dynamic>(assetFutures);

        if (loadDdi) {
          _ddiConfig = loaded[0] as DdiConfig? ?? DdiConfig.defaultConfig;
        }
        if (loadDrugs) {
          final texts = <String>[
            loaded[1]! as String,
            loaded[2]! as String,
            loaded[3]! as String,
            ...loaded[4]! as List<String>,
          ];
          final records = _parseDrugTexts(texts);
          _engine.registerDrugRecords(records);
        }
      }

      if (ddiConfigJson != null) {
        _ddiConfig = DdiConfig.fromJson(ddiConfigJson);
      }
      if (presetDrugs != null) {
        _engine.registerDrugs(presetDrugs);
      }

      final userRaw = _prefs?.getString(userStorageKey);
      if (userRaw != null && userRaw.isNotEmpty) {
        try {
          _engine.loadUserData(userRaw);
        } catch (_) {}
      }
      final cachedWeight = _prefs?.getDouble(weightCacheKey);
      if (cachedWeight != null &&
          cachedWeight >= 10 &&
          cachedWeight <= 400 &&
          (userRaw == null || _engine.getWeight() == 60)) {
        _engine.setWeight(cachedWeight);
      }

      final customRaw = _prefs?.getString(customDrugsStorageKey);
      if (customRaw != null && customRaw.isNotEmpty) {
        try {
          final parsed = jsonDecode(customRaw);
          if (parsed is List) {
            _engine.registerDrugs(parsed);
          }
        } catch (_) {}
      }

      final customSetsRaw = _prefs?.getString(customDrugSetsStorageKey);
      if (customSetsRaw != null && customSetsRaw.isNotEmpty) {
        try {
          final parsed = jsonDecode(customSetsRaw);
          if (parsed is Map) {
            _customDrugSets.clear();
            parsed.forEach((key, value) {
              if (value is List) {
                _customDrugSets[key.toString()] = value
                    .whereType<Map>()
                    .map((raw) => Map<String, dynamic>.from(raw))
                    .toList();
              }
            });
            for (final drugs in _customDrugSets.values) {
              _engine.registerDrugs(drugs);
            }
          }
        } catch (_) {}
      }

      final dosesRaw = _prefs?.getString(dosesStorageKey);
      if (dosesRaw != null && dosesRaw.isNotEmpty) {
        _ingestDosesJson(dosesRaw);
      }

      final plansRaw = _prefs?.getString(plansStorageKey);
      if (plansRaw != null && plansRaw.isNotEmpty) {
        try {
          final parsed = jsonDecode(plansRaw);
          if (parsed is List) {
            _plans = parsed
                .whereType<Map>()
                .map((m) => Plan.fromJson(Map<String, dynamic>.from(m)))
                .toList();
          }
        } catch (_) {}
      }

      _ready = true;
      _recompute();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _loading = false;
    }
  }

  static DoseExtras? _extractDoseExtras(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    SublingualTier? slTier = SublingualTier.fromId(
      m['sublingual_tier']?.toString(),
    );
    if (slTier == null && m['sublingualTier'] != null) {
      final v = m['sublingualTier'];
      if (v is num) {
        final idx = v.round().clamp(0, SublingualTier.values.length - 1);
        slTier = SublingualTier.values[idx];
      } else {
        slTier = SublingualTier.fromId(v.toString());
      }
    }

    GelSite? gelSite = GelSite.fromId(m['gel_site']?.toString());
    if (gelSite == null && m['gelSite'] != null) {
      final v = m['gelSite'];
      if (v is num) {
        final idx = v.round().clamp(0, GelSite.values.length - 1);
        gelSite = GelSite.values[idx];
      } else {
        gelSite = GelSite.fromId(v.toString());
      }
    }

    final holdMin = (m['sublingual_hold_min'] as num?)?.toDouble();
    final theta = ((m['sublingual_theta'] ?? m['sublingualTheta']) as num?)
        ?.toDouble();
    final rate =
        ((m['release_rate_ug_day'] ?? m['releaseRateUGPerDay']) as num?)
            ?.toDouble();
    final wear = ((m['patch_wear_h'] ?? m['patchWearH']) as num?)?.toDouble();

    if (slTier == null &&
        holdMin == null &&
        theta == null &&
        gelSite == null &&
        (rate == null || rate <= 0) &&
        (wear == null || wear <= 0)) {
      return null;
    }

    return DoseExtras(
      sublingualTier: slTier,
      sublingualHoldMin: (holdMin != null && holdMin > 0) ? holdMin : null,
      sublingualTheta: theta,
      gelSite: gelSite,
      releaseRateUgDay: (rate != null && rate > 0) ? rate : null,
      patchWearH: (wear != null && wear > 0) ? wear : null,
    );
  }

  String? _resolveEventDrugId(Map<String, dynamic> ev) {
    final extras = ev['extras'];
    if (extras is Map && extras['drug_id'] != null) {
      final id = extras['drug_id'].toString();
      if (id.isNotEmpty) return id;
    }
    final ester = ev['ester']?.toString();
    if (ester != null && ester.isNotEmpty) {
      return _engine.resolveDrugId(ester);
    }
    return null;
  }

  void _ingestDosesJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final data = Map<String, dynamic>.from(decoded);
      final w = (data['weight'] as num?)?.toDouble();
      if (w != null && w > 0) {
        _engine.setWeight(w);
      }
      final events = data['events'];
      if (events is! List) return;
      for (final rawEv in events) {
        if (rawEv is! Map) continue;
        final ev = Map<String, dynamic>.from(rawEv);
        final drugId = _resolveEventDrugId(ev);
        if (drugId == null) continue;
        final extras = _extractDoseExtras(ev['extras']);
        final inputUnit = ev['extras'] is Map
            ? (ev['extras'] as Map)['input_unit']?.toString()
            : null;
        _engine.addDose(
          DoseRecord(
            doseId: (ev['id']?.toString().isNotEmpty == true)
                ? ev['id'].toString()
                : generateUuid(),
            drugId: drugId,
            doseAmount: (ev['doseMG'] as num?)?.toDouble() ?? 0.0,
            timestamp: (ev['timeH'] as num?)?.toDouble() ?? 0.0,
            route: ev['route']?.toString() ?? 'oral',
            inputUnit: inputUnit,
            extras: extras,
          ),
        );
      }
    } catch (_) {}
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
      );
    }).toList();
  }

  void _recompute() {
    _revision += 1;
    _allDrugs = _engine.getAllDrugs();
    _doses = _buildDisplayDoses();
    _labResults = _engine.getLabResults();
    _calibModel = _engine.getCalibrationModel();

    final simList = _engine.runSimulation();
    final bands = <String, CalibrationBand>{};
    for (final s in simList) {
      if (s.drugName.isEmpty || s.timeH.isEmpty) continue;
      final b = _engine.getCalibrationBand(s);
      if (b != null) bands[s.drugName] = b;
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
    );
  }

  void refreshActiveDdiWarnings({double? nowH}) {
    final next = evaluateActiveInteractions(
      _engine.getAllDoses(),
      _engine.getDrug,
      config: _ddiConfig,
      nowH: nowH,
    );
    var changed = next.length != _activeDdiWarnings.length;
    if (!changed) {
      for (var i = 0; i < next.length; i++) {
        if (next[i].id != _activeDdiWarnings[i].id ||
            next[i].severity != _activeDdiWarnings[i].severity) {
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      _activeDdiWarnings = next;
      notifyListeners();
    }
  }

  void refreshSimulation() {
    _recompute();
    notifyListeners();
  }

  Map<String, dynamic> _buildExportPayload({required bool includeExtras}) {
    final allDrugs = _engine.getAllDrugs();
    final nameMap = {for (final d in allDrugs) d.drugId: d.name};

    final events = _engine.getAllDoses().map((d) {
      final extrasMap = <String, dynamic>{
        'drug_id': d.drugId,
        if (d.inputUnit != null) 'input_unit': d.inputUnit,
        if (d.extras != null) ...d.extras!.toJson(),
      };
      return {
        'id': d.doseId,
        'route': d.route.isNotEmpty ? d.route : 'oral',
        'ester': nameMap[d.drugId] ?? d.drugId,
        'timeH': d.timestamp,
        'doseMG': d.doseAmount,
        'extras': extrasMap,
      };
    }).toList();

    final payload = <String, dynamic>{
      'meta': {
        'version': 2,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
      },
      'weight': _engine.getWeight(),
      'events': events,
    };

    if (includeExtras) {
      final customDrugs = allDrugs
          .where((d) => d.source == DrugSource.custom)
          .map((d) => d.toRawJson())
          .toList();
      if (customDrugs.isNotEmpty) payload['customDrugs'] = customDrugs;
      payload['calibration'] = {
        'model': _engine.getCalibrationModel().id,
        'labResults': _engine.getLabResults().map((l) => l.toJson()).toList(),
      };
      if (_plans.isNotEmpty) {
        payload['plans'] = _plans.map((p) => p.toJson()).toList();
      }
    }
    return payload;
  }

  /// Snapshot written to a user-selected sync folder, matching the original
  /// browser build's `data/` layout.
  /// Flushes pending state, including an attached external sync folder.
  Future<void> flush() => _persistAll();

  Map<String, String> exportFolderFiles() {
    final customDrugs = _engine
        .getAllDrugs()
        .where((d) => d.source == DrugSource.custom)
        .map((d) => d.toRawJson())
        .toList();
    return {
      'custom_drugs.json': jsonEncode(customDrugs),
      'doses.json': jsonEncode(_buildExportPayload(includeExtras: false)),
      'user.json': _engine.serializeUserData(),
    };
  }

  Future<void> _persistUser() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setDouble(weightCacheKey, _engine.getWeight());
      await prefs.setString(userStorageKey, _engine.serializeUserData());
    } catch (_) {}
  }

  Future<DdiConfig?> _loadDdiConfig() async {
    try {
      final raw = await Future.wait(ddiAssetPaths.map(rootBundle.loadString));
      final journalOnly = <String>{};
      final classes = <dynamic>[];
      final interactions = <dynamic>[];
      for (final text in raw) {
        final decoded = jsonDecode(text);
        if (decoded is! Map) continue;
        journalOnly.addAll(
          (decoded['journal_only_classes'] as List? ?? const []).map(
            (value) => value.toString(),
          ),
        );
        classes.addAll(decoded['classes'] as List? ?? const []);
        interactions.addAll(decoded['interactions'] as List? ?? const []);
      }
      return DdiConfig.fromJson({
        'journal_only_classes': journalOnly.toList(),
        'classes': classes,
        'interactions': interactions,
      });
    } catch (_) {
      return null;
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
      final records = _parseDrugTexts([await rootBundle.loadString(path)]);
      _engine.registerDrugRecords(records);
      _loadedJournalGroups.add(group);
      _allDrugs = _engine.getAllDrugs();
      refreshActiveDdiWarnings();
      notifyListeners();
      return true;
    } catch (_) {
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
    _customDrugSets[setKey] = prepared;
    for (final raw in prepared) {
      _engine.registerDrug(raw);
    }
    _recompute();
    notifyListeners();
    await _persistAll();
    return prepared.length;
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
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      final writes = <Future<bool>>[];
      if (user) {
        writes.add(prefs.setDouble(weightCacheKey, _engine.getWeight()));
        writes.add(prefs.setString(userStorageKey, _engine.serializeUserData()));
      }
      if (customDrugs) {
        final list = _engine
            .getAllDrugs()
            .where((d) => d.source == DrugSource.custom)
            .map((d) => d.toRawJson())
            .toList();
        writes.add(prefs.setString(customDrugsStorageKey, jsonEncode(list)));
      }
      if (customDrugSets) {
        writes.add(
          prefs.setString(customDrugSetsStorageKey, jsonEncode(_customDrugSets)),
        );
      }
      if (doses) {
        writes.add(
          prefs.setString(
            dosesStorageKey,
            jsonEncode(_buildExportPayload(includeExtras: false)),
          ),
        );
      }
      if (plans) {
        writes.add(
          prefs.setString(
            plansStorageKey,
            jsonEncode(_plans.map((p) => p.toJson()).toList()),
          ),
        );
      }
      if (writes.isNotEmpty) {
        await Future.wait(writes);
      }
      if (syncFolder) {
        final bridge = PlatformBridge.instance;
        if (bridge.supportsFolderSync && bridge.folderPermissionGranted) {
          await bridge.writeFolderFiles(exportFolderFiles());
        }
      }
    } catch (_) {}
  }

  Future<void> _persistAll() => _persistSlices(
    user: true,
    doses: true,
    customDrugs: true,
    customDrugSets: true,
    plans: true,
    syncFolder: true,
  );

  Future<void> setWeight(double kg) async {
    _engine.setWeight(kg);
    _recompute();
    notifyListeners();
    await _persistUser();
  }

  Future<DrugRecord> addDrug(Map<String, dynamic> rawDrug) async {
    final rec = _engine.registerDrug(rawDrug);
    _recompute();
    notifyListeners();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
    return rec;
  }

  Future<void> deleteDrug(String drugId) async {
    _engine.removeDrug(drugId);
    _recompute();
    notifyListeners();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
  }

  Future<void> addDose(DoseRecord dose) async {
    _engine.addDose(dose);
    _recompute();
    notifyListeners();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> addDosesBatch(List<DoseRecord> list) async {
    if (list.isEmpty) return;
    for (final d in list) {
      _engine.addDose(d);
    }
    _recompute();
    notifyListeners();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> updateDose(DoseRecord dose) async {
    _engine.updateDose(dose);
    _recompute();
    notifyListeners();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> removeDose(String doseId) async {
    _engine.removeDose(doseId);
    _recompute();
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
    _recompute();
    notifyListeners();
    unawaited(_persistUser());
  }

  Future<void> removeLabResult(String id) async {
    _engine.removeLabResult(id);
    _recompute();
    notifyListeners();
    unawaited(_persistUser());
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
    notifyListeners();
    await _persistSlices(plans: true);
  }

  Future<void> deletePlan(String planId) async {
    _plans = _plans.where((p) => p.id != planId).toList();
    notifyListeners();
    await _persistSlices(plans: true);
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

  String exportAllDataJson() =>
      const JsonEncoder.withIndent('  ')
          .convert(_buildExportPayload(includeExtras: true));

  Future<({int doses, int drugs, int labs})> importAllDataJson(
    String jsonStr,
  ) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map) {
      throw const FormatException('Invalid JSON backup format');
    }
    final data = Map<String, dynamic>.from(decoded);

    var drugsImported = 0;
    if (data['customDrugs'] is List) {
      for (final raw in data['customDrugs'] as List) {
        if (raw is Map && raw['drug_id'] != null && raw['name'] != null) {
          _engine.registerDrug(Map<String, dynamic>.from(raw));
          drugsImported++;
        }
      }
    }

    var dosesImported = 0;
    if (data['events'] is List) {
      for (final rawEv in data['events'] as List) {
        if (rawEv is! Map) continue;
        final ev = Map<String, dynamic>.from(rawEv);
        final drugId = _resolveEventDrugId(ev);
        if (drugId == null) continue;
        final extras = _extractDoseExtras(ev['extras']);
        final inputUnit = ev['extras'] is Map
            ? (ev['extras'] as Map)['input_unit']?.toString()
            : null;
        _engine.addDose(
          DoseRecord(
            doseId: (ev['id']?.toString().isNotEmpty == true)
                ? ev['id'].toString()
                : generateUuid(),
            drugId: drugId,
            doseAmount: (ev['doseMG'] as num?)?.toDouble() ?? 0.0,
            timestamp: (ev['timeH'] as num?)?.toDouble() ?? 0.0,
            route: ev['route']?.toString() ?? 'oral',
            inputUnit: inputUnit,
            extras: extras,
          ),
        );
        dosesImported++;
      }
    }

    final w = (data['weight'] as num?)?.toDouble();
    if (w != null && w > 0) _engine.setWeight(w);

    var labsImported = 0;
    if (data['calibration'] is Map) {
      final calib = Map<String, dynamic>.from(data['calibration'] as Map);
      if (calib['model'] == 'ou-kalman' || calib['model'] == 'ratio') {
        _engine.setCalibrationModel(
          CalibrationModelType.fromId(calib['model']?.toString()),
        );
      }
      if (calib['labResults'] is List) {
        for (final rawLab in calib['labResults'] as List) {
          if (rawLab is! Map) continue;
          final m = Map<String, dynamic>.from(rawLab);
          _engine.addLabResult(
            LabResult(
              id: (m['id']?.toString().isNotEmpty == true)
                  ? m['id'].toString()
                  : generateUuid(),
              timeH: (m['time_h'] as num?)?.toDouble() ?? 0.0,
              concValue: (m['conc_value'] as num?)?.toDouble() ?? 0.0,
              unit: m['unit']?.toString().isNotEmpty == true
                  ? m['unit'].toString()
                  : 'pg/mL',
              groupId: m['group_id']?.toString() ?? '',
            ),
          );
          labsImported++;
        }
      }
    }

    if (data['plans'] is List && (data['plans'] as List).isNotEmpty) {
      final merged = <String, Plan>{for (final p in _plans) p.id: p};
      for (final rawPlan in data['plans'] as List) {
        if (rawPlan is Map) {
          final p = Plan.fromJson(Map<String, dynamic>.from(rawPlan));
          if (p.id.isNotEmpty) merged[p.id] = p;
        }
      }
      _plans = merged.values.toList();
    }

    _recompute();
    notifyListeners();
    await _persistAll();
    return (doses: dosesImported, drugs: drugsImported, labs: labsImported);
  }
}
