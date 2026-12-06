import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/reminder_service.dart';
import 'package:valence_app/ui/panels/plan_list_panel.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';
import 'package:valence_app/ui/views/plan/plan_editor_schedule_section.dart';
import 'package:valence_app/ui/views/plan_editor_view.dart';
import 'package:valence_app/ui/widgets/drug_picker_panel.dart';
import 'package:valence_app/ui/widgets/plan_apply_time_dialog.dart';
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

        const plan = Plan(
          id: 'new-plan',
          name: '',
          description: '',
          createdAt: '2026-11-30T00:00:00Z',
          updatedAt: '2026-11-30T00:00:00Z',
          drugId: '',
          drugName: '',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: [1, 2],
          slots: [],
          reminderEnabled: false,
        );

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(12),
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

        // 3. New multi-day plan starts in Daily Sync mode (1 Add Slot button),
        //    and switching to By Weekday exposes per-day "+ 添加时间点" buttons (Mon & Tue)
        expect(find.text('每日相同'), findsOneWidget);
        expect(find.text('按星期自订'), findsOneWidget);
        expect(find.text('添加时间点'), findsOneWidget);
        await tester.ensureVisible(find.text('按星期自订'));
        await tester.tap(find.text('按星期自订'));
        await tester.pumpAndSettle();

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

        const planWithSlot = Plan(
          id: 'slot-plan',
          name: '测试方案',
          description: '',
          createdAt: '2026-11-30T00:00:00Z',
          updatedAt: '2026-11-30T00:00:00Z',
          drugId: 'estradiol',
          drugName: '雌二醇',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: [2],
          slots: [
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
          child: const PlanEditorView(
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
          child: const PlanEditorView(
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
          child: const PlanEditorView(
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

    test(
      'cross-script Traditional/Simplified Chinese drug search and lithium clinical dosage tiers',
      () async {
        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        await ctrl.init(
          loadBundledAssets: false,
          presetDrugs: [
            {
              'drug_id': 'journal_lithium',
              'name': 'Lithium',
              'zh_name': '锂盐',
              'source': 'journal',
              'journal_group': 'prescription',
              'model_type': 'one_compartment',
              'dose_unit': 'mg',
              'display_unit': 'mg/L',
              'parameters': {
                'half_life': 20.0,
                'ka': 0.65,
                'volume_of_distribution': 0.8,
                'bioavailability': 1.0,
              },
              'routes': [
                {'route': 'oral', 'unit': 'mg'},
              ],
            },
            {
              'drug_id': 'journal_lithium_carbonate',
              'name': 'Lithium carbonate',
              'zh_name': '碳酸锂',
              'aliases': ['Li2CO3', '碳酸鋰'],
              'source': 'journal',
              'journal_group': 'prescription',
              'model_type': 'one_compartment',
              'dose_unit': 'mg',
              'display_unit': 'mg/L',
              'parameters': {
                'half_life': 20.0,
                'ka': 0.65,
                'volume_of_distribution': 0.8,
                'bioavailability': 1.0,
              },
              'routes': [
                {'route': 'oral', 'unit': 'mg'},
              ],
            },
            {
              'drug_id': 'journal_alprazolam',
              'name': 'Alprazolam',
              'zh_name': '阿普唑仑',
              'source': 'journal',
              'journal_group': 'prescription',
              'model_type': 'one_compartment',
              'dose_unit': 'mg',
              'display_unit': 'ng/mL',
              'parameters': {
                'half_life': 11.0,
                'ka': 1.5,
                'volume_of_distribution': 1.1,
                'bioavailability': 0.9,
              },
              'routes': [
                {'route': 'oral', 'unit': 'mg'},
              ],
            },
          ],
        );

        final li = ctrl.engine.getDrug('journal_lithium')!;
        final liCarb = ctrl.engine.getDrug('journal_lithium_carbonate')!;
        final alp = ctrl.engine.getDrug('journal_alprazolam')!;

        // Traditional query matches Simplified zh_name & vice versa
        expect(ctrl.engine.matchesDrugQuery(li, '鋰'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(li, '鋰鹽'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(li, '锂'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(liCarb, '鋰'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(liCarb, '碳酸鋰'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(liCarb, '碳酸锂'), isTrue);
        expect(ctrl.engine.matchesDrugQuery(alp, '阿普唑侖'), isTrue);

        // Lithium carbonate 900 mg evaluates as common (NOT danger 12.0x)
        final tiers = getDosageTiers(liCarb, 'oral')!;
        final eval900 = evaluateDoseSeverity(900, tiers);
        expect(eval900.tier, DoseSeverityTier.common);
        expect(eval900.dots, 2);
      },
    );

    testWidgets(
      'startNewPlan defaults to 7 days in Daily Sync mode and supports 2 independent doses on the same day',
      (tester) async {
        tester.view.physicalSize = const Size(420, 900);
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
                'drug_id': 'journal_lithium_carbonate',
                'name': 'Lithium carbonate',
                'zh_name': '碳酸锂',
                'source': 'hrt',
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'mg/L',
                'parameters': {
                  'half_life': 20.0,
                  'ka': 0.65,
                  'volume_of_distribution': 0.8,
                  'bioavailability': 1.0,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                ],
              },
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        ctrl.workbench.updateViewportWidth(420);
        addTearDown(ctrl.dispose);

        // 1. startNewPlan pre-selects all 7 weekdays
        ctrl.workbench.startNewPlan(VlLocale.zhCN);
        final draft = ctrl.workbench.editingPlan!;
        expect(draft.weekdays, [1, 2, 3, 4, 5, 6, 7]);

        // Seed draft with selected drug & name and two slots in reverse-added order
        final seeded = draft.copyWith(
          name: '碳酸锂早晚',
          drugId: 'journal_lithium_carbonate',
          drugName: '碳酸锂',
          slots: [
            for (final wd in const [1, 2, 3, 4, 5, 6, 7]) ...[
              PlanScheduleSlot(
                id: 'pm-$wd',
                weekday: wd,
                time: '23:00',
                doseAmount: 300,
              ),
              PlanScheduleSlot(
                id: 'am-$wd',
                weekday: wd,
                time: '11:00',
                doseAmount: 300,
              ),
            ],
          ],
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
                    initialPlan: seeded,
                    isEditingExisting: true,
                    inSheet: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Auto-detected Daily Sync mode shows 1 daily section with both 11:00 & 23:00
        expect(find.text('每日排程'), findsOneWidget);
        expect(find.text('11:00'), findsOneWidget);
        expect(find.text('23:00'), findsOneWidget);

        // Change 23:00 dose to 600 while keeping 11:00 at 300
        final slotRows = find.byType(PlanEditorSlotTimelineRow);
        expect(slotRows, findsNWidgets(2));
        final pmInput = find.descendant(
          of: slotRows.last,
          matching: find.byType(TextField),
        );
        await tester.enterText(pmInput, '600');
        await tester.pumpAndSettle();

        // Verify 11:00 stayed 300 and 23:00 became 600 (NOT forced equal!)
        final amInput = find.descendant(
          of: slotRows.first,
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(amInput).controller?.text, '300');
        expect(tester.widget<TextField>(pmInput).controller?.text, '600');

        // Save plan -> expands both independent doses across all 7 weekdays (14 slots)
        await tester.ensureVisible(find.text('保存方案'));
        await tester.tap(find.text('保存方案'));
        await tester.pumpAndSettle();

        expect(ctrl.engine.plans.length, 1);
        final saved = ctrl.engine.plans.first;
        expect(saved.weekdays, [1, 2, 3, 4, 5, 6, 7]);
        expect(saved.slots.length, 14);
        expect(saved.hasVaryingDoses, isTrue);
        for (var wd = 1; wd <= 7; wd++) {
          final daySlots = saved.slotsForWeekday(wd);
          expect(daySlots.length, 2);
          expect(daySlots[0].time, '11:00');
          expect(daySlots[0].doseAmount, 300);
          expect(daySlots[1].time, '23:00');
          expect(daySlots[1].doseAmount, 600);
        }
      },
    );

    testWidgets(
      'PlanListPanel auto-applies within +-10 min and prompts Piru-style time dialog outside +-10 min',
      (tester) async {
        tester.view.physicalSize = const Size(420, 860);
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
                'drug_id': 'journal_lithium_carbonate',
                'name': 'Lithium carbonate',
                'zh_name': '碳酸锂',
                'source': 'hrt',
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'mg/L',
                'parameters': {
                  'half_life': 20.0,
                  'ka': 0.65,
                  'volume_of_distribution': 0.8,
                  'bioavailability': 1.0,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                ],
              },
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        addTearDown(ctrl.dispose);

        // Monday 2026-11-30
        final onTime = DateTime(2026, 11, 30, 11, 6); // +6 min from 11:00
        final lateTime = DateTime(2026, 11, 30, 14, 30); // +210 min from 11:00
        const plan = Plan(
          id: 'li-daily',
          name: '碳酸锂每日',
          description: '',
          createdAt: '2026-11-30T00:00:00Z',
          updatedAt: '2026-11-30T00:00:00Z',
          drugId: 'journal_lithium_carbonate',
          drugName: '碳酸锂',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: [1, 2, 3, 4, 5, 6, 7],
          slots: [
            PlanScheduleSlot(id: 'am', weekday: 1, time: '11:00', doseAmount: 300),
            PlanScheduleSlot(id: 'pm', weekday: 1, time: '23:00', doseAmount: 600),
          ],
        );
        await tester.runAsync(() => ctrl.engine.savePlan(plan));

        expect(shouldPromptPlanApplyTime(plan, onTime), isFalse);
        expect(shouldPromptPlanApplyTime(plan, lateTime), isTrue);

        var currentNow = onTime;
        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: Scaffold(
                body: PlanListPanel(
                  embedded: true,
                  nowProvider: () => currentNow,
                  onStartNewPlan: () {},
                  onEditPlan: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Within +-10 min (11:06) -> 1-tap auto-applies 11:00 slot (300 mg) at 11:06 with NO dialog
        await tester.tap(find.byType(VlIconButton));
        await tester.pumpAndSettle();
        expect(find.text('确认服药时间'), findsNothing);
        expect(ctrl.engine.doses.length, 1);
        expect(ctrl.engine.doses.first.doseAmount, closeTo(300, 0.01));
        expect(
          DateTime.fromMillisecondsSinceEpoch(
            (ctrl.engine.doses.first.timeH * 3600000).round(),
          ),
          onTime,
        );

        // 2. Outside +-10 min (14:30) -> prompts Piru-style time confirmation dialog
        currentNow = lateTime;
        await tester.tap(find.byType(VlIconButton));
        await tester.pumpAndSettle();
        expect(find.text('确认服药时间'), findsOneWidget);
        expect(find.text('按计划时间记录 (11:00)'), findsOneWidget);
        expect(find.text('按现在时间记录 (14:30)'), findsOneWidget);

        // Tap "按计划时间记录 (11:00)" -> logs 300 mg at 11:00 instead of 14:30!
        await tester.tap(find.text('按计划时间记录 (11:00)'));
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses.length, 2);
        final loggedTimes = [
          for (final d in ctrl.engine.doses)
            DateTime.fromMillisecondsSinceEpoch((d.timeH * 3600000).round()),
        ];
        expect(loggedTimes, contains(DateTime(2026, 11, 30, 11, 0)));
        expect(loggedTimes, contains(onTime));

        // 3. Outside +-10 min again -> pick 23:00 (600 mg) slot and log at current time (14:30)
        await tester.tap(find.byType(VlIconButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('23:00'));
        await tester.pumpAndSettle();
        expect(find.text('按计划时间记录 (23:00)'), findsOneWidget);
        await tester.tap(find.text('按现在时间记录 (14:30)'));
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses.length, 3);
        expect(ctrl.engine.doses.last.doseAmount, closeTo(600, 0.01));
        expect(
          DateTime.fromMillisecondsSinceEpoch(
            (ctrl.engine.doses.last.timeH * 3600000).round(),
          ),
          lateTime,
        );
      },
    );
  });
}
