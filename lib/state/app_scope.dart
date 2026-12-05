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
import 'substance_colors_store.dart';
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
    WorkbenchStore? workbench,
  }) : theme = theme ?? VlThemeController(),
       locale = locale ?? VlLocaleController(),
       toast = toast ?? VlToastController(),
       prefs = prefs ?? AppPreferencesStore(),
       colors = colors ?? SubstanceColorsStore(),
       engine = engine ?? EngineStore(),
       workbench = workbench ?? WorkbenchStore() {
    this.feelings = feelings ?? FeelingsStore(engine: this.engine);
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
  final WorkbenchStore workbench;

  SharedPreferences? _sharedPrefs;
  bool _listenersAttached = false;
  Set<JournalGroup> _deferredJournalGroups = const {};
  Future<void> Function()? onSyncReminders;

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
      engine.init(
        prefs: _sharedPrefs,
        presetDrugs: presetDrugs,
        ddiConfigJson: ddiConfigJson,
        loadBundledAssets: loadBundledAssets,
        journalGroups: immediateJournalGroups,
      ),
    ]);
  }

  /// Exports a v2-compatible backup envelope bundling core medication data and
  /// modular feature slices (such as `feelings`) without breaking v2 schema.
  String exportFullBackupJson() => engine.exportAllDataJson(
    extraSections: feelings.isEmpty
        ? null
        : {'feelings': feelings.exportJsonList()},
  );

  /// Imports a full backup envelope, validating `meta.version` and migrating
  /// core data before merging any modular slices such as `feelings`.
  Future<BackupImportReport> importFullBackupJson(String jsonStr) async {
    final report = await engine.importAllDataJson(jsonStr);
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) {
        final external = EnginePersistence.extractExternalBackupSections(
          Map<String, dynamic>.from(decoded),
        );
        final rawFeelings = external['feelings'];
        if (rawFeelings is List) {
          await feelings.importJsonList(rawFeelings);
        }
      }
    } catch (_) {}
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
    } catch (_) {}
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
