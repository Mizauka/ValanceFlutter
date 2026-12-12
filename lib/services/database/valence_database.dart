import 'package:drift/drift.dart';

import 'database_connection.dart';

part 'valence_database.g.dart';

/// Singleton user physiological profile & calibration model row.
@DataClassName('DbUserProfileRow')
class DbUserProfiles extends Table {
  IntColumn get id => integer()();
  RealColumn get weightKg => real()();
  TextColumn get calibrationModel => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Laboratory assay records used for PK/PD calibration.
@DataClassName('DbLabResultRow')
@TableIndex(name: 'idx_lab_results_drug_time', columns: {#drugId, #timeH})
class DbLabResults extends Table {
  TextColumn get id => text()();
  TextColumn get drugId => text()();
  RealColumn get timeH => real()();
  RealColumn get concValue => real()();
  TextColumn get unit => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Recorded medication / substance administration events.
@DataClassName('DbDoseRow')
@TableIndex(name: 'idx_doses_timestamp', columns: {#timestampH})
@TableIndex(name: 'idx_doses_drug', columns: {#drugId})
class DbDoses extends Table {
  TextColumn get doseId => text()();
  TextColumn get drugId => text()();
  RealColumn get doseAmountMg => real()();
  RealColumn get timestampH => real()();
  TextColumn get route => text()();
  TextColumn get inputUnit => text().nullable()();
  TextColumn get memberId => text().nullable()();
  TextColumn get extrasJson => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {doseId};
}

/// User-defined custom drugs.
@DataClassName('DbCustomDrugRow')
class DbCustomDrugs extends Table {
  TextColumn get drugId => text()();
  TextColumn get name => text()();
  TextColumn get zhName => text().nullable()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {drugId};
}

/// Imported custom drug sets grouped by set name.
@DataClassName('DbCustomDrugSetRow')
class DbCustomDrugSets extends Table {
  TextColumn get setName => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {setName};
}

/// Recurring weekly medication plans and schedule slots.
@DataClassName('DbPlanRow')
@TableIndex(name: 'idx_plans_drug', columns: {#drugId})
class DbPlans extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get drugId => text()();
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get updatedAt => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Subjective quadrant feeling journal entries with frozen PK snapshots.
@DataClassName('DbFeelingRow')
@TableIndex(name: 'idx_feelings_time', columns: {#timeH})
class DbFeelings extends Table {
  TextColumn get id => text()();
  RealColumn get timeH => real()();
  RealColumn get valence => real()();
  RealColumn get arousal => real()();
  RealColumn get spread => real()();
  TextColumn get memberId => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Medication stock & expiration inventory records.
@DataClassName('DbInventoryItemRow')
@TableIndex(name: 'idx_inventory_drug', columns: {#drugId})
class DbInventoryItems extends Table {
  TextColumn get id => text()();
  TextColumn get drugId => text()();
  TextColumn get drugName => text()();
  RealColumn get quantity => real()();
  TextColumn get unit => text()();
  TextColumn get updatedAt => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// User-assigned substance palette hex colors.
@DataClassName('DbSubstanceColorRow')
class DbSubstanceColors extends Table {
  TextColumn get substanceKey => text()();
  TextColumn get hexColor => text()();

  @override
  Set<Column<Object>> get primaryKey => {substanceKey};
}

/// Deduplication ledger for recently delivered plan reminder notifications.
@DataClassName('DbReminderNotifiedSlotRow')
@TableIndex(name: 'idx_notified_slots_time', columns: {#notifiedAtMs})
class DbReminderNotifiedSlots extends Table {
  TextColumn get slotKey => text()();
  IntColumn get notifiedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {slotKey};
}

/// Encrypted key-value store for privacy-sensitive preferences, layout state,
/// and migration markers.
@DataClassName('DbEncryptedKvRow')
class DbEncryptedKv extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Encrypted Drift database storing all user health, journal, plan, inventory,
/// and privacy-sensitive preference data via SQLite3MultipleCiphers (§10.7).
@DriftDatabase(
  tables: [
    DbUserProfiles,
    DbLabResults,
    DbDoses,
    DbCustomDrugs,
    DbCustomDrugSets,
    DbPlans,
    DbFeelings,
    DbInventoryItems,
    DbSubstanceColors,
    DbReminderNotifiedSlots,
    DbEncryptedKv,
  ],
)
class ValenceDatabase extends _$ValenceDatabase {
  ValenceDatabase(super.e);

  /// Opens the persistent platform encrypted database using [hexKey].
  factory ValenceDatabase.open(String hexKey) {
    return ValenceDatabase(openEncryptedDatabaseConnection(hexKey));
  }

  /// Opens an in-memory encrypted database (exercising real `sqlite3mc`
  /// encryption pragmas) for unit and widget tests.
  factory ValenceDatabase.inMemory({
    String hexKey = _defaultTestHexKey,
  }) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return ValenceDatabase(openEncryptedMemoryConnection(hexKey));
  }

  bool _isClosed = false;

  /// Whether [close] has been invoked on this database instance.
  bool get isClosed => _isClosed;

  @override
  Future<void> close() {
    _isClosed = true;
    return super.close();
  }

  static const String _defaultTestHexKey =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

  static const String kvAppPreferences = 'app_preferences_v1';
  static const String kvWorkbenchLayout = 'workbench_layout_v1';
  static const String kvSyncFolderPath = 'sync_folder_path_v1';
  static const String kvLegacyMigrationDone = 'legacy_prefs_migrated_v1';

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
  );

  /// Returns the active `sqlite3mc` cipher name reported by this connection.
  Future<String?> readActiveCipherName() async {
    final rows = await customSelect('PRAGMA cipher;').get();
    if (rows.isEmpty) return null;
    final first = rows.first.data.values.firstOrNull?.toString().trim();
    return (first != null && first.isNotEmpty) ? first : null;
  }

  // ---- User Profile & Lab Results ----

  Future<DbUserProfileRow?> loadUserProfile() {
    return (select(dbUserProfiles)..where((t) => t.id.equals(1)))
        .getSingleOrNull();
  }

  Future<void> saveUserProfile({
    required double weightKg,
    required String calibrationModel,
  }) {
    return into(dbUserProfiles).insertOnConflictUpdate(
      DbUserProfilesCompanion(
        id: const Value(1),
        weightKg: Value(weightKg),
        calibrationModel: Value(calibrationModel),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<List<DbLabResultRow>> loadLabResults() {
    return (select(
      dbLabResults,
    )..orderBy([(t) => OrderingTerm.asc(t.timeH)])).get();
  }

  Future<void> replaceAllLabResultsInTx(List<DbLabResultsCompanion> rows) async {
    await delete(dbLabResults).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbLabResults, rows);
      });
    }
  }

  Future<void> replaceAllLabResults(List<DbLabResultsCompanion> rows) =>
      transaction(() => replaceAllLabResultsInTx(rows));

  // ---- Doses ----

  Future<List<DbDoseRow>> loadDoses() {
    return (select(
      dbDoses,
    )..orderBy([(t) => OrderingTerm.asc(t.timestampH)])).get();
  }

  Future<void> replaceAllDosesInTx(List<DbDosesCompanion> rows) async {
    await delete(dbDoses).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbDoses, rows);
      });
    }
  }

  Future<void> replaceAllDoses(List<DbDosesCompanion> rows) =>
      transaction(() => replaceAllDosesInTx(rows));

  // ---- Custom Drugs & Drug Sets ----

  Future<List<DbCustomDrugRow>> loadCustomDrugs() {
    return select(dbCustomDrugs).get();
  }

  Future<void> replaceAllCustomDrugsInTx(
    List<DbCustomDrugsCompanion> rows,
  ) async {
    await delete(dbCustomDrugs).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbCustomDrugs, rows);
      });
    }
  }

  Future<void> replaceAllCustomDrugs(List<DbCustomDrugsCompanion> rows) =>
      transaction(() => replaceAllCustomDrugsInTx(rows));

  Future<List<DbCustomDrugSetRow>> loadCustomDrugSets() {
    return select(dbCustomDrugSets).get();
  }

  Future<void> replaceAllCustomDrugSetsInTx(
    List<DbCustomDrugSetsCompanion> rows,
  ) async {
    await delete(dbCustomDrugSets).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbCustomDrugSets, rows);
      });
    }
  }

  Future<void> replaceAllCustomDrugSets(
    List<DbCustomDrugSetsCompanion> rows,
  ) => transaction(() => replaceAllCustomDrugSetsInTx(rows));

  // ---- Plans ----

  Future<List<DbPlanRow>> loadPlans() {
    return select(dbPlans).get();
  }

  Future<void> replaceAllPlansInTx(List<DbPlansCompanion> rows) async {
    await delete(dbPlans).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbPlans, rows);
      });
    }
  }

  Future<void> replaceAllPlans(List<DbPlansCompanion> rows) =>
      transaction(() => replaceAllPlansInTx(rows));

  // ---- Feelings ----

  Future<List<DbFeelingRow>> loadFeelings() {
    return (select(
      dbFeelings,
    )..orderBy([(t) => OrderingTerm.desc(t.timeH)])).get();
  }

  Future<void> replaceAllFeelingsInTx(List<DbFeelingsCompanion> rows) async {
    await delete(dbFeelings).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbFeelings, rows);
      });
    }
  }

  Future<void> replaceAllFeelings(List<DbFeelingsCompanion> rows) =>
      transaction(() => replaceAllFeelingsInTx(rows));

  // ---- Inventory ----

  Future<List<DbInventoryItemRow>> loadInventoryItems() {
    return select(dbInventoryItems).get();
  }

  Future<void> replaceAllInventoryItemsInTx(
    List<DbInventoryItemsCompanion> rows,
  ) async {
    await delete(dbInventoryItems).go();
    if (rows.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbInventoryItems, rows);
      });
    }
  }

  Future<void> replaceAllInventoryItems(List<DbInventoryItemsCompanion> rows) =>
      transaction(() => replaceAllInventoryItemsInTx(rows));

  // ---- Substance Colors ----

  Future<Map<String, String>> loadSubstanceColors() async {
    final rows = await select(dbSubstanceColors).get();
    return {for (final r in rows) r.substanceKey: r.hexColor};
  }

  Future<void> replaceAllSubstanceColorsInTx(Map<String, String> colors) async {
    await delete(dbSubstanceColors).go();
    if (colors.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbSubstanceColors, [
          for (final entry in colors.entries)
            DbSubstanceColorsCompanion.insert(
              substanceKey: entry.key,
              hexColor: entry.value,
            ),
        ]);
      });
    }
  }

  Future<void> replaceAllSubstanceColors(Map<String, String> colors) =>
      transaction(() => replaceAllSubstanceColorsInTx(colors));

  // ---- Reminder Notified Slots ----

  Future<Map<String, int>> loadNotifiedSlots({required int cutoffMs}) async {
    final rows = await (select(
      dbReminderNotifiedSlots,
    )..where((t) => t.notifiedAtMs.isBiggerOrEqualValue(cutoffMs))).get();
    return {for (final r in rows) r.slotKey: r.notifiedAtMs};
  }

  Future<void> replaceNotifiedSlotsInTx(Map<String, int> slots) async {
    await delete(dbReminderNotifiedSlots).go();
    if (slots.isNotEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(dbReminderNotifiedSlots, [
          for (final entry in slots.entries)
            DbReminderNotifiedSlotsCompanion.insert(
              slotKey: entry.key,
              notifiedAtMs: entry.value,
            ),
        ]);
      });
    }
  }

  Future<void> replaceNotifiedSlots(Map<String, int> slots) =>
      transaction(() => replaceNotifiedSlotsInTx(slots));

  // ---- Encrypted KV Store ----

  Future<String?> getKv(String key) async {
    final row = await (select(
      dbEncryptedKv,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setKv(String key, String value) {
    return into(dbEncryptedKv).insertOnConflictUpdate(
      DbEncryptedKvCompanion.insert(
        key: key,
        value: value,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> deleteKv(String key) {
    return (delete(dbEncryptedKv)..where((t) => t.key.equals(key))).go();
  }

  /// Wipes all user data tables atomically (keeping schema & migration marker).
  Future<void> clearAllUserData() {
    return transaction(() async {
      await delete(dbUserProfiles).go();
      await delete(dbLabResults).go();
      await delete(dbDoses).go();
      await delete(dbCustomDrugs).go();
      await delete(dbCustomDrugSets).go();
      await delete(dbPlans).go();
      await delete(dbFeelings).go();
      await delete(dbInventoryItems).go();
      await delete(dbSubstanceColors).go();
      await delete(dbReminderNotifiedSlots).go();
    });
  }
}
