import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../features/feelings/state/feelings_store.dart';
import '../i18n/i18n.dart';
import '../services/app_log.dart';
import '../services/database/database_connection.dart';
import '../services/database/encryption_key_service.dart';
import '../services/database/valence_database.dart';
import '../services/platform_bridge.dart';
import '../services/system_accent_bridge.dart';
import 'app_preferences_store.dart';
import 'engine_persistence.dart';
import 'engine_store.dart';
import 'inventory_store.dart';
import 'legacy_prefs_migration.dart';
import 'substance_colors_store.dart';
import 'valence_theme_controller.dart';
import 'workbench_store.dart';

class ValenceAppController {
  ValenceAppController({
    VlThemeController? theme,
    VlLocaleController? locale,
    VlToastController? toast,
    AppPreferencesStore? prefs,
    SubstanceColorsStore? colors,
    EngineStore? engine,
    FeelingsStore? feelings,
    InventoryStore? inventory,
    WorkbenchStore? workbench,
    EncryptionKeyService? keyService,
  }) : theme = theme ?? ValenceThemeController(),
       locale = locale ?? VlLocaleController(),
       toast = toast ?? VlToastController(),
       prefs = prefs ?? AppPreferencesStore(),
       colors = colors ?? SubstanceColorsStore(),
       engine = engine ?? EngineStore(),
       inventory = inventory ?? InventoryStore(),
       workbench = workbench ?? WorkbenchStore(),
       keyService =
           keyService ??
           (isRunningInFlutterTest
               ? EncryptionKeyService.inMemory()
               : EncryptionKeyService()) {
    this.feelings = feelings ?? FeelingsStore(engine: this.engine);
    this.engine.feelingsJsonProvider = this.feelings.exportJsonList;
    this.engine.onPersistenceError = _handlePersistenceError;
    this.engine.onDoseAdded = _handleDoseAddedForInventory;
    this.feelings.onPersistenceError = _handlePersistenceError;
    this.feelings.onPersisted = this.engine.syncFolderOnly;
  }

  static const String themeStorageKey = 'valence-theme-v1';
  static const String localeStorageKey = 'valence-locale-v1';

  final VlThemeController theme;
  final VlLocaleController locale;
  final VlToastController toast;
  final AppPreferencesStore prefs;
  final SubstanceColorsStore colors;
  final EngineStore engine;
  late final FeelingsStore feelings;
  final InventoryStore inventory;
  final WorkbenchStore workbench;
  final EncryptionKeyService keyService;

  SharedPreferences? _sharedPrefs;
  ValenceDatabase? _database;
  bool _ownsDatabase = false;
  String? _activeHexKey;
  String? _activeCipherName;
  final ValueNotifier<VaultLockStatus> _lockStatus =
      ValueNotifier<VaultLockStatus>(VaultLockStatus.unlockedAuto);

  ValenceDatabase Function(String hexKey)? _databaseFactory;
  List<dynamic>? _initPresetDrugs;
  Map<String, dynamic>? _initDdiConfigJson;
  bool _initLoadBundledAssets = true;
  bool _initUseInMemoryDatabase = false;

  bool _listenersAttached = false;
  bool _disposed = false;
  Set<JournalGroup> _deferredJournalGroups = const {};
  Future<void> Function()? onSyncReminders;
  DateTime? _lastPersistErrorToastAt;

  ValenceDatabase? get database => _database;
  String? get activeCipherName => _activeCipherName;
  ValueListenable<VaultLockStatus> get lockStatusListenable => _lockStatus;
  VaultLockStatus get lockStatus => _lockStatus.value;
  bool get isVaultLocked =>
      _lockStatus.value == VaultLockStatus.lockedByPassphrase;
  bool get isPassphraseLockEnabled =>
      _lockStatus.value != VaultLockStatus.unlockedAuto;

  void _handleDoseAddedForInventory(DoseRecord dose) {
    if (!prefs.inventoryAutoDeduct) return;
    final drug = engine.getDrug(dose.drugId);
    final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
    final unit = dose.inputUnit ?? drug?.doseUnit ?? 'mg';
    final displayAmt = mgToDoseUnit(
      dose.doseAmount,
      unit,
      densityGPerMl: density,
      weightKg: engine.weight,
    );
    final res = inventory.deductForDose(
      drugId: dose.drugId,
      doseAmountMg: dose.doseAmount,
      displayAmount: displayAmt,
      displayUnit: unit,
    );
    if (res != null && res.triggeredLowStock) {
      final name = resolveDisplayDrugName(
        res.item.drugId,
        res.item.drugName,
        engine.allDrugs,
        locale.locale,
      );
      toast.show(
        messages.onboardingInventory.inventoryLowStockToast(
          name,
          '${formatDoseAmount(res.remainingQuantity)} ${res.item.unit}',
        ),
        tone: VlToastTone.warning,
      );
    }
  }

  void _handlePersistenceError(String operation, Object error) {
    if (_disposed) return;
    appLog('Persistence error in $operation: $error');
    final now = DateTime.now();
    if (_lastPersistErrorToastAt != null &&
        now.difference(_lastPersistErrorToastAt!) < const Duration(seconds: 6)) {
      return;
    }
    _lastPersistErrorToastAt = now;
    toast.show(
      messages.workflow.persistFailedToast,
      tone: VlToastTone.error,
      duration: const Duration(seconds: 5),
    );
  }

  /// Removes a dose and surfaces an Undo toast for 5 seconds.
  Future<void> deleteDoseWithUndo(String doseId) async {
    await engine.removeDose(doseId);
    final pending = engine.pendingUndo;
    if (pending == null || pending.kind != EngineUndoKind.dose) return;
    final wf = messages.workflow;
    toast.show(
      wf.doseDeletedUndo(pending.label),
      tone: VlToastTone.info,
      duration: EngineStore.undoWindow,
      actionLabel: wf.undoAction,
      onAction: () => unawaited(undoLastDeletion()),
    );
  }

  /// Removes a lab result and surfaces an Undo toast for 5 seconds.
  Future<void> deleteLabResultWithUndo(String id) async {
    await engine.removeLabResult(id);
    final pending = engine.pendingUndo;
    if (pending == null || pending.kind != EngineUndoKind.labResult) return;
    final wf = messages.workflow;
    toast.show(
      wf.labDeletedUndo(pending.label),
      tone: VlToastTone.info,
      duration: EngineStore.undoWindow,
      actionLabel: wf.undoAction,
      onAction: () => unawaited(undoLastDeletion()),
    );
  }

  /// Deletes a medication plan and surfaces an Undo toast for 5 seconds.
  Future<void> deletePlanWithUndo(String planId) async {
    await engine.deletePlan(planId);
    final pending = engine.pendingUndo;
    if (pending == null || pending.kind != EngineUndoKind.plan) return;
    final wf = messages.workflow;
    toast.show(
      wf.planDeletedUndo(pending.label),
      tone: VlToastTone.info,
      duration: EngineStore.undoWindow,
      actionLabel: wf.undoAction,
      onAction: () => unawaited(undoLastDeletion()),
    );
  }

  /// Deletes a feeling entry and surfaces an Undo toast for 5 seconds.
  Future<void> deleteFeelingWithUndo(String id) async {
    await feelings.deleteFeeling(id);
    if (!feelings.canUndoDelete) return;
    final wf = messages.workflow;
    toast.show(
      wf.feelingDeletedUndo,
      tone: VlToastTone.info,
      duration: FeelingsStore.undoWindow,
      actionLabel: wf.undoAction,
      onAction: () => unawaited(undoLastDeletion()),
    );
  }

  /// Restores whichever core record or feeling was deleted most recently.
  Future<bool> undoLastDeletion() async {
    final enginePending = engine.pendingUndo;
    final feelingAt = feelings.pendingUndoAt;
    if (enginePending == null && feelingAt == null) return false;
    final wf = messages.workflow;
    final preferFeeling =
        feelingAt != null &&
        (enginePending == null || feelingAt.isAfter(enginePending.deletedAt));
    if (preferFeeling) {
      final restored = await feelings.undoLastDelete();
      if (restored != null) {
        toast.show(
          wf.restoredToast(messages.feelings.sectionTitle),
          tone: VlToastTone.success,
        );
        return true;
      }
      return false;
    }
    final restored = await engine.undoLastDelete();
    if (restored != null) {
      toast.show(wf.restoredToast(restored.label), tone: VlToastTone.success);
      return true;
    }
    return false;
  }

  int _ddiCacheRevision = -1;
  Set<JournalGroup>? _ddiCacheGroups;
  Set<String> _cachedVisibleDdiClassIds = const {};
  List<DdiClassInfo>? _cachedVisibleDdiClasses;
  List<DdiInteraction>? _cachedVisibleDdiInteractions;

  TvpMessages get messages => getTvpMessages(locale.locale);

  Future<void> syncScheduledReminders() async {
    final handler = onSyncReminders;
    if (handler != null) {
      await handler();
    }
  }

  bool isDrugVisible(DrugRecord drug) {
    if (drug.source != DrugSource.journal) return true;
    final group = drug.journalGroup;
    return group != null && prefs.isJournalGroupEnabled(group);
  }

  void _ensureDdiCache() {
    final rev = engine.revision;
    final groups = prefs.enabledJournalGroups;
    if (_ddiCacheRevision == rev &&
        _ddiCacheGroups != null &&
        _ddiCacheGroups!.length == groups.length &&
        _ddiCacheGroups!.containsAll(groups)) {
      return;
    }
    _ddiCacheRevision = rev;
    _ddiCacheGroups = Set<JournalGroup>.of(groups);
    _cachedVisibleDdiClassIds = {
      for (final drug in engine.allDrugs)
        if (isDrugVisible(drug) &&
            drug.ddiClass != null &&
            drug.ddiClass!.isNotEmpty)
          drug.ddiClass!,
    };
    _cachedVisibleDdiClasses = null;
    _cachedVisibleDdiInteractions = null;
  }

  Set<String> get visibleDdiClassIds {
    _ensureDdiCache();
    return _cachedVisibleDdiClassIds;
  }

  List<DdiClassInfo> get visibleDdiClasses {
    _ensureDdiCache();
    return _cachedVisibleDdiClasses ??= [
      for (final info in engine.ddiConfig.classes)
        if (_cachedVisibleDdiClassIds.contains(info.id)) info,
    ];
  }

  List<DdiInteraction> get visibleDdiInteractions {
    _ensureDdiCache();
    return _cachedVisibleDdiInteractions ??= [
      for (final item in engine.ddiConfig.interactions)
        if (_cachedVisibleDdiClassIds.contains(item.a) &&
            _cachedVisibleDdiClassIds.contains(item.b))
          item,
    ];
  }

  List<ActiveDdiWarning> filterVisibleDdiWarnings(
    Iterable<ActiveDdiWarning> warnings,
  ) {
    final ids = visibleDdiClassIds;
    return [
      for (final warning in warnings)
        if (warning.involvedClasses.every(ids.contains)) warning,
    ];
  }

  ValenceDatabase _openDatabaseForKey(String hexKey) {
    final factory = _databaseFactory;
    if (factory != null) {
      return factory(hexKey);
    }
    if (_initUseInMemoryDatabase) {
      return ValenceDatabase.inMemory(hexKey: hexKey);
    }
    return ValenceDatabase.open(hexKey);
  }

  Future<void> _hydrateWithDatabase(ValenceDatabase db) async {
    await LegacyPrefsMigration.migrateIfNeeded(db, _sharedPrefs);
    _activeCipherName = await db.readActiveCipherName();
    PlatformBridge.instance.attachDatabase(db);

    await prefs.init(null, db);
    unawaited(keyService.setNativePrivacyBlurEnabled(prefs.blurInBackground));
    final enabledJournalGroups = prefs.enabledJournalGroups;
    final immediateJournalGroups = <JournalGroup>{
      if (enabledJournalGroups.contains(JournalGroup.common))
        JournalGroup.common,
    };
    _deferredJournalGroups = enabledJournalGroups.difference(
      immediateJournalGroups,
    );
    await Future.wait([
      colors.init(null, db),
      workbench.init(null, db),
      feelings.init(null, db),
      inventory.init(null, db),
      engine.init(
        database: db,
        presetDrugs: _initPresetDrugs,
        ddiConfigJson: _initDdiConfigJson,
        loadBundledAssets: _initLoadBundledAssets,
        journalGroups: immediateJournalGroups,
      ),
    ]);
  }

  Future<void> init({
    SharedPreferences? sharedPrefs,
    ValenceDatabase? database,
    ValenceDatabase Function(String hexKey)? databaseFactory,
    List<dynamic>? presetDrugs,
    Map<String, dynamic>? ddiConfigJson,
    bool loadBundledAssets = true,
    bool? useInMemoryDatabase,
  }) async {
    _sharedPrefs = sharedPrefs ?? await SharedPreferences.getInstance();
    _databaseFactory = databaseFactory;
    _initPresetDrugs = presetDrugs;
    _initDdiConfigJson = ddiConfigJson;
    _initLoadBundledAssets = loadBundledAssets;
    _initUseInMemoryDatabase = useInMemoryDatabase ?? isRunningInFlutterTest;

    theme.onFetchSystemAccent = SystemAccentBridge.getSystemAccentColor;
    _restoreTheme();
    _restoreLocale();
    _attachPersistenceListeners();

    if (database != null) {
      _database = database;
      _ownsDatabase = false;
      final boot = await keyService.inspectOrAcquireAutoKey();
      _activeHexKey = boot.hexKey;
      _lockStatus.value = boot.hasPassphraseLock
          ? VaultLockStatus.unlockedWithPassphrase
          : VaultLockStatus.unlockedAuto;
      await _hydrateWithDatabase(database);
      return;
    }

    final boot = await keyService.inspectOrAcquireAutoKey();
    if (boot.isLocked) {
      _activeHexKey = null;
      _activeCipherName = null;
      _lockStatus.value = VaultLockStatus.lockedByPassphrase;
      return;
    }

    final hexKey = boot.hexKey!;
    final db = _openDatabaseForKey(hexKey);
    _database = db;
    _ownsDatabase = true;
    _activeHexKey = hexKey;
    _lockStatus.value = VaultLockStatus.unlockedAuto;
    await _hydrateWithDatabase(db);
  }

  /// Unlocks a passphrase-protected vault, opens the encrypted Drift database,
  /// and hydrates all stores. Returns `false` if [passphrase] is incorrect.
  Future<bool> unlockVault(String passphrase) async {
    final hexKey = await keyService.unlockWithPassphrase(passphrase);
    if (hexKey == null) return false;

    final db = _openDatabaseForKey(hexKey);
    try {
      _database = db;
      _ownsDatabase = true;
      _activeHexKey = hexKey;
      await _hydrateWithDatabase(db);
      _lockStatus.value = VaultLockStatus.unlockedWithPassphrase;
      unawaited(initializePlatformServices());
      unawaited(syncScheduledReminders());
      if (engine.hasUnresolvedDoseDrugs) {
        unawaited(preloadDeferredJournalData());
      }
      return true;
    } on Object catch (e) {
      appLog('ValenceAppController.unlockVault failed: $e');
      _database = null;
      _ownsDatabase = false;
      _activeHexKey = null;
      _activeCipherName = null;
      await db.close();
      return false;
    }
  }

  /// Enables App Passphrase Lock by wrapping the active DEK under [newPassphrase]
  /// and removing the unwrapped key from OS secure storage.
  Future<void> enablePassphraseLock(String newPassphrase) async {
    final hexKey = _activeHexKey;
    if (hexKey == null) {
      throw StateError('Cannot enable passphrase lock while vault is locked');
    }
    await keyService.enablePassphraseLock(
      activeHexKey: hexKey,
      newPassphrase: newPassphrase,
    );
    _lockStatus.value = VaultLockStatus.unlockedWithPassphrase;
  }

  /// Changes the existing App Passphrase Lock passphrase.
  Future<bool> changePassphrase({
    required String currentPassphrase,
    required String newPassphrase,
  }) {
    return keyService.changePassphrase(
      currentPassphrase: currentPassphrase,
      newPassphrase: newPassphrase,
    );
  }

  /// Disables App Passphrase Lock after verifying [currentPassphrase],
  /// restoring transparent OS-keystore automatic unlock.
  Future<bool> disablePassphraseLock(String currentPassphrase) async {
    final ok = await keyService.disablePassphraseLock(
      currentPassphrase: currentPassphrase,
    );
    if (ok) {
      _lockStatus.value = VaultLockStatus.unlockedAuto;
    }
    return ok;
  }

  /// Immediately flushes pending writes, closes the encrypted database, clears
  /// sensitive records from RAM, and transitions to the lock screen.
  Future<void> lockVaultNow() async {
    if (!isPassphraseLockEnabled || isVaultLocked) return;
    await engine.flush();
    await feelings.flush();
    await workbench.flush();
    _resetStoresForLock();
    if (_ownsDatabase && _database != null) {
      await _database!.close();
    }
    _database = null;
    _ownsDatabase = false;
    _activeHexKey = null;
    _activeCipherName = null;
    _lockStatus.value = VaultLockStatus.lockedByPassphrase;
  }

  /// Destructively erases an unrecoverable locked vault (when user forgets
  /// their passphrase) and initializes a fresh empty encrypted database.
  Future<void> resetLockedVaultAndWipeData() async {
    if (_ownsDatabase && _database != null) {
      await _database!.close();
    }
    _database = null;
    _ownsDatabase = false;
    _activeHexKey = null;
    _activeCipherName = null;
    _resetStoresForLock();

    if (!_initUseInMemoryDatabase && _databaseFactory == null) {
      await deleteEncryptedDatabaseFiles();
    }
    await keyService.resetAllKeys();
    final sp = _sharedPrefs;
    if (sp != null) {
      for (final key in LegacyPrefsMigration.allLegacyPlaintextKeys) {
        await sp.remove(key);
      }
    }

    final boot = await keyService.inspectOrAcquireAutoKey();
    final hexKey = boot.hexKey!;
    final db = _openDatabaseForKey(hexKey);
    _database = db;
    _ownsDatabase = true;
    _activeHexKey = hexKey;
    await _hydrateWithDatabase(db);
    _lockStatus.value = VaultLockStatus.unlockedAuto;
    unawaited(initializePlatformServices());
  }

  void _resetStoresForLock() {
    PlatformBridge.instance.attachDatabase(null);
    engine.resetForLock();
    feelings.resetForLock();
    inventory.resetForLock();
    colors.resetForLock();
    prefs.resetForLock();
    workbench.resetForLock();
    _ddiCacheRevision = -1;
    _ddiCacheGroups = null;
  }

  Map<String, dynamic>? _buildExtraBackupSections() {
    final extra = <String, dynamic>{};
    if (feelings.entries.isNotEmpty) extra['feelings'] = feelings.exportJsonList();
    if (inventory.items.isNotEmpty) {
      extra['inventory'] = inventory.exportJsonList();
    }
    return extra.isEmpty ? null : extra;
  }

  /// Exports a v2-compatible backup envelope bundling core medication data and
  /// modular feature slices (such as `feelings`, `inventory`) without breaking v2 schema.
  String exportFullBackupJson() => engine.exportAllDataJson(
    extraSections: _buildExtraBackupSections(),
  );

  /// Offloads full backup JSON encoding to a background isolate on native
  /// platforms to keep the UI smooth for large histories.
  Future<String> exportFullBackupJsonAsync() => engine.exportAllDataJsonAsync(
    extraSections: _buildExtraBackupSections(),
  );

  /// Imports a full backup envelope, validating `meta.version` and migrating
  /// core data before merging any modular slices such as `feelings` & `inventory`.
  Future<BackupImportReport> importFullBackupJson(String jsonStr) async {
    final decoded = await decodeJsonOffMain(jsonStr);
    if (decoded is! Map) {
      throw const FormatException('Invalid JSON backup format');
    }
    final map = Map<String, dynamic>.from(decoded);
    final report = await engine.importDecodedBackupMap(map);
    try {
      final external = EnginePersistence.extractExternalBackupSections(map);
      final rawFeelings = external['feelings'];
      if (rawFeelings is List) {
        await feelings.importJsonList(rawFeelings);
      }
      final rawInventory = external['inventory'];
      if (rawInventory is List) {
        await inventory.importJsonList(rawInventory);
      }
    } on Object catch (e) {
      appLog('ValenceAppController.importFullBackupJson extras failed: $e');
    }
    return report;
  }

  /// Platform channels and system accent are not required for the first frame;
  /// run them after the shell is visible so their latency cannot hold startup.
  Future<void> initializePlatformServices() async {
    if (isVaultLocked) return;
    await PlatformBridge.instance.init(database: _database);
    if (PlatformBridge.instance.supportsTrayResidency) {
      await PlatformBridge.instance.setMinimizeToTray(prefs.minimizeToTray);
    }
  }

  Future<void> preloadDeferredJournalData() async {
    final groups = _deferredJournalGroups;
    if (groups.isEmpty) return;
    _deferredJournalGroups = const {};
    var loadedAny = false;
    for (final group in groups) {
      if (await engine.ensureJournalGroupLoaded(group)) loadedAny = true;
    }
    if (loadedAny) engine.finishDeferredJournalPreload();
  }

  Future<void> refreshSystemAccentColor() async {
    final hex = await SystemAccentBridge.getSystemAccentColor();
    if (hex != null) {
      theme.updateSystemAccentColor(hex);
    }
  }

  void _restoreTheme() {
    final raw = _sharedPrefs?.getString(themeStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      VlThemePreference? tp;
      final prefStr = m['themePreference']?.toString();
      for (final v in VlThemePreference.values) {
        if (v.name == prefStr) tp = v;
      }
      VlAccentScheme? accent;
      final accStr = m['accentScheme']?.toString();
      for (final v in VlAccentScheme.values) {
        if (v.name == accStr) accent = v;
      }
      MonetHarmonyMode? harmony;
      final harmStr = m['monetHarmony']?.toString();
      for (final v in MonetHarmonyMode.values) {
        if (v.name == harmStr) harmony = v;
      }
      VlSurfaceMode? surfaceMode;
      final surfaceStr = m['surfaceMode']?.toString();
      for (final v in VlSurfaceMode.values) {
        if (v.name == surfaceStr) surfaceMode = v;
      }
      theme.restore(
        themePreference: tp,
        accentScheme: accent,
        paletteId: m['paletteId']?.toString(),
        monetSeed: m['monetSeed']?.toString(),
        monetHarmony: harmony,
        monetFollowSystem: m['monetFollowSystem'] as bool?,
        surfaceMode: surfaceMode,
      );
    } on Object catch (e) {
      appLog('ValenceAppController._restoreTheme failed: $e');
    }
  }

  void _restoreLocale() {
    final raw = _sharedPrefs?.getString(localeStorageKey);
    if (raw == null || raw.isEmpty) return;
    for (final v in VlLocalePreference.values) {
      if (v.name == raw) {
        locale.setLocale(v);
        break;
      }
    }
  }

  void _attachPersistenceListeners() {
    if (_listenersAttached) return;
    _listenersAttached = true;

    theme.addListener(() {
      final p = _sharedPrefs;
      if (p == null) return;
      unawaited(
        p.setString(
          themeStorageKey,
          jsonEncode({
            'themePreference': theme.themePreference.name,
            'accentScheme': theme.accentScheme.name,
            'paletteId': theme.paletteId,
            'monetSeed': theme.monetSeed,
            'monetHarmony': theme.monetHarmony.name,
            'monetFollowSystem': theme.monetFollowSystem,
            'surfaceMode': theme.surfaceMode.name,
          }),
        ),
      );
    });

    locale.addListener(() {
      final p = _sharedPrefs;
      if (p == null) return;
      unawaited(p.setString(localeStorageKey, locale.preference.name));
    });

    prefs.addListener(() {
      unawaited(keyService.setNativePrivacyBlurEnabled(prefs.blurInBackground));
    });
  }

  void dispose() {
    _disposed = true;
    engine.onPersistenceError = null;
    feelings.onPersistenceError = null;
    _activeHexKey = null;
    if (_ownsDatabase && _database != null) {
      unawaited(_database!.close());
      _database = null;
      _ownsDatabase = false;
    }
    _lockStatus.dispose();
    theme.dispose();
    locale.dispose();
    toast.dispose();
    prefs.dispose();
    colors.dispose();
    feelings.dispose();
    inventory.dispose();
    engine.dispose();
    workbench.dispose();
  }
}

class ValenceScope extends InheritedWidget {
  const ValenceScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final ValenceAppController controller;

  static ValenceAppController of(BuildContext context) {
    final found = context.dependOnInheritedWidgetOfExactType<ValenceScope>();
    assert(found != null, 'ValenceScope not found in widget tree');
    return found!.controller;
  }

  @override
  bool updateShouldNotify(ValenceScope oldWidget) =>
      controller != oldWidget.controller;
}
