import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../features/feelings/state/feelings_store.dart';
import '../i18n/i18n.dart';
import '../services/platform_bridge.dart';
import '../services/system_accent_bridge.dart';
import 'app_preferences_store.dart';
import 'engine_persistence.dart';
import 'engine_store.dart';
import 'inventory_store.dart';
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
  }) : theme = theme ?? ValenceThemeController(),
       locale = locale ?? VlLocaleController(),
       toast = toast ?? VlToastController(),
       prefs = prefs ?? AppPreferencesStore(),
       colors = colors ?? SubstanceColorsStore(),
       engine = engine ?? EngineStore(),
       inventory = inventory ?? InventoryStore(),
       workbench = workbench ?? WorkbenchStore() {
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

  SharedPreferences? _sharedPrefs;
  bool _listenersAttached = false;
  Set<JournalGroup> _deferredJournalGroups = const {};
  Future<void> Function()? onSyncReminders;
  DateTime? _lastPersistErrorToastAt;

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
    debugPrint('Persistence error in $operation: $error');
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
        if (ids.contains(warning.classA) && ids.contains(warning.classB))
          warning,
    ];
  }

  Future<void> init({
    SharedPreferences? sharedPrefs,
    List<dynamic>? presetDrugs,
    Map<String, dynamic>? ddiConfigJson,
    bool loadBundledAssets = true,
  }) async {
    _sharedPrefs = sharedPrefs ?? await SharedPreferences.getInstance();
    theme.onFetchSystemAccent = SystemAccentBridge.getSystemAccentColor;
    _restoreTheme();
    _restoreLocale();
    _attachPersistenceListeners();

    await prefs.init(_sharedPrefs);
    final enabledJournalGroups = prefs.enabledJournalGroups;
    final immediateJournalGroups = <JournalGroup>{
      if (enabledJournalGroups.contains(JournalGroup.common))
        JournalGroup.common,
    };
    _deferredJournalGroups = enabledJournalGroups.difference(
      immediateJournalGroups,
    );
    await Future.wait([
      colors.init(_sharedPrefs),
      workbench.init(_sharedPrefs),
      feelings.init(_sharedPrefs),
      inventory.init(_sharedPrefs),
      engine.init(
        prefs: _sharedPrefs,
        presetDrugs: presetDrugs,
        ddiConfigJson: ddiConfigJson,
        loadBundledAssets: loadBundledAssets,
        journalGroups: immediateJournalGroups,
      ),
    ]);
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
      debugPrint('ValenceAppController.importFullBackupJson extras failed: $e');
    }
    return report;
  }

  /// Platform channels and system accent are not required for the first frame;
  /// run them after the shell is visible so their latency cannot hold startup.
  Future<void> initializePlatformServices() async {
    await PlatformBridge.instance.init();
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
      debugPrint('ValenceAppController._restoreTheme failed: $e');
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
  }

  void dispose() {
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
