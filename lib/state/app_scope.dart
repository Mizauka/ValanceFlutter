import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import '../i18n/i18n.dart';
import '../services/platform_bridge.dart';
import '../services/system_accent_bridge.dart';
import 'app_preferences_store.dart';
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
    WorkbenchStore? workbench,
  })  : theme = theme ?? VlThemeController(),
        locale = locale ?? VlLocaleController(),
        toast = toast ?? VlToastController(),
        prefs = prefs ?? AppPreferencesStore(),
        colors = colors ?? SubstanceColorsStore(),
        engine = engine ?? EngineStore(),
        workbench = workbench ?? WorkbenchStore();

  static const String themeStorageKey = 'valence-theme-v1';
  static const String localeStorageKey = 'valence-locale-v1';

  final VlThemeController theme;
  final VlLocaleController locale;
  final VlToastController toast;
  final AppPreferencesStore prefs;
  final SubstanceColorsStore colors;
  final EngineStore engine;
  final WorkbenchStore workbench;

  SharedPreferences? _sharedPrefs;
  bool _listenersAttached = false;

  TvpMessages get messages => getTvpMessages(locale.locale);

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

    await Future.wait([
      prefs.init(_sharedPrefs),
      colors.init(_sharedPrefs),
      workbench.init(_sharedPrefs),
      PlatformBridge.instance.init(),
      refreshSystemAccentColor(),
      engine.init(
        prefs: _sharedPrefs,
        presetDrugs: presetDrugs,
        ddiConfigJson: ddiConfigJson,
        loadBundledAssets: loadBundledAssets,
      ),
    ]);
    if (PlatformBridge.instance.supportsTrayResidency) {
      unawaited(PlatformBridge.instance.setMinimizeToTray(prefs.minimizeToTray));
    }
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
      theme.restore(
        themePreference: tp,
        accentScheme: accent,
        paletteId: m['paletteId']?.toString(),
        monetSeed: m['monetSeed']?.toString(),
        monetHarmony: harmony,
        monetFollowSystem: m['monetFollowSystem'] as bool?,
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
