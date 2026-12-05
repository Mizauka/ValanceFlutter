import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/reminder_service.dart';
import 'package:valence_app/state/workbench_store.dart';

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

        final savedRaw = prefs.getString('valence-notified-slots-v2');
        expect(savedRaw, isNotNull);
        final decoded = Map<String, dynamic>.from(jsonDecode(savedRaw!) as Map);
        expect(decoded.keys, contains('plan-multi-slot:2026-12-05:s1:09:00'));
        expect(decoded.keys, contains('plan-multi-slot:2026-12-05:s2:09:05'));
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
  });
}
