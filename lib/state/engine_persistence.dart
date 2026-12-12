import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show compute, kDebugMode, kIsWeb;

import '../engine/index.dart';
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import '../services/platform_bridge.dart';

typedef PersistenceErrorHandler = void Function(String operation, Object error);

/// Per-store FIFO serial write queue ensuring concurrent persistence requests
/// execute in submission order without cross-instance or cross-zone contention.
class EngineWriteQueue {
  Future<void>? _tail;

  Future<T> enqueue<T>(Future<T> Function() task) async {
    final previous = _tail;
    final gate = Completer<void>();
    _tail = gate.future;
    if (previous != null) {
      await previous;
    }
    try {
      return await task();
    } finally {
      if (identical(_tail, gate.future)) {
        _tail = null;
      }
      if (!gate.isCompleted) gate.complete();
    }
  }
}

const int _isolateJsonThresholdChars = 32768;

Object? _decodeJsonPayload(String raw) => jsonDecode(raw);

String _encodePrettyJsonPayload(Map<String, dynamic> payload) =>
    const JsonEncoder.withIndent('  ').convert(payload);

Future<Object?> decodeJsonOffMain(String raw) {
  if (kIsWeb || kDebugMode || raw.length < _isolateJsonThresholdChars) {
    return Future<Object?>.value(jsonDecode(raw));
  }
  return compute(_decodeJsonPayload, raw);
}

Future<String> encodePrettyJsonOffMain(Map<String, dynamic> payload) {
  if (kIsWeb || kDebugMode) {
    return Future<String>.value(_encodePrettyJsonPayload(payload));
  }
  return compute(_encodePrettyJsonPayload, payload);
}

/// Thrown when an imported backup declares a `meta.version` newer than this
/// client understands, preventing silent data loss or partial misparsing.
class UnsupportedBackupVersionException implements FormatException {
  const UnsupportedBackupVersionException({
    required this.foundVersion,
    required this.maxSupportedVersion,
  });

  final int foundVersion;
  final int maxSupportedVersion;

  @override
  String get message =>
      'Backup data format v$foundVersion is newer than max supported v$maxSupportedVersion';

  @override
  int? get offset => null;

  @override
  Object? get source => foundVersion;

  @override
  String toString() => 'UnsupportedBackupVersionException: $message';
}

/// Result summary returned by [EngineStore.importAllDataJson], exposing both
/// imported record counts and any trust-boundary repairs or skipped entries.
class BackupImportReport {
  const BackupImportReport({
    required this.doses,
    required this.drugs,
    required this.labs,
    this.repairedDrugs = 0,
    this.skippedDrugs = 0,
    this.skippedDoses = 0,
    this.sourceVersion = EnginePersistence.currentBackupVersion,
    this.warnings = const [],
  });

  final int doses;
  final int drugs;
  final int labs;
  final int repairedDrugs;
  final int skippedDrugs;
  final int skippedDoses;
  final int sourceVersion;
  final List<String> warnings;

  bool get hasDiagnostics =>
      repairedDrugs > 0 ||
      skippedDrugs > 0 ||
      skippedDoses > 0 ||
      warnings.isNotEmpty;
}

/// Persistence & backup serialization helpers extracted from [EngineStore].
///
/// Keeps JSON payload encoding/decoding (including `meta.version` contract
/// validation, explicit v1 -> v2 migration, lenient user-drug recovery, legacy
/// camelCase keys, and forward-compatible `member_id` attribution) isolated
/// from live simulation state management.
class EnginePersistence {
  /// Independent data-envelope schema contract (decoupled from app semver).
  static const int minSupportedBackupVersion = 1;
  static const int currentBackupVersion = 2;
  static const int maxSupportedBackupVersion = 2;

  static const String userStorageKey = 'valence_user_json';
  static const String customDrugsStorageKey = 'valence_custom_drugs_json';
  static const String customDrugSetsStorageKey =
      'valence_custom_drug_sets_json';
  static const String dosesStorageKey = 'valence_doses_json';
  static const String plansStorageKey = 'valence_plans_json';
  static const String weightCacheKey = 'valence-weight-kg';

  /// Reserved top-level keys owned by the core medication backup envelope.
  ///
  /// Future modules (Mood/Feelings, Multiplicity/Plurality) attach their own
  /// top-level sections via `extraSections` without colliding with core data.
  static const Set<String> coreBackupKeys = {
    'meta',
    'weight',
    'events',
    'customDrugs',
    'calibration',
    'plans',
  };

  /// Extracts non-core modular backup sections (e.g. future `feelings` or
  /// `plurality` slices) from a decoded backup envelope while preserving full
  /// backward compatibility with v1/v2 medication-only backups.
  static Map<String, dynamic> extractExternalBackupSections(
    Map<String, dynamic> decoded,
  ) {
    final external = <String, dynamic>{};
    decoded.forEach((key, value) {
      if (!coreBackupKeys.contains(key)) {
        external[key] = value;
      }
    });
    return external;
  }

  /// Validates the backup envelope's `meta.version` contract and migrates v1
  /// payloads (including legacy Vue / early 2.0 exports without `meta`) into
  /// canonical v2 shape.
  ///
  /// - Accepts v1 (or absent `meta` treated as v1) and v2.
  /// - Explicitly rejects `version > maxSupportedBackupVersion` with
  ///   [UnsupportedBackupVersionException].
  static ({int sourceVersion, Map<String, dynamic> data})
  validateAndMigrateBackup(Map<String, dynamic> raw) {
    var version = 1;
    final metaRaw = raw['meta'];
    if (metaRaw is Map && metaRaw.containsKey('version')) {
      final vRaw = metaRaw['version'];
      if (vRaw is int) {
        version = vRaw;
      } else if (vRaw is num && vRaw == vRaw.roundToDouble()) {
        version = vRaw.round();
      } else {
        throw FormatException('Invalid backup meta.version: $vRaw');
      }
    } else if (raw.containsKey('version')) {
      final vRaw = raw['version'];
      if (vRaw is int) {
        version = vRaw;
      } else if (vRaw is num && vRaw == vRaw.roundToDouble()) {
        version = vRaw.round();
      }
    }

    if (version < minSupportedBackupVersion) {
      throw FormatException('Invalid backup meta.version: $version');
    }
    if (version > maxSupportedBackupVersion) {
      throw UnsupportedBackupVersionException(
        foundVersion: version,
        maxSupportedVersion: maxSupportedBackupVersion,
      );
    }

    if (version == 1) {
      return (sourceVersion: 1, data: _migrateV1ToV2(raw));
    }
    return (sourceVersion: version, data: raw);
  }

  static Map<String, dynamic> _migrateV1ToV2(Map<String, dynamic> raw) {
    final migrated = Map<String, dynamic>.from(raw);
    // Normalize legacy `weight_kg` -> `weight`
    if (migrated['weight'] == null && migrated['weight_kg'] != null) {
      migrated['weight'] = migrated['weight_kg'];
    }
    // Normalize v1 string-encoded `calibration` JSON or root `lab_results` into v2 map
    if (migrated['calibration'] is String ||
        (migrated['calibration'] == null &&
            (migrated['lab_results'] is List ||
                migrated['calib_model'] != null))) {
      final user = ValenceUserData.fromJson(migrated);
      migrated['calibration'] = {
        'model': user.calibrationModel.id,
        'labResults': user.labResults.map((l) => l.toJson()).toList(),
      };
    }
    final existingMeta = migrated['meta'] is Map
        ? Map<String, dynamic>.from(migrated['meta'] as Map)
        : <String, dynamic>{};
    migrated['meta'] = {
      ...existingMeta,
      'version': currentBackupVersion,
      'migratedFromVersion': 1,
    };
    return migrated;
  }

  /// Trust-boundary parser for user-supplied / historical custom drugs.
  ///
  /// Unlike built-in datasets (which fail loudly via strict parsing), user
  /// backups and legacy custom drug entries are first validated strictly, then
  /// recovered leniently when incomplete (e.g. missing `model_type`/`routes`
  /// from Vue or early 2.0 exports), or skipped with a warning if unrecoverable.
  static ({DrugRecord? record, bool repaired, String? warning})
  parseUserDrugSafely(dynamic raw) {
    if (raw is! Map) {
      return (
        record: null,
        repaired: false,
        warning: 'Skipped non-object custom drug entry',
      );
    }
    final map = Map<String, dynamic>.from(raw);
    try {
      final strictRec = DrugRecord.fromRawJson(map, strict: true);
      return (record: strictRec, repaired: false, warning: null);
    } on FormatException catch (strictErr) {
      final rawId = map['drug_id']?.toString().trim() ?? '';
      final rawName = map['name']?.toString().trim() ?? '';
      if (rawId.isEmpty && rawName.isEmpty) {
        return (
          record: null,
          repaired: false,
          warning:
              'Skipped unrecoverable custom drug (missing both drug_id and name)',
        );
      }
      try {
        final patched = Map<String, dynamic>.from(map);
        if (rawId.isEmpty) {
          final slug = rawName
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
              .replaceAll(RegExp(r'^_+|_+$'), '');
          patched['drug_id'] =
              'custom_recovered_${slug.isEmpty ? generateUuid() : slug}';
        }
        if (rawName.isEmpty) {
          patched['name'] = rawId;
        }
        final rawParams = patched['parameters'];
        final hasNumericParams =
            rawParams is Map &&
            rawParams.values.any((v) => v is num && v.isFinite);
        if (!hasNumericParams && patched['tracked_only'] != true) {
          patched['tracked_only'] = true;
          patched['model_type'] = 'tracked_only';
        }
        final rec = DrugRecord.fromRawJson(patched, strict: false);
        return (
          record: rec,
          repaired: true,
          warning: 'Repaired legacy custom drug "${rec.drugId}": ${strictErr.message}',
        );
      } on Object catch (e) {
        return (
          record: null,
          repaired: false,
          warning: 'Skipped corrupted custom drug "$rawId": $e',
        );
      }
    } on Object catch (e) {
      return (
        record: null,
        repaired: false,
        warning: 'Skipped corrupted custom drug entry: $e',
      );
    }
  }

  static DoseExtras? parseDoseExtras(dynamic raw) {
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

  static String? resolveEventDrugId(
    Map<String, dynamic> ev,
    ValenceEngine engine,
  ) {
    final extras = ev['extras'];
    if (extras is Map && extras['drug_id'] != null) {
      final id = extras['drug_id'].toString();
      if (id.isNotEmpty) return id;
    }
    final ester = ev['ester']?.toString();
    if (ester != null && ester.isNotEmpty) {
      return engine.resolveDrugId(ester);
    }
    return null;
  }

  static DoseRecord? parseDoseEvent(
    Map<String, dynamic> ev,
    ValenceEngine engine,
  ) {
    final drugId = resolveEventDrugId(ev, engine);
    if (drugId == null) return null;
    final rawExtras = ev['extras'];
    final extrasMap = rawExtras is Map ? rawExtras : null;
    final inputUnit = extrasMap?['input_unit']?.toString();
    final rawMember =
        (ev['member_id'] ?? extrasMap?['member_id'])?.toString().trim();
    return DoseRecord(
      doseId: (ev['id']?.toString().isNotEmpty == true)
          ? ev['id'].toString()
          : generateUuid(),
      drugId: drugId,
      doseAmount: (ev['doseMG'] as num?)?.toDouble() ?? 0.0,
      timestamp: (ev['timeH'] as num?)?.toDouble() ?? 0.0,
      route: ev['route']?.toString() ?? 'oral',
      inputUnit: inputUnit,
      extras: parseDoseExtras(rawExtras),
      memberId: (rawMember != null && rawMember.isNotEmpty) ? rawMember : null,
    );
  }

  static ({int imported, int skipped, List<String> warnings})
  ingestDoseEventsSafely(List<dynamic> events, ValenceEngine engine) {
    var imported = 0;
    var skipped = 0;
    final warnings = <String>[];
    for (var i = 0; i < events.length; i++) {
      final rawEv = events[i];
      if (rawEv is! Map) {
        skipped++;
        warnings.add('Skipped non-object dose event at index $i');
        continue;
      }
      try {
        final dose = parseDoseEvent(Map<String, dynamic>.from(rawEv), engine);
        if (dose != null) {
          engine.addDose(dose);
          imported++;
        } else {
          skipped++;
          warnings.add('Skipped unresolvable dose event at index $i');
        }
      } on Object catch (e) {
        skipped++;
        warnings.add('Skipped corrupted dose event at index $i: $e');
      }
    }
    return (imported: imported, skipped: skipped, warnings: warnings);
  }

  static int ingestDoseEventsList(List<dynamic> events, ValenceEngine engine) =>
      ingestDoseEventsSafely(events, engine).imported;

  static void ingestDosesJson(String raw, ValenceEngine engine) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final data = Map<String, dynamic>.from(decoded);
      final w = (data['weight'] as num?)?.toDouble();
      if (w != null && w > 0) {
        engine.setWeight(w);
      }
      final events = data['events'];
      if (events is List) {
        ingestDoseEventsList(events, engine);
      }
    } on Object catch (e) {
      appLog('EnginePersistence.ingestDosesJson failed: $e');
    }
  }

  static Map<String, dynamic> buildExportPayload({
    required ValenceEngine engine,
    required List<Plan> plans,
    required bool includeExtras,
    Map<String, dynamic>? extraSections,
  }) {
    final allDrugs = engine.getAllDrugs();
    final nameMap = {for (final d in allDrugs) d.drugId: d.name};

    final events = engine.getAllDoses().map((d) {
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
        if (d.memberId != null && d.memberId!.isNotEmpty)
          'member_id': d.memberId,
        'extras': extrasMap,
      };
    }).toList();

    final payload = <String, dynamic>{
      'meta': {
        'version': currentBackupVersion,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
      },
      'weight': engine.getWeight(),
      'events': events,
    };

    if (includeExtras) {
      final customDrugs = allDrugs
          .where((d) => d.source == DrugSource.custom)
          .map((d) => d.toRawJson())
          .toList();
      if (customDrugs.isNotEmpty) payload['customDrugs'] = customDrugs;
      payload['calibration'] = {
        'model': engine.getCalibrationModel().id,
        'labResults': engine.getLabResults().map((l) => l.toJson()).toList(),
      };
      if (plans.isNotEmpty) {
        payload['plans'] = plans.map((p) => p.toJson()).toList();
      }
      if (extraSections != null && extraSections.isNotEmpty) {
        extraSections.forEach((key, value) {
          if (!coreBackupKeys.contains(key)) {
            payload[key] = value;
          }
        });
      }
    }
    return payload;
  }

  static Map<String, String> exportFolderFiles({
    required ValenceEngine engine,
    required List<Plan> plans,
    List<Map<String, dynamic>>? feelingsJson,
  }) {
    final customDrugs = engine
        .getAllDrugs()
        .where((d) => d.source == DrugSource.custom)
        .map((d) => d.toRawJson())
        .toList();
    return {
      'custom_drugs.json': jsonEncode(customDrugs),
      'doses.json': jsonEncode(
        buildExportPayload(engine: engine, plans: plans, includeExtras: false),
      ),
      'user.json': engine.serializeUserData(),
      'plans.json': jsonEncode(plans.map((p) => p.toJson()).toList()),
      'feelings.json': jsonEncode(feelingsJson ?? const []),
    };
  }

  /// Serializes encrypted Drift database writes onto [writeQueue] when
  /// provided so rapid edits cannot complete out of order and overwrite newer
  /// snapshots. Never writes plaintext user JSON to `SharedPreferences` (§10.7).
  static Future<void> persistSlices({
    required ValenceDatabase? database,
    required ValenceEngine engine,
    required Map<String, List<Map<String, dynamic>>> customDrugSets,
    required List<Plan> plans,
    EngineWriteQueue? writeQueue,
    List<Map<String, dynamic>> Function()? feelingsJsonProvider,
    bool user = false,
    bool doses = false,
    bool customDrugs = false,
    bool customDrugSetsFlag = false,
    bool plansFlag = false,
    bool syncFolder = false,
    PersistenceErrorHandler? onError,
  }) async {
    Future<void> run() async {
      try {
        final db = database;
        if (db != null &&
            !db.isClosed &&
            (user ||
                customDrugs ||
                customDrugSetsFlag ||
                doses ||
                plansFlag)) {
          await db.transaction(() async {
            if (user) {
              await db.saveUserProfile(
                weightKg: engine.getWeight(),
                calibrationModel: engine.getCalibrationModel().id,
              );
              final labRows = [
                for (final lab in engine.getLabResults())
                  DbLabResultsCompanion.insert(
                    id: lab.id,
                    drugId: lab.groupId,
                    timeH: lab.timeH,
                    concValue: lab.concValue,
                    unit: lab.unit,
                    payloadJson: jsonEncode(lab.toJson()),
                  ),
              ];
              await db.replaceAllLabResultsInTx(labRows);
            }
            if (customDrugs) {
              final drugRows = [
                for (final d in engine.getAllDrugs())
                  if (d.source == DrugSource.custom)
                    DbCustomDrugsCompanion.insert(
                      drugId: d.drugId,
                      name: d.name,
                      zhName: Value(d.zhName),
                      payloadJson: jsonEncode(d.toRawJson()),
                    ),
              ];
              await db.replaceAllCustomDrugsInTx(drugRows);
            }
            if (customDrugSetsFlag) {
              final setRows = [
                for (final entry in customDrugSets.entries)
                  DbCustomDrugSetsCompanion.insert(
                    setName: entry.key,
                    payloadJson: jsonEncode(entry.value),
                  ),
              ];
              await db.replaceAllCustomDrugSetsInTx(setRows);
            }
            if (doses) {
              final doseRows = [
                for (final d in engine.getAllDoses())
                  DbDosesCompanion.insert(
                    doseId: d.doseId,
                    drugId: d.drugId,
                    doseAmountMg: d.doseAmount,
                    timestampH: d.timestamp,
                    route: d.route.isNotEmpty ? d.route : 'oral',
                    inputUnit: Value(d.inputUnit),
                    memberId: Value(
                      (d.memberId != null && d.memberId!.isNotEmpty)
                          ? d.memberId
                          : null,
                    ),
                    extrasJson: Value(
                      d.extras == null ? null : jsonEncode(d.extras!.toJson()),
                    ),
                  ),
              ];
              await db.replaceAllDosesInTx(doseRows);
            }
            if (plansFlag) {
              final planRows = [
                for (final p in plans)
                  DbPlansCompanion.insert(
                    id: p.id,
                    name: p.name,
                    drugId: p.drugId,
                    reminderEnabled: Value(p.reminderEnabled),
                    updatedAt: p.updatedAt,
                    payloadJson: jsonEncode(p.toJson()),
                  ),
              ];
              await db.replaceAllPlansInTx(planRows);
            }
          });
        }
        if (syncFolder) {
          final bridge = PlatformBridge.instance;
          if (bridge.supportsFolderSync && bridge.folderPermissionGranted) {
            await bridge.writeFolderFiles(
              exportFolderFiles(
                engine: engine,
                plans: plans,
                feelingsJson: feelingsJsonProvider?.call(),
              ),
            );
          }
        }
      } on Object catch (e) {
        if (database != null && database.isClosed) return;
        appLog('EnginePersistence.persistSlices failed: $e');
        onError?.call('persistSlices', e);
      }
    }

    if (writeQueue != null) {
      return writeQueue.enqueue(run);
    }
    return run();
  }
}
