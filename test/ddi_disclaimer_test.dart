import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';

import 'support/drug_data_test_loader.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';

Future<ValenceAppController> _bootWithAssets({
  required bool disclaimerAccepted,
  bool showJournal = false,
}) async {
  SharedPreferences.setMockInitialValues({
    if (disclaimerAccepted || showJournal)
      'valence-app-preferences-v1': jsonEncode({
        'disclaimerAccepted': disclaimerAccepted,
        if (disclaimerAccepted) 'onboardingCompletedVersion': 1,
        'journalDisclaimerAccepted': showJournal,
        'showJournalDrugs': showJournal,
      }),
  });
  List<dynamic> loadList(String path) {
    final j = jsonDecode(File(path).readAsStringSync());
    return j is List ? j : j['drugs'] as List;
  }

  final ddiJson = loadBundledDdiConfigJsonSync();
  final c = ValenceAppController();
  await c.init(
    presetDrugs: [
      ...loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
      ...loadList('test/fixtures/journalDrugs.json'),
    ],
    ddiConfigJson: ddiJson,
    loadBundledAssets: false,
  );
  c.locale.setLocale(VlLocalePreference.zhCN);
  return c;
}

void main() {
  testWidgets(
    'shows mandatory first-launch disclaimer, allows Settings re-view, and gates Journal toggle with second disclaimer',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);

      final c = await t.runAsync(
        () => _bootWithAssets(disclaimerAccepted: false),
      );
      await t.pumpWidget(ValenceRootApp(controller: c!));
      await t.pumpAndSettle();

      // First-launch general disclaimer appears full-screen and blocks backdrop dismiss.
      expect(find.byKey(const ValueKey('valence-onboarding-flow')), findsOneWidget);
      expect(find.text('使用前免责声明'), findsOneWidget);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(find.text('使用前免责声明'), findsOneWidget);

      await t.tap(find.text('我已阅读并同意'));
      await t.pumpAndSettle();
      expect(c.prefs.disclaimerAccepted, isTrue);

      // Walk through Theme -> Focus -> Features -> Libraries -> Finish.
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-finish-btn')));
      await t.pumpAndSettle();
      expect(c.prefs.needsOnboarding, isFalse);

      // Navigate to Settings -> toggle prescription library ON -> per-library disclaimer appears.
      c.workbench.setActivitySection(ActivitySection.settings);
      await t.pumpAndSettle();

      // Fresh install starts with psychoactive libraries off until explicitly accepted.
      expect(c.prefs.isJournalGroupEnabled(JournalGroup.prescription), isFalse);
      await t.ensureVisible(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();
      await t.tap(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();
      expect(find.text('一般处方精神类药物'), findsWidgets);

      // Cancel keeps the prescription category disabled.
      await t.tap(find.text('取消'));
      await t.pumpAndSettle();
      expect(c.prefs.isJournalGroupEnabled(JournalGroup.prescription), isFalse);

      // Confirm enables the prescription category.
      await t.ensureVisible(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();
      await t.tap(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();
      await t.tap(find.text('我理解并继续'));
      await t.pumpAndSettle();
      expect(c.prefs.isJournalGroupEnabled(JournalGroup.prescription), isTrue);
      expect(c.prefs.showJournalDrugs, isTrue);
      expect(c.prefs.journalDisclaimerAccepted, isTrue);

      // Scroll down to Disclaimers & Safety section and verify both re-view entries work.
      await t.ensureVisible(find.text('查看应用免责声明'));
      await t.pumpAndSettle();
      await t.tap(find.text('查看应用免责声明'));
      await t.pumpAndSettle();
      expect(find.text('使用前免责声明'), findsOneWidget);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();

      await t.ensureVisible(find.text('查看精神活性物质扩展风险提示'));
      await t.pumpAndSettle();
      await t.tap(find.text('查看精神活性物质扩展风险提示'));
      await t.pumpAndSettle();
      expect(find.text('启用精神活性物质数据库（Journal）声明'), findsOneWidget);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'DDI flow warns during dose entry, persists alert on home while active, and opens emergency hotlines sheet',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);

      final c = await t.runAsync(
        () => _bootWithAssets(disclaimerAccepted: true, showJournal: true),
      );
      final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
      await t.runAsync(() async {
        await c!.engine.addDose(
          DoseRecord(
            doseId: generateUuid(),
            drugId: 'journal_dextromethorphan',
            doseAmount: 150,
            timestamp: nowH - 1.0,
            route: 'oral',
            inputUnit: 'mg',
          ),
        );
      });

      await t.pumpWidget(ValenceRootApp(controller: c!));
      await t.pumpAndSettle();

      // Open Add Dose and select MDMA (conflicts with active DXM).
      c.workbench.openAddDoseTab(
        presetDrugId: 'journal_mdma',
        locale: VlLocale.zhCN,
      );
      await t.pumpAndSettle();

      // DoseFormView shows conflict warning + clickable medical help prompt.
      expect(find.textContaining('右美沙芬'), findsWidgets);
      expect(find.text('如有不适，建议立即就医'), findsWidgets);

      final amountField = find.descendant(
        of: find.byType(DoseFormView),
        matching: find.byType(EditableText),
      );
      await t.enterText(amountField.last, '100');
      await t.pumpAndSettle();

      await t.tap(find.text(c.messages.doseForm.saveAndViewBtn));
      await t.pumpAndSettle();

      // High-risk confirmation dialog appears; confirm saving.
      expect(find.text('高风险药物联用警告'), findsOneWidget);
      await t.tap(find.text('了解风险，仍要记录'));
      await t.pumpAndSettle();

      expect(c.engine.activeDdiWarnings, isNotEmpty);

      // Home screen (CurveWorkspace) displays persistent warning and medical help prompt.
      expect(
        find.descendant(
          of: find.byType(CurveWorkspace),
          matching: find.textContaining('当前在效联用警告'),
        ),
        findsOneWidget,
      );
      final homePrompt = find.descendant(
        of: find.byType(CurveWorkspace),
        matching: find.text('如有不适，建议立即就医'),
      );
      expect(homePrompt, findsOneWidget);

      // Tapping medical help prompt opens Emergency & Mental Health Hotlines sheet.
      await t.tap(homePrompt);
      await t.pumpAndSettle();

      expect(find.text('紧急医疗与心理援助热线'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('12356'), findsOneWidget);
      expect(find.text('1925'), findsOneWidget);
      expect(find.text('988'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile (390x844) disclaimer dialogs and emergency hotlines sheet render cleanly without overflow',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);

      final c = await t.runAsync(
        () => _bootWithAssets(disclaimerAccepted: false),
      );
      c!.locale.setLocale(VlLocalePreference.en);
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // First-launch full-screen disclaimer & onboarding fits 390px cleanly in English.
      expect(find.text('Disclaimer Before Use'), findsOneWidget);
      await t.tap(find.text('I Have Read and Agree'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('onboarding-finish-btn')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      // Open mobile Settings push page -> toggle Journal ON -> second disclaimer wraps cleanly.
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();

      await t.ensureVisible(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();
      await t.tap(find.byType(VlSwitch).at(1));
      await t.pumpAndSettle();

      expect(find.text('Prescription psychiatric medicines'), findsWidgets);
      expect(t.takeException(), isNull);

      await t.tap(find.text('I understand and continue'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
