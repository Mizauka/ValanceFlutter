import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../engine/index.dart';
import '../services/platform_bridge.dart';

/// Persistence & backup serialization helpers extracted from [EngineStore].
///
/// Keeps JSON payload encoding/decoding (including legacy camelCase keys and
/// forward-compatible `member_id` attribution) and `SharedPreferences` /
/// sync-folder I/O isolated from live simulation state management.
class EnginePersistence {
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

  static int ingestDoseEventsList(List<dynamic> events, ValenceEngine engine) {
    var count = 0;
    for (final rawEv in events) {
      if (rawEv is! Map) continue;
      final dose = parseDoseEvent(Map<String, dynamic>.from(rawEv), engine);
      if (dose != null) {
        engine.addDose(dose);
        count++;
      }
    }
    return count;
  }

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
    } catch (_) {}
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
        'version': 2,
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
    };
  }

  static Future<SharedPreferences?> persistSlices({
    required SharedPreferences? existingPrefs,
    required ValenceEngine engine,
    required Map<String, List<Map<String, dynamic>>> customDrugSets,
    required List<Plan> plans,
    bool user = false,
    bool doses = false,
    bool customDrugs = false,
    bool customDrugSetsFlag = false,
    bool plansFlag = false,
    bool syncFolder = false,
  }) async {
    try {
      final prefs = existingPrefs ?? await SharedPreferences.getInstance();
      final writes = <Future<bool>>[];
      if (user) {
        writes.add(prefs.setDouble(weightCacheKey, engine.getWeight()));
        writes.add(prefs.setString(userStorageKey, engine.serializeUserData()));
      }
      if (customDrugs) {
        final list = engine
            .getAllDrugs()
            .where((d) => d.source == DrugSource.custom)
            .map((d) => d.toRawJson())
            .toList();
        writes.add(prefs.setString(customDrugsStorageKey, jsonEncode(list)));
      }
      if (customDrugSetsFlag) {
        writes.add(
          prefs.setString(
            customDrugSetsStorageKey,
            jsonEncode(customDrugSets),
          ),
        );
      }
      if (doses) {
        writes.add(
          prefs.setString(
            dosesStorageKey,
            jsonEncode(
              buildExportPayload(
                engine: engine,
                plans: plans,
                includeExtras: false,
              ),
            ),
          ),
        );
      }
      if (plansFlag) {
        writes.add(
          prefs.setString(
            plansStorageKey,
            jsonEncode(plans.map((p) => p.toJson()).toList()),
          ),
        );
      }
      if (writes.isNotEmpty) {
        await Future.wait(writes);
      }
      if (syncFolder) {
        final bridge = PlatformBridge.instance;
        if (bridge.supportsFolderSync && bridge.folderPermissionGranted) {
          await bridge.writeFolderFiles(
            exportFolderFiles(engine: engine, plans: plans),
          );
        }
      }
      return prefs;
    } catch (_) {
      return existingPrefs;
    }
  }
}
