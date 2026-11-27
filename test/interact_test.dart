import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';

void main() {
  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('interact $size', (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      List l(String f) {
        final j = jsonDecode(File('assets/data/$f').readAsStringSync());
        return j is List ? j : j['drugs'] as List;
      }
      final c = ValenceAppController();
      await t.runAsync(() => c.init(
          presetDrugs: [...l('hrtDrugs.json'), ...l('journalDrugs.json')],
          loadBundledAssets: false));
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pump(const Duration(milliseconds: 400));
      final wb = c.workbench;
      final loc = c.locale.locale;
      Future<void> step(String n, void Function() f) async {
        f();
        await t.pump(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 400));
        debugPrint('step: $n -> ${t.takeException()}');
      }
      if (size.width > 700) {
        for (final s in ActivitySection.values) {
          await step('section ${s.name}', () => wb.setActivitySection(s));
        }
        await step('addDose', () => wb.openAddDoseTab(locale: loc));
        await step('plan', () => wb.startNewPlan(loc));
        await step('lab', () => wb.openLabSheet(locale: loc));
        await step('credits', () => wb.openCreditsTab(loc));
        await step('help', () => wb.openHelpTab(loc));
        await step('curve', wb.openCurveTab);
      } else {
        for (final m in MobileTab.values) {
          await step('tab ${m.name}', () => wb.setMobileTab(m));
        }
        await step('dock half', () => wb.setMobileDockDetent(VlDockDetent.half));
        await step('drawer', () => wb.setMobileDrawerOpen(true));
        await step('plan sheet', () => wb.startNewPlan(loc));
        await step('credits sheet', () => wb.openCreditsTab(loc));
      }
      expect(tester(t), isNull);
    });
  }
}
Object? tester(WidgetTester t) => t.takeException();


