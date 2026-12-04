import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/reminder_service.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';
import 'package:valence_app/ui/views/plan_editor_view.dart';
import 'package:valence_app/ui/widgets/drug_picker_panel.dart';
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
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'pg/mL',
                'parameters': {
                  'half_life': 13.0,
                  'ka': 0.32,
                  'volume_of_distribution': 2.0,
                  'bioavailability': 0.03,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                  {'route': 'sublingual', 'unit': 'mg'},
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

        // 3. Per-day "+ 添加时间点" opens pure time picker dialog (no dose field inside) and adds a slot
        final addSlotButtons = find.text('添加时间点');
        expect(addSlotButtons, findsNWidgets(2)); // Mon & Tue
        await tester.ensureVisible(addSlotButtons.first);
        await tester.tap(addSlotButtons.first);
        await tester.pumpAndSettle();
        expect(find.text('添加服药时间点'), findsOneWidget);
        expect(find.byType(VlTimePicker), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(VlPredictiveDialogHost),
            matching: find.byType(VlInput),
          ),
          findsNothing,
        );
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
        expect(find.text('09:00'), findsOneWidget);
        expect(tester.takeException(), isNull);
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
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'pg/mL',
                'parameters': {
                  'half_life': 13.0,
                  'ka': 0.32,
                  'volume_of_distribution': 2.0,
                  'bioavailability': 0.03,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                  {'route': 'sublingual', 'unit': 'mg'},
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

    testWidgets(
      'DoseFormView and PlanEditorView switch to single-column layout when tab pane is narrow on desktop/foldable, and slot VlInput matches icon button height',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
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
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'pg/mL',
                'parameters': {
                  'half_life': 13.0,
                  'ka': 0.32,
                  'volume_of_distribution': 2.0,
                  'bioavailability': 0.03,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                  {'route': 'sublingual', 'unit': 'mg'},
                ],
              },
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        // Simulate desktop/foldable workbench (not mobile shell)
        ctrl.workbench.updateViewportWidth(1000);
        expect(ctrl.workbench.isMobile, isFalse);
        addTearDown(ctrl.dispose);

        Future<void> pumpInPane({
          required double paneWidth,
          required Widget child,
        }) async {
          await tester.pumpWidget(
            ValenceScope(
              controller: ctrl,
              child: MaterialApp(
                theme: ctrl.theme.materialTheme.copyWith(
                  platform: TargetPlatform.windows,
                ),
                home: VlScaleScope(
                  scale: VlScaleMetrics.fromWidth(1000),
                  child: Scaffold(
                    body: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: paneWidth,
                        height: 860,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(12),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // 1. Narrow pane (< 660px) in DoseFormView -> compact single-column mode (modal selector button, no inline DrugPickerPanel)
        await pumpInPane(paneWidth: 460, child: const DoseFormView());
        expect(find.byType(DrugPickerPanel), findsNothing);
        expect(
          find.text(ctrl.messages.doseForm.selectSubstancePlaceholder),
          findsOneWidget,
        );

        // 2. Wide pane (>= 660px) in DoseFormView -> 2-column mode with inline DrugPickerPanel
        await pumpInPane(paneWidth: 760, child: const DoseFormView());
        expect(find.byType(DrugPickerPanel), findsOneWidget);

        final planWithSlot = Plan(
          id: 'slot-plan',
          name: '测试方案',
          description: '',
          createdAt: '2026-11-30T00:00:00Z',
          updatedAt: '2026-11-30T00:00:00Z',
          drugId: 'estradiol',
          drugName: '雌二醇',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: const [2],
          slots: const [
            PlanScheduleSlot(
              id: 's-tue-1',
              weekday: 2,
              time: '23:00',
              doseAmount: 1,
            ),
          ],
          reminderEnabled: false,
        );

        // 3. Narrow pane (< 436px slot row width) in PlanEditorView -> 2-line slot row, desktop VlSwitch is sm (40x24)
        await pumpInPane(
          paneWidth: 420,
          child: PlanEditorView(
            initialPlan: planWithSlot,
            isEditingExisting: true,
          ),
        );
        expect(find.byType(DrugPickerPanel), findsNothing);
        expect(find.text('23:00'), findsOneWidget);

        // Desktop VlSwitch in reminder row uses sm size (40x24)
        expect(tester.getSize(find.byType(VlSwitch)), const Size(40, 24));

        // Slot row puts HH:mm on the top line above the right-aligned route VlSelect, right-aligned dose VlInput, and icon buttons
        final slotContainerFinder = find
            .ancestor(
              of: find.text('23:00'),
              matching: find.byType(Column),
            )
            .first;
        final slotSelectFinder = find.descendant(
          of: slotContainerFinder,
          matching: find.byType(VlSelect<String>),
        );
        final slotInputFinder = find.descendant(
          of: slotContainerFinder,
          matching: find.byType(VlInput),
        );
        final slotIconBtnFinder = find.descendant(
          of: slotContainerFinder,
          matching: find.byType(VlIconButton),
        );
        expect(slotSelectFinder, findsOneWidget);
        expect(slotInputFinder, findsOneWidget);
        expect(slotIconBtnFinder, findsNWidgets(2));

        final timeRect = tester.getRect(find.text('23:00'));
        final selectRect = tester.getRect(slotSelectFinder);
        final inputRect = tester.getRect(slotInputFinder);
        final clockRect = tester.getRect(slotIconBtnFinder.first);
        final closeRect = tester.getRect(slotIconBtnFinder.last);

        // Narrow row: time display sits on the row above the controls
        expect(timeRect.bottom, lessThanOrEqualTo(selectRect.top));
        expect(timeRect.bottom, lessThanOrEqualTo(inputRect.top));

        // Route dropdown, dose input, and icon buttons share identical rowHeight
        expect(selectRect.height, closeTo(clockRect.height, 0.5));
        expect(inputRect.height, closeTo(clockRect.height, 0.5));

        // Controls are ordered left-to-right [VlSelect] [VlInput] [clock] [close] and right-aligned
        expect(selectRect.right, lessThanOrEqualTo(inputRect.left));
        expect(inputRect.right, lessThanOrEqualTo(clockRect.left));
        expect(clockRect.right, lessThanOrEqualTo(closeRect.left));
        expect(
          tester.widget<VlInput>(slotInputFinder).textAlign,
          TextAlign.right,
        );

        // Changing per-slot route dropdown selects sublingual cleanly
        await tester.ensureVisible(slotSelectFinder);
        await tester.tap(slotSelectFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('舌下').last);
        await tester.pumpAndSettle();
        expect(
          tester.widget<VlSelect<String>>(slotSelectFinder).value,
          'sublingual',
        );

        // 4. Medium single-column pane (540px, slot row >= 436px) -> time and controls sit on ONE inline row
        await pumpInPane(
          paneWidth: 540,
          child: PlanEditorView(
            initialPlan: planWithSlot,
            isEditingExisting: true,
          ),
        );
        final inlineTimeRect = tester.getRect(find.text('23:00'));
        final inlineSelectRect = tester.getRect(
          find.byType(VlSelect<String>).first,
        );
        expect(inlineTimeRect.right, lessThanOrEqualTo(inlineSelectRect.left));
        expect(
          (inlineTimeRect.center.dy - inlineSelectRect.center.dy).abs(),
          lessThan(4.0),
        );

        // 5. Wide pane (>= 660px) in PlanEditorView -> 2-column mode with inline DrugPickerPanel,
        //    no redundant selected-drug banner above search, and no conflicting bottom default dose/route row
        await pumpInPane(
          paneWidth: 860,
          child: PlanEditorView(
            initialPlan: planWithSlot,
            isEditingExisting: true,
          ),
        );
        expect(find.byType(DrugPickerPanel), findsOneWidget);
        // Only the single per-slot route VlSelect exists (the old left-column default route VlSelect is removed)
        expect(find.byType(VlSelect<String>), findsOneWidget);
        // DrugPickRow supports MouseRegion hover
        expect(
          find.descendant(
            of: find.byType(DrugPickRow),
            matching: find.byType(MouseRegion),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
