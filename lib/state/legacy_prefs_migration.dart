import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/index.dart';
import '../features/feelings/domain/feeling_models.dart';
import '../services/database/valence_database.dart';
import 'app_preferences_store.dart';
import 'engine_persistence.dart';
import 'inventory_store.dart';
import 'substance_colors_store.dart';
import 'workbench_store.dart';

/// One-shot transactional migrator from legacy plaintext `SharedPreferences`
/// JSON keys (§20.9) into the encrypted Drift database (§10.7).
///
/// Behavior:
/// - Runs inside a single Drift SQLite transaction whenever any legacy
///   plaintext key is detected in `SharedPreferences`.
/// - Only AFTER the Drift transaction commits cleanly does it remove every
///   migrated plaintext key from `SharedPreferences`.
/// - Leaves ONLY non-sensitive boot UI keys (`valence-theme-v1` and
///   `valence-locale-v1`) in `SharedPreferences` so the lock screen and first
///   frame immediately honor the user's theme and language.
class LegacyPrefsMigration {
  LegacyPrefsMigration._();

  static const String legacySyncFolderKey = 'valence-sync-folder';
  static const String legacyNotifiedSlotsKey = 'valence-notified-slots-v2';

  /// Temporary encrypted KV key holding legacy doses that still require
  /// `ValenceEngine.resolveDrugId` (older v1 exports without `extras.drug_id`).
  static const String kvPendingLegacyDosesJson = 'pending_legacy_doses_v1';

  /// All legacy `SharedPreferences` keys that hold user or privacy-sensitive
  /// data and must be migrated into the encrypted Drift DB and purged.
  static const List<String> allLegacyPlaintextKeys = <String>[
    EnginePersistence.userStorageKey,
    EnginePersistence.weightCacheKey,
    EnginePersistence.customDrugsStorageKey,
    EnginePersistence.customDrugSetsStorageKey,
    EnginePersistence.dosesStorageKey,
    EnginePersistence.plansStorageKey,
    'valence_feelings_json',
    InventoryStore.storageKey,
    SubstanceColorsStore.storageKey,
    legacyNotifiedSlotsKey,
    AppPreferencesStore.storageKey,
    WorkbenchStore.storageKey,
    legacySyncFolderKey,
  ];

  static final RegExp _hexPattern = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// Checks whether any legacy plaintext key exists in [prefs].
  static bool hasLegacyPlaintextKeys(SharedPreferences prefs) {
    for (final key in allLegacyPlaintextKeys) {
      if (prefs.containsKey(key)) return true;
    }
    return false;
  }

  /// Migrates any legacy plaintext keys found in [prefs] into [db] within a
  /// single transaction, then deletes the migrated plaintext keys from [prefs].
  ///
  /// Returns `true` if any legacy data was migrated.
  static Future<bool> migrateIfNeeded(
    ValenceDatabase db,
    SharedPreferences? prefs,
  ) async {
    if (prefs == null) return false;
    final presentKeys = <String>[
      for (final k in allLegacyPlaintextKeys)
        if (prefs.containsKey(k)) k,
    ];
    if (presentKeys.isEmpty) return false;

    final userRaw = prefs.getString(EnginePersistence.userStorageKey);
    final cachedWeight = prefs.getDouble(EnginePersistence.weightCacheKey);
    final customRaw = prefs.getString(EnginePersistence.customDrugsStorageKey);
    final customSetsRaw = prefs.getString(
      EnginePersistence.customDrugSetsStorageKey,
    );
    final dosesRaw = prefs.getString(EnginePersistence.dosesStorageKey);
    final plansRaw = prefs.getString(EnginePersistence.plansStorageKey);
    final feelingsRaw = prefs.getString('valence_feelings_json');
    final inventoryRaw = prefs.getString(InventoryStore.storageKey);
    final colorsRaw = prefs.getString(SubstanceColorsStore.storageKey);
    final notifiedRaw = prefs.getString(legacyNotifiedSlotsKey);
    final appPrefsRaw = prefs.getString(AppPreferencesStore.storageKey);
    final workbenchRaw = prefs.getString(WorkbenchStore.storageKey);
    final syncFolderRaw = prefs.getString(legacySyncFolderKey);

    await db.transaction(() async {
      // 1. User profile + lab results
      if (await db.loadUserProfile() == null &&
          ((userRaw != null && userRaw.isNotEmpty) || cachedWeight != null)) {
        var weightKg = 60.0;
        var calibModel = CalibrationModelType.ratio.id;
        final labRows = <DbLabResultsCompanion>[];
        if (userRaw != null && userRaw.isNotEmpty) {
          try {
            final decoded = jsonDecode(userRaw);
            if (decoded is Map) {
              final user = ValenceUserData.fromJson(
                Map<String, dynamic>.from(decoded),
              );
              weightKg = user.weightKg;
              calibModel = user.calibrationModel.id;
              for (final lab in user.labResults) {
                labRows.add(
                  DbLabResultsCompanion.insert(
                    id: lab.id,
                    drugId: lab.groupId,
                    timeH: lab.timeH,
                    concValue: lab.concValue,
                    unit: lab.unit,
                    payloadJson: jsonEncode(lab.toJson()),
                  ),
                );
              }
            }
          } on Object catch (e) {
            debugPrint('LegacyPrefsMigration: failed to parse user json: $e');
          }
        }
        if (cachedWeight != null &&
            cachedWeight >= 10 &&
            cachedWeight <= 400 &&
            (userRaw == null || weightKg == 60.0)) {
          weightKg = cachedWeight;
        }
        await db.saveUserProfile(
          weightKg: weightKg,
          calibrationModel: calibModel,
        );
        if (labRows.isNotEmpty && (await db.loadLabResults()).isEmpty) {
          await db.replaceAllLabResultsInTx(labRows);
        }
      }

      // 2. Custom drugs
      if (customRaw != null &&
          customRaw.isNotEmpty &&
          (await db.loadCustomDrugs()).isEmpty) {
        try {
          final parsed = jsonDecode(customRaw);
          if (parsed is List) {
            final rows = <DbCustomDrugsCompanion>[];
            for (final item in parsed) {
              final res = EnginePersistence.parseUserDrugSafely(item);
              final rec = res.record;
              if (rec != null) {
                rows.add(
                  DbCustomDrugsCompanion.insert(
                    drugId: rec.drugId,
                    name: rec.name,
                    zhName: Value(rec.zhName),
                    payloadJson: jsonEncode(rec.toRawJson()),
                  ),
                );
              }
            }
            if (rows.isNotEmpty) {
              await db.replaceAllCustomDrugsInTx(rows);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse custom drugs: $e');
        }
      }

      // 3. Custom drug sets
      if (customSetsRaw != null &&
          customSetsRaw.isNotEmpty &&
          (await db.loadCustomDrugSets()).isEmpty) {
        try {
          final parsed = jsonDecode(customSetsRaw);
          if (parsed is Map) {
            final rows = <DbCustomDrugSetsCompanion>[];
            parsed.forEach((key, value) {
              if (value is List) {
                final list = value
                    .whereType<Map>()
                    .map((m) => Map<String, dynamic>.from(m))
                    .toList();
                rows.add(
                  DbCustomDrugSetsCompanion.insert(
                    setName: key.toString(),
                    payloadJson: jsonEncode(list),
                  ),
                );
              }
            });
            if (rows.isNotEmpty) {
              await db.replaceAllCustomDrugSetsInTx(rows);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse custom sets: $e');
        }
      }

      // 4. Doses (resolve direct `extras.drug_id` immediately; defer any
      //    ancient `ester`-only legacy events inside encrypted KV for engine
      //    resolution during EngineStore.init).
      if (dosesRaw != null &&
          dosesRaw.isNotEmpty &&
          (await db.loadDoses()).isEmpty) {
        try {
          final decoded = jsonDecode(dosesRaw);
          if (decoded is Map) {
            final data = Map<String, dynamic>.from(decoded);
            final w = (data['weight'] as num?)?.toDouble();
            if (w != null && w > 0 && await db.loadUserProfile() == null) {
              await db.saveUserProfile(
                weightKg: w,
                calibrationModel: CalibrationModelType.ratio.id,
              );
            }
            final events = data['events'];
            if (events is List) {
              final directRows = <DbDosesCompanion>[];
              final unresolvedEvents = <Map<String, dynamic>>[];
              for (final rawEv in events) {
                if (rawEv is! Map) continue;
                final ev = Map<String, dynamic>.from(rawEv);
                final rawExtras = ev['extras'];
                final extrasMap = rawExtras is Map ? rawExtras : null;
                final directDrugId = extrasMap?['drug_id']?.toString().trim();
                if (directDrugId != null && directDrugId.isNotEmpty) {
                  final parsedExtras = EnginePersistence.parseDoseExtras(
                    rawExtras,
                  );
                  final rawMember =
                      (ev['member_id'] ?? extrasMap?['member_id'])
                          ?.toString()
                          .trim();
                  directRows.add(
                    DbDosesCompanion.insert(
                      doseId: (ev['id']?.toString().isNotEmpty == true)
                          ? ev['id'].toString()
                          : generateUuid(),
                      drugId: directDrugId,
                      doseAmountMg: (ev['doseMG'] as num?)?.toDouble() ?? 0.0,
                      timestampH: (ev['timeH'] as num?)?.toDouble() ?? 0.0,
                      route: ev['route']?.toString() ?? 'oral',
                      inputUnit: Value(extrasMap?['input_unit']?.toString()),
                      memberId: Value(
                        (rawMember != null && rawMember.isNotEmpty)
                            ? rawMember
                            : null,
                      ),
                      extrasJson: Value(
                        parsedExtras == null
                            ? null
                            : jsonEncode(parsedExtras.toJson()),
                      ),
                    ),
                  );
                } else {
                  unresolvedEvents.add(ev);
                }
              }
              if (directRows.isNotEmpty) {
                await db.replaceAllDosesInTx(directRows);
              }
              if (unresolvedEvents.isNotEmpty) {
                await db.setKv(
                  kvPendingLegacyDosesJson,
                  jsonEncode({'events': unresolvedEvents}),
                );
              }
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse doses: $e');
        }
      }

      // 5. Plans
      if (plansRaw != null &&
          plansRaw.isNotEmpty &&
          (await db.loadPlans()).isEmpty) {
        try {
          final parsed = jsonDecode(plansRaw);
          if (parsed is List) {
            final rows = <DbPlansCompanion>[];
            for (final raw in parsed) {
              if (raw is! Map) continue;
              final plan = Plan.fromJson(Map<String, dynamic>.from(raw));
              rows.add(
                DbPlansCompanion.insert(
                  id: plan.id,
                  name: plan.name,
                  drugId: plan.drugId,
                  reminderEnabled: Value(plan.reminderEnabled),
                  updatedAt: plan.updatedAt,
                  payloadJson: jsonEncode(plan.toJson()),
                ),
              );
            }
            if (rows.isNotEmpty) {
              await db.replaceAllPlansInTx(rows);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse plans: $e');
        }
      }

      // 6. Feelings
      if (feelingsRaw != null &&
          feelingsRaw.isNotEmpty &&
          (await db.loadFeelings()).isEmpty) {
        try {
          final parsed = jsonDecode(feelingsRaw);
          if (parsed is List) {
            final rows = <DbFeelingsCompanion>[];
            for (final raw in parsed) {
              if (raw is! Map) continue;
              try {
                final entry = FeelingEntry.fromJson(
                  Map<String, dynamic>.from(raw),
                );
                rows.add(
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
                );
              } on Object catch (e) {
                debugPrint('LegacyPrefsMigration: skipped feeling entry: $e');
              }
            }
            if (rows.isNotEmpty) {
              await db.replaceAllFeelingsInTx(rows);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse feelings: $e');
        }
      }

      // 7. Inventory
      if (inventoryRaw != null &&
          inventoryRaw.isNotEmpty &&
          (await db.loadInventoryItems()).isEmpty) {
        try {
          final parsed = jsonDecode(inventoryRaw);
          if (parsed is List) {
            final rows = <DbInventoryItemsCompanion>[];
            for (final raw in parsed) {
              if (raw is! Map) continue;
              final item = InventoryItem.fromJson(
                Map<String, dynamic>.from(raw),
              );
              rows.add(
                DbInventoryItemsCompanion.insert(
                  id: item.id,
                  drugId: item.drugId,
                  drugName: item.drugName,
                  quantity: item.quantity,
                  unit: item.unit,
                  updatedAt: item.updatedAt,
                  payloadJson: jsonEncode(item.toJson()),
                ),
              );
            }
            if (rows.isNotEmpty) {
              await db.replaceAllInventoryItemsInTx(rows);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse inventory: $e');
        }
      }

      // 8. Substance colors
      if (colorsRaw != null &&
          colorsRaw.isNotEmpty &&
          (await db.loadSubstanceColors()).isEmpty) {
        try {
          final parsed = jsonDecode(colorsRaw);
          if (parsed is Map) {
            final clean = <String, String>{};
            parsed.forEach((k, v) {
              if (v is String && _hexPattern.hasMatch(v)) {
                clean[k.toString()] = v.toUpperCase();
              }
            });
            if (clean.isNotEmpty) {
              await db.replaceAllSubstanceColorsInTx(clean);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse colors: $e');
        }
      }

      // 9. Reminder notified slots
      if (notifiedRaw != null && notifiedRaw.isNotEmpty) {
        try {
          final parsed = jsonDecode(notifiedRaw);
          if (parsed is Map) {
            final clean = <String, int>{};
            parsed.forEach((k, v) {
              final ts = v is num ? v.toInt() : int.tryParse('$v');
              if (ts != null) clean[k.toString()] = ts;
            });
            if (clean.isNotEmpty) {
              await db.replaceNotifiedSlotsInTx(clean);
            }
          }
        } on Object catch (e) {
          debugPrint('LegacyPrefsMigration: failed to parse notified slots: $e');
        }
      }

      // 10. Privacy-sensitive app preferences, workbench layout & sync folder
      if (appPrefsRaw != null &&
          appPrefsRaw.isNotEmpty &&
          await db.getKv(ValenceDatabase.kvAppPreferences) == null) {
        await db.setKv(ValenceDatabase.kvAppPreferences, appPrefsRaw);
      }
      if (workbenchRaw != null &&
          workbenchRaw.isNotEmpty &&
          await db.getKv(ValenceDatabase.kvWorkbenchLayout) == null) {
        await db.setKv(ValenceDatabase.kvWorkbenchLayout, workbenchRaw);
      }
      if (syncFolderRaw != null &&
          syncFolderRaw.trim().isNotEmpty &&
          await db.getKv(ValenceDatabase.kvSyncFolderPath) == null) {
        await db.setKv(ValenceDatabase.kvSyncFolderPath, syncFolderRaw.trim());
      }

      await db.setKv(
        ValenceDatabase.kvLegacyMigrationDone,
        DateTime.now().toUtc().toIso8601String(),
      );
    });

    // Transaction committed cleanly: purge EVERY migrated plaintext key from
    // SharedPreferences so no plaintext user JSON remains on disk.
    for (final key in presentKeys) {
      await prefs.remove(key);
    }
    return true;
  }
}
