@Tags(['golden'])
library;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/panels/settings_panel.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

Future<ValenceAppController> _seed(
    VlThemePreference theme, double width, {bool empty = false}) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
  });
  final hrt = jsonDecode(File('assets/data/hrtDrugs.json').readAsStringSync());
  final jr = jsonDecode(File('test/fixtures/journalDrugs.json').readAsStringSync());
  List<dynamic> list(dynamic j) => j is List ? j : (j['drugs'] as List);
  final c = ValenceAppController();
  await c.init(presetDrugs: [...list(hrt), ...list(jr)], loadBundledAssets: false);
  c.theme.setThemePreference(theme);
  c.locale.setLocale(VlLocalePreference.zhTW);
  c.colors.setSubstanceColor('E2', '#565CC2');
  c.colors.setSubstanceColor('journal_dextromethorphan', '#C3B450');
  c.colors.setSubstanceColor('journal_oxazepam', '#63C594');
  c.prefs.setShowJournalDrugs(true);
  c.prefs.setHrtTargetMode(HrtTargetMode.feminizing);
  await c.engine.setCalibrationModel(CalibrationModelType.ouKalman);
  c.workbench.updateViewportWidth(width);
  final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
  DrugRecord? find(String s) {
    for (final d in c.engine.allDrugs) {
      if (d.drugId == s || d.name.toLowerCase().contains(s)) return d;
    }
    return null;
  }

  Future<void> dose(DrugRecord? d, double mg, double ago) async {
    if (d == null) return;
    await c.engine.addDose(DoseRecord(
      doseId: generateUuid(),
      drugId: d.drugId,
      doseAmount: mg,
      timestamp: nowH - ago,
      route: d.routes.first.route,
      inputUnit: 'mg',
    ));
  }

  if (!empty) {
    await dose(find('hrt_ev'), 5, 198);
    await dose(find('hrt_ev'), 5, 30);
    await dose(find('dextromethorphan'), 400, 2.5);
    await dose(find('oxazepam'), 15, 1.5);
    await c.engine.addLabResult(LabResult(
        id: 'lab1', timeH: nowH - 18, concValue: 215, unit: 'pg/mL', groupId: 'E2'));
  }
  return c;
}

void main() {
  setUpAll(() async {
    await _font('Roboto', r'C:\Windows\Fonts\msyh.ttc');
    await _font('Microsoft YaHei UI', r'C:\Windows\Fonts\msyh.ttc');
    await _font('Segoe UI', r'C:\Windows\Fonts\segoeui.ttf');
  });

  Future<void> shot(WidgetTester t, String name, double w, double h,
      {VlThemePreference theme = VlThemePreference.light,
      bool empty = false,
      void Function(ValenceAppController)? setup,
      Future<void> Function(WidgetTester, ValenceAppController)? interact}) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = Size(w, h);
    addTearDown(t.view.reset);
    late ValenceAppController c;
    await t.runAsync(() async => c = await _seed(theme, w, empty: empty));
    setup?.call(c);
    await t.pumpWidget(ValenceRootApp(controller: c));
    await t.pump(const Duration(milliseconds: 400));
    if (interact != null) await interact(t, c);
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(ValenceRootApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('desktop light', (t) => shot(t, 'desktop_light_curves', 1440, 900));
  testWidgets('desktop empty', (t) => shot(t, 'desktop_light_empty', 1440, 900, empty: true));
  testWidgets('desktop dark',
      (t) => shot(t, 'desktop_dark_curves', 1440, 900, theme: VlThemePreference.dark));
  testWidgets('desktop colors', (t) => shot(t, 'desktop_light_colors', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.colors)));
  testWidgets('desktop help', (t) => shot(t, 'desktop_light_help', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.help)));
  testWidgets('desktop settings', (t) => shot(t, 'desktop_light_settings', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.settings)));
  testWidgets('desktop library', (t) => shot(t, 'desktop_light_library', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.library)));
  testWidgets('desktop plans', (t) => shot(t, 'desktop_light_plans', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.plans)));
  testWidgets('desktop credits', (t) => shot(t, 'desktop_light_credits', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.credits)));
  testWidgets('desktop settings bottom', (t) => shot(t, 'desktop_light_settings_bottom', 1440, 900,
      setup: (c) => c.workbench.setActivitySection(ActivitySection.settings),
      interact: (t, c) async {
        final scroll = find.descendant(
          of: find.byType(SettingsPanel),
          matching: find.byType(VlScrollArea),
        );
        await t.drag(scroll, const Offset(0, -620));
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('desktop add dose', (t) => shot(t, 'desktop_light_add_dose', 1440, 900,
      setup: (c) => c.workbench.openAddDoseTab(locale: c.locale.locale)));
  testWidgets('desktop dose form', (t) => shot(t, 'desktop_light_dose_form', 1440, 900,
      setup: (c) => c.workbench.openAddDoseTab(locale: c.locale.locale),
      interact: (t, c) async {
        final drug = find.descendant(
          of: find.byType(DoseFormView),
          matching: find.textContaining('雌二醇'),
        );
        await t.tap(drug.first);
        await t.pump(const Duration(milliseconds: 500));
      }));
  testWidgets('desktop plan editor', (t) => shot(t, 'desktop_light_plan_editor', 1440, 900,
      setup: (c) => c.workbench.startNewPlan(c.locale.locale)));
  testWidgets('desktop lab form', (t) => shot(t, 'desktop_light_lab_form', 1440, 900,
      interact: (t, c) async {
        await t.tap(find.text(c.messages.rightPanel.addBtn).last);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('desktop custom drug', (t) => shot(t, 'desktop_light_custom_drug', 1440, 900,
      setup: (c) => c.workbench.openCustomDrugTab(locale: c.locale.locale)));
  testWidgets('dual', (t) => shot(t, 'dual_light', 900, 760));
  testWidgets('mobile curves', (t) => shot(t, 'mobile_light_curves', 390, 844));
  testWidgets('mobile drawer dark', (t) => shot(t, 'mobile_dark_drawer', 390, 844,
      theme: VlThemePreference.dark, setup: (c) {
        c.workbench.setMobileDrawerSection(MobileDrawerSection.settings);
        c.workbench.setMobileDrawerOpen(true);
      }));
  testWidgets('mobile records', (t) => shot(t, 'mobile_light_records', 390, 844,
      setup: (c) => c.workbench.setMobileTab(MobileTab.records)));
  testWidgets('mobile calibration', (t) => shot(t, 'mobile_light_calibration', 390, 844,
      setup: (c) => c.workbench.setMobileTab(MobileTab.calibration)));
  testWidgets('mobile help', (t) => shot(t, 'mobile_light_help', 390, 844,
      setup: (c) => c.workbench.setMobileTab(MobileTab.help)));
  testWidgets('mobile drawer settings', (t) => shot(t, 'mobile_light_drawer', 390, 844,
      setup: (c) {
        c.workbench.setMobileDrawerSection(MobileDrawerSection.settings);
        c.workbench.setMobileDrawerOpen(true);
      }));
}

