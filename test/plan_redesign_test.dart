import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/reminder_service.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';
import 'package:valence_app/ui/views/plan_editor_view.dart';
import 'package:valance_ui/valance_ui.dart';

void main() {
  group('Weekly single-drug Plan model', () {
    test('migrates legacy multi-dose JSON into weekly single-drug slots', () {
      final legacy = Plan.fromJson({
        'id': 'legacy-1',
        'name': 'Legacy EV',
        'description': 'old format',
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
        'doses': [
          {
            'drug_id': 'estradiol_valerate',
            'drugName': '戊酸雌二醇',
            'dose_amount': 4.0,
            'dose_unit': 'mg',
            'route': 'im',
            'interval_h': 120.0,
            'duration_d': 30.0,
          },
        ],
        'reminder': {'enabled': true, 'time': '08:30', 'intervalDays': 5},
      });

      expect(legacy.drugId, 'estradiol_valerate');
      expect(legacy.route, 'im');
      expect(legacy.doseUnit, 'mg');
      expect(legacy.weekdays, [1, 2, 3, 4, 5, 6, 7]);
      expect(legacy.slots.length, 7);
      expect(legacy.slots.first.time, '08:30');
      expect(legacy.slots.first.doseAmount, 4.0);
      expect(legacy.reminderEnabled, isTrue);
      expect(legacy.hasVaryingDoses, isFalse);
    });

    test('detects varying doses and matches nearest slot within the day', () {
      const plan = Plan(
        id: 'p-1',
        name: 'Split Oral',
        description: '',
        createdAt: '2026-11-01T00:00:00Z',
        updatedAt: '2026-11-01T00:00:00Z',
        drugId: 'estradiol',
        drugName: 'Estradiol',
        route: 'oral',
        doseUnit: 'mg',
        weekdays: [1, 3],
        slots: [
          PlanScheduleSlot(id: 's1', weekday: 1, time: '08:00', doseAmount: 2),
          PlanScheduleSlot(id: 's2', weekday: 1, time: '20:00', doseAmount: 1),
          PlanScheduleSlot(id: 's3', weekday: 3, time: '09:00', doseAmount: 2),
        ],
        reminderEnabled: true,
      );

      expect(plan.hasVaryingDoses, isTrue);
      expect(plan.slotsForWeekday(1).map((s) => s.time).toList(), [
        '08:00',
        '20:00',
      ]);

      // Monday 09:10 -> closest to 08:00 (2 mg)
      final monMorning = DateTime(2026, 11, 30, 9, 10); // Monday
      expect(monMorning.weekday, DateTime.monday);
      expect(plan.nearestSlotForTime(monMorning)?.id, 's1');

      // Monday 19:45 -> closest to 20:00 (1 mg)
      final monEvening = DateTime(2026, 11, 30, 19, 45);
      expect(plan.nearestSlotForTime(monEvening)?.id, 's2');

      // Tuesday (no slots on Tuesday) 19:30 -> falls back to nearest time-of-day (20:00)
      final tueEvening = DateTime(2026, 12, 1, 19, 30);
      expect(tueEvening.weekday, DateTime.tuesday);
      expect(plan.nearestSlotForTime(tueEvening)?.id, 's2');
    });
  });

  group('ReminderService weekly slot matching', () {
    test('fires toast fallback on matching weekday + time window and deduplicates', () async {
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });
      final ctrl = ValenceAppController();
      await ctrl.init(loadBundledAssets: false, presetDrugs: const []);
      await ctrl.engine.savePlan(
        const Plan(
          id: 'rem-1',
          name: 'Morning E2',
          description: '',
          createdAt: '2026-11-01T00:00:00Z',
          updatedAt: '2026-11-01T00:00:00Z',
          drugId: 'e2',
          drugName: 'Estradiol',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: [DateTime.monday],
          slots: [
            PlanScheduleSlot(
              id: 'slot-mon-8',
              weekday: DateTime.monday,
              time: '08:00',
              doseAmount: 2,
            ),
          ],
          reminderEnabled: true,
        ),
      );

      var toastCount = 0;
      ctrl.toast.addListener(() => toastCount++);

      final service = ReminderService(ctrl);
      // Non-matching weekday (Tuesday 08:05) -> no toast
      await service.checkDue(now: DateTime(2026, 12, 1, 8, 5));
      expect(toastCount, 0);

      // Matching weekday & within 15-min window (Monday 08:05) -> fires once
      await service.checkDue(now: DateTime(2026, 11, 30, 8, 5));
      expect(toastCount, 1);

      // Duplicate check at 08:06 -> deduplicated
      await service.checkDue(now: DateTime(2026, 11, 30, 8, 6));
      expect(toastCount, 1);

      service.dispose();
      ctrl.dispose();
    });
  });

  group('PlanEditorView & DoseFormView mobile redesign', () {
    testWidgets(
      'mobile PlanEditorView bottom-left Cancel button is not clipped, opens substance modal, and adds per-day slot',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
        });
        final ctrl = ValenceAppController();
        await tester.runAsync(
          () => ctrl.init(
            loadBundledAssets: false,
            presetDrugs: [
              {
                'drug_id': 'estradiol',
                'name': 'Estradiol',
                'zh_name': '雌二醇',
                'source': 'hrt',
                'dose_unit': 'mg',
                'conc_unit': 'pg/mL',
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                ],
              },
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        ctrl.workbench.updateViewportWidth(390);
        addTearDown(ctrl.dispose);

        final plan = Plan(
          id: 'new-plan',
          name: '',
          description: '',
          createdAt: '2026-11-30T00:00:00Z',
          updatedAt: '2026-11-30T00:00:00Z',
          drugId: '',
          drugName: '',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: const [1, 2],
          slots: const [],
          reminderEnabled: false,
        );

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: PlanEditorView(
                    initialPlan: plan,
                    isEditingExisting: false,
                    inSheet: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Check bottom-left Cancel button width is balanced (not clipped)
        final cancelFinder = find.text('取消');
        expect(cancelFinder, findsOneWidget);
        final cancelButtonFinder = find.ancestor(
          of: cancelFinder,
          matching: find.byType(VlButton),
        );
        final cancelBox = tester.getSize(cancelButtonFinder);
        expect(cancelBox.width, greaterThan(80));

        // 2. Mobile substance selector opens a dedicated modal dialog
        await tester.tap(find.text('点击选择药物'));
        await tester.pumpAndSettle();
        expect(find.text('选择方案药物'), findsOneWidget);
        await tester.tap(find.textContaining('雌二醇').first);
        await tester.pumpAndSettle();
        expect(find.text('雌二醇'), findsOneWidget);

        // 3. Per-day "+ 添加时间点" opens time+dose dialog and adds a slot
        final addSlotButtons = find.text('添加时间点');
        expect(addSlotButtons, findsNWidgets(2)); // Mon & Tue
        await tester.ensureVisible(addSlotButtons.first);
        await tester.tap(addSlotButtons.first);
        await tester.pumpAndSettle();
        expect(find.text('添加服药时间点'), findsOneWidget);
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
        expect(find.text('09:00'), findsOneWidget);
      },
    );

    testWidgets(
      'DoseFormView prompts time-slot picker when applying a varying-dose plan',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
        });
        final ctrl = ValenceAppController();
        await tester.runAsync(
          () => ctrl.init(
            loadBundledAssets: false,
            presetDrugs: [
              {
                'drug_id': 'estradiol',
                'name': 'Estradiol',
                'zh_name': '雌二醇',
                'source': 'hrt',
                'dose_unit': 'mg',
                'conc_unit': 'pg/mL',
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                ],
              },
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        ctrl.workbench.updateViewportWidth(390);
        addTearDown(ctrl.dispose);

        await tester.runAsync(
          () => ctrl.engine.savePlan(
            const Plan(
              id: 'split-e2',
              name: '早晚分次',
              description: '',
              createdAt: '2026-11-30T00:00:00Z',
              updatedAt: '2026-11-30T00:00:00Z',
              drugId: 'estradiol',
              drugName: '雌二醇',
              route: 'oral',
              doseUnit: 'mg',
              weekdays: [1, 2, 3, 4, 5, 6, 7],
              slots: [
                PlanScheduleSlot(id: 'm', weekday: 1, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e', weekday: 1, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm2', weekday: 2, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e2', weekday: 2, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm3', weekday: 3, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e3', weekday: 3, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm4', weekday: 4, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e4', weekday: 4, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm5', weekday: 5, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e5', weekday: 5, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm6', weekday: 6, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e6', weekday: 6, time: '20:00', doseAmount: 1),
                PlanScheduleSlot(id: 'm7', weekday: 7, time: '08:00', doseAmount: 2),
                PlanScheduleSlot(id: 'e7', weekday: 7, time: '20:00', doseAmount: 1),
              ],
              reminderEnabled: false,
            ),
          ),
        );

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(12),
                  child: DoseFormView(inSheet: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap the plan chip -> opens the time-slot selection dialog
        await tester.tap(find.text('早晚分次'));
        await tester.pumpAndSettle();
        expect(find.text('选择用药时间段'), findsWidgets);
        expect(find.text('最近'), findsOneWidget);

        // Pick the 20:00 (1 mg) slot
        await tester.tap(find.text('20:00').last);
        await tester.pumpAndSettle();
        expect(find.text('1'), findsWidgets);
      },
    );
  });
}
