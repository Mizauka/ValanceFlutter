import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/reminder_service.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/curve/curve_card_builders.dart';

import '../support/drug_data_test_loader.dart';

void main() {
  group('Architecture, persistence, Undo, shortcuts & Semantics regressions', () {
    test(
      'WorkbenchStore geometry setters update ValueListenables without notifying coarse listeners',
      () {
        final wb = WorkbenchStore();
        addTearDown(wb.dispose);

        var coarseCount = 0;
        var leftCount = 0;
        var rightCount = 0;
        var dualCount = 0;
        wb.addListener(() => coarseCount++);
        wb.leftWidthListenable.addListener(() => leftCount++);
        wb.rightWidthListenable.addListener(() => rightCount++);
        wb.dualSideRatioListenable.addListener(() => dualCount++);

        wb.setLeftWidth(340);
        wb.setRightWidth(360);
        wb.setDualSideRatio(0.45);

        expect(coarseCount, 0);
        expect(leftCount, 1);
        expect(rightCount, 1);
        expect(dualCount, 1);
        expect(wb.leftWidth, 340);
        expect(wb.rightWidth, 360);
        expect(wb.dualSideRatio, 0.45);
      },
    );

    test(
      'ReminderService listens only to plansRevision and persists multiple due slots atomically',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);

        await ctrl.init(
          sharedPrefs: prefs,
          presetDrugs:
              decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>,
          loadBundledAssets: false,
        );

        var planRevChanges = 0;
        ctrl.engine.plansRevisionListenable.addListener(() => planRevChanges++);

        // Logging doses and changing weight must NOT bump plansRevision.
        await ctrl.engine.setWeight(65);
        await ctrl.engine.addDose(
          const DoseRecord(
            doseId: 'd-no-plan-bump',
            drugId: 'hrt_e2',
            doseAmount: 2.0,
            timestamp: 500000.0,
            route: 'oral',
          ),
        );
        expect(planRevChanges, 0);

        // Save a plan with two slots due within the same minute window.
        final now = DateTime(2026, 12, 5, 9, 10);
        const plan = Plan(
          id: 'plan-multi-slot',
          name: 'Morning Protocol',
          description: '',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
          drugId: 'hrt_e2',
          drugName: 'Estradiol',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: [1, 2, 3, 4, 5, 6, 7],
          reminderEnabled: true,
          slots: [
            PlanScheduleSlot(
              id: 's1',
              weekday: 6,
              time: '09:00',
              doseAmount: 2.0,
            ),
            PlanScheduleSlot(
              id: 's2',
              weekday: 6,
              time: '09:05',
              doseAmount: 1.0,
            ),
          ],
        );
        await ctrl.engine.savePlan(plan);
        expect(planRevChanges, 1);

        final service = ReminderService(ctrl);
        addTearDown(service.dispose);
        await service.checkDue(now: now);

        // Notified slots are stored in encrypted Drift DB, never plaintext SharedPreferences (§10.7).
        expect(prefs.getString('valence-notified-slots-v2'), isNull);
        final savedSlots = await ctrl.database!.loadNotifiedSlots(cutoffMs: 0);
        expect(savedSlots.keys, contains('plan-multi-slot:2026-12-05:s1:09:00'));
        expect(savedSlots.keys, contains('plan-multi-slot:2026-12-05:s2:09:05'));
      },
    );

    test(
      'exportFolderFiles includes plans.json and feelings.json and Undo restores dose/lab/plan/feeling',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);

        await ctrl.init(
          sharedPrefs: prefs,
          presetDrugs:
              decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>,
          loadBundledAssets: false,
        );

        await ctrl.engine.addDose(
          const DoseRecord(
            doseId: 'dose-undo-1',
            drugId: 'hrt_e2',
            doseAmount: 2.0,
            timestamp: 500000.0,
            route: 'oral',
          ),
        );
        await ctrl.engine.addLabResult(
          const LabResult(
            id: 'lab-undo-1',
            timeH: 500010.0,
            concValue: 120.0,
            unit: 'pg/mL',
            groupId: 'E2',
          ),
        );
        await ctrl.engine.savePlan(
          const Plan(
            id: 'plan-undo-1',
            name: 'Evening E2',
            description: '',
            createdAt: '2026-12-01T00:00:00Z',
            updatedAt: '2026-12-01T00:00:00Z',
            drugId: 'estradiol',
            drugName: 'Estradiol',
            route: 'oral',
            doseUnit: 'mg',
            weekdays: [1, 3, 5],
            slots: [
              PlanScheduleSlot(
                id: 's1',
                weekday: 1,
                time: '20:00',
                doseAmount: 2.0,
              ),
            ],
          ),
        );
        final feeling = await ctrl.feelings.addFeeling(
          valence: 0.5,
          arousal: 0.2,
          spread: 0.1,
          note: 'Steady day',
          timeH: 500005.0,
        );

        // Folder sync snapshot contains all 5 slices.
        final files = ctrl.engine.exportFolderFiles();
        expect(
          files.keys,
          containsAll([
            'custom_drugs.json',
            'doses.json',
            'user.json',
            'plans.json',
            'feelings.json',
          ]),
        );
        expect((jsonDecode(files['plans.json']!) as List).length, 1);
        expect((jsonDecode(files['feelings.json']!) as List).length, 1);

        // Undo dose deletion
        await ctrl.deleteDoseWithUndo('dose-undo-1');
        expect(ctrl.engine.doses, isEmpty);
        expect(ctrl.toast.current?.actionLabel, isNotNull);
        expect(await ctrl.undoLastDeletion(), isTrue);
        expect(ctrl.engine.doses.length, 1);

        // Undo lab deletion
        await ctrl.deleteLabResultWithUndo('lab-undo-1');
        expect(ctrl.engine.labResults, isEmpty);
        expect(await ctrl.undoLastDeletion(), isTrue);
        expect(ctrl.engine.labResults.length, 1);

        // Undo plan deletion
        await ctrl.deletePlanWithUndo('plan-undo-1');
        expect(ctrl.engine.plans, isEmpty);
        expect(await ctrl.undoLastDeletion(), isTrue);
        expect(ctrl.engine.plans.length, 1);

        // Undo feeling deletion
        await ctrl.deleteFeelingWithUndo(feeling.id);
        expect(ctrl.feelings.entries, isEmpty);
        expect(await ctrl.undoLastDeletion(), isTrue);
        expect(ctrl.feelings.entries.length, 1);
      },
    );

    testWidgets(
      'Desktop shortcuts (Ctrl+N, Ctrl+Tab, Ctrl+W, Ctrl+K, Ctrl+Z) and PK chart Semantics work cleanly',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);

        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs:
                decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>,
            loadBundledAssets: false,
          );
          final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dose-sem-1',
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: nowH - 2.0,
              route: 'oral',
            ),
          );
        });

        final semanticsHandle = tester.ensureSemantics();
        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // Verify PK chart has descriptive Semantics label.
        expect(
          find.bySemanticsLabel(RegExp(r'血药浓度曲线|Plasma concentration chart')),
          findsWidgets,
        );
        semanticsHandle.dispose();

        // Ctrl+N opens Add Dose tab.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.addDose);

        // Ctrl+Tab cycles back to Curve tab.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.curve);

        // Ctrl+Tab cycles back to Add Dose tab, then Ctrl+W closes it.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.addDose);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.curve);
        expect(ctrl.workbench.openTabs.length, 1);

        // Ctrl+K opens Command Palette and searches Estradiol.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('command-palette-input')), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('command-palette-input')),
          'estradiol',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('cmd-drug-hrt_e2')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('cmd-drug-log-hrt_e2')));
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.addDose);
        // DoseFormView consumes addDosePresetDrugId immediately and pre-selects Estradiol.
        expect(find.textContaining(RegExp(r'雌二醇|Estradiol')), findsWidgets);

        // Close Add Dose tab so no EditableText is focused, delete dose, and Ctrl+Z restores it.
        ctrl.workbench.closeActiveTab();
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();

        await tester.runAsync(() => ctrl.deleteDoseWithUndo('dose-sem-1'));
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses, isEmpty);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses.length, 1);
      },
    );

    testWidgets(
      'Cleared month-old Alprazolam/DXM decay to 0, hide from Home Subjective/PK cards outside All window, and never blow up Y-axis via ng/dL',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final hrt =
            decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>;
        final class2 =
            decodeDrugDataSync(ValenceDrugAssets.journalChinaClass2)
                as List<dynamic>;
        final e2 = hrt.firstWhere((e) => (e as Map)['drug_id'] == 'hrt_ev');
        final alp = class2.firstWhere(
          (e) => (e as Map)['drug_id'] == 'journal_alprazolam',
        );
        final dxm = class2.firstWhere(
          (e) => (e as Map)['drug_id'] == 'journal_dextromethorphan',
        );

        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: [e2, alp, dxm],
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);
          // Active Estradiol Valerate dosed 24h ago
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'd-ev-active',
              drugId: 'hrt_ev',
              doseAmount: 5.0,
              timestamp: nowH - 24.0,
              route: 'injection',
            ),
          );
          // Alprazolam 3mg dosed 31 days ago (completely cleared)
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'd-alp-old',
              drugId: 'journal_alprazolam',
              doseAmount: 3.0,
              timestamp: nowH - 31 * 24.0,
              route: 'oral',
            ),
          );
          // DXM 400mg dosed 12 days ago (completely cleared)
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'd-dxm-old',
              drugId: 'journal_dextromethorphan',
              doseAmount: 400.0,
              timestamp: nowH - 12 * 24.0,
              route: 'oral',
            ),
          );
        });

        // 1. Cleared drugs must decay to exact 0.0 (never frozen at 2.38 pg/mL).
        final alpSummary = ctrl.engine.summaries.firstWhere(
          (s) => s.groupId.toLowerCase().contains('alprazolam') ||
              s.name.toLowerCase().contains('alprazolam'),
        );
        final dxmSummary = ctrl.engine.summaries.firstWhere(
          (s) => s.groupId.toLowerCase().contains('dxm') ||
              s.name.toLowerCase().contains('dextromethorphan'),
        );
        expect(alpSummary.current, 0.0);
        expect(dxmSummary.current, 0.0);
        expect(formatConcentration(alpSummary.current, alpSummary.unit), startsWith('0 '));
        expect(formatConcentration(dxmSummary.current, dxmSummary.unit), startsWith('0 '));

        // 2. Active PK filter keeps only Estradiol; includeInactive (All) returns all 3.
        final activeTiles = buildPkTileList(
          ctrl,
          ctrl.engine.allDrugs,
          ctrl.messages,
          ctrl.locale.locale,
          includeInactive: false,
          nowH: nowH,
        );
        final allTiles = buildPkTileList(
          ctrl,
          ctrl.engine.allDrugs,
          ctrl.messages,
          ctrl.locale.locale,
          includeInactive: true,
          nowH: nowH,
        );
        expect(activeTiles.length, 1);
        expect(allTiles.length, 3);

        // 3. Auto unit scaling never promotes DXM/Alprazolam to ng/dL or blows up Y-axis.
        final dxmPick = autoPickConcentrationUnit(
          dxmSummary.peak,
          dxmSummary.unit,
          targetMax: 700,
        );
        expect(dxmPick.unit, isNot('ng/dL'));
        expect(dxmSummary.peak * dxmPick.factor, lessThanOrEqualTo(1400));

        final alpPick = autoPickConcentrationUnit(
          alpSummary.peak,
          alpSummary.unit,
          targetMax: 900,
        );
        expect(alpPick.unit, isNot('ng/dL'));
        expect(alpSummary.peak * alpPick.factor, lessThanOrEqualTo(1800));

        // 4. Home classic dashboard hides the Subjective Effect card when all acute drugs are over,
        // and only displays the 1 active PK KPI tile on default 'Week' window.
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);
        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('home-subjective-effect-chart')),
          findsNothing,
        );
        expect(find.text('PK · 1 种'), findsOneWidget);

        // Tapping '全部' expands PK KPI tiles to show all 3 historical substances cleanly.
        await tester.tap(find.text('全部'));
        await tester.pumpAndSettle();
        expect(find.text('PK · 3 种'), findsOneWidget);
      },
    );
  });
}
