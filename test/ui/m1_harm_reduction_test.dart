import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';
import 'package:valence_app/ui/panels/plan_list_panel.dart';
import 'package:valence_app/ui/views/dose_edit_view.dart';
import 'package:valence_app/ui/views/dose_form_widgets.dart';

Future<ValenceAppController> _createM1TestController(
  WidgetTester tester,
) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
  });
  final ctrl = ValenceAppController();
  await tester.runAsync(
    () => ctrl.init(
      loadBundledAssets: false,
      presetDrugs: [
        {
          'drug_id': 'journal_lithium',
          'name': 'Lithium',
          'zh_name': '锂盐',
          'group_id': 'LITHIUM',
          'source': 'journal',
          'journal_group': 'prescription',
          'category': 'Mood Stabilizer',
          'ddi_class': 'lithium',
          'pd_mode': 'occupancy',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'display_unit': 'mg/L',
          'molecular_weight': 73.89,
          'parameters': {
            'ka': 1.1,
            'ke': 0.03,
            'vd_per_kg': 0.7,
            'bioavailability': 0.95,
          },
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'dosage_tiers': {
            'oral': {'common': 300, 'strong': 900, 'danger': 1800, 'unit': 'mg'},
          },
        },
        {
          'drug_id': 'journal_lsd',
          'name': 'LSD',
          'zh_name': 'LSD',
          'group_id': 'LSD',
          'source': 'journal',
          'journal_group': 'common',
          'category': 'Psychedelic',
          'ddi_class': 'psychedelic',
          'model_type': '1-compartment',
          'dose_unit': 'ug',
          'display_unit': 'ng/mL',
          'molecular_weight': 323.43,
          'parameters': {
            'ka': 1.4,
            'ke': 0.18,
            'vd_per_kg': 0.5,
            'bioavailability': 0.71,
          },
          'routes': [
            {'route': 'oral', 'unit': 'ug'},
          ],
          'dosage_tiers': {
            'oral': {'common': 75, 'strong': 150, 'danger': 400, 'unit': 'ug'},
          },
          'duration_phases': {
            'oral': {
              'onset_h': 0.75,
              'comeup_h': 1.5,
              'peak_h': 4.5,
              'offset_h': 4.0,
              'total_h': 10.75,
            },
          },
        },
      ],
    ),
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);
  // Enable prescription + common journal groups so both classes are visible in DDI checks
  ctrl.prefs.setJournalGroupEnabled(JournalGroup.common, true);
  ctrl.prefs.setJournalGroupEnabled(JournalGroup.prescription, true);
  return ctrl;
}

Widget _wrapTestApp(ValenceAppController ctrl, Widget child) {
  return ValenceScope(
    controller: ctrl,
    child: MaterialApp(
      theme: ctrl.theme.materialTheme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('M1 Harm-Reduction & Adherence Guardrails', () {
    testWidgets(
      'DoseEditView renders DosageTiersBox + live DDI alert (without self-collision), guards high-risk save, and preserves memberId',
      (tester) async {
        tester.view.physicalSize = const Size(900, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createM1TestController(tester);
        addTearDown(ctrl.dispose);

        final now = DateTime.now();
        final nowH = dateTimeToEpochHours(now);

        await tester.runAsync(() async {
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dose-li-1',
              drugId: 'journal_lithium',
              doseAmount: 600.0,
              timestamp: nowH - 1.0,
              route: 'oral',
              inputUnit: 'mg',
              memberId: 'alter_nova',
            ),
          );
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dose-lsd-1',
              drugId: 'journal_lsd',
              doseAmount: 0.1, // 100 ug
              timestamp: nowH - 0.5,
              route: 'oral',
              inputUnit: 'ug',
              memberId: 'alter_nova',
            ),
          );
        });

        ctrl.workbench.openDoseInspector('dose-li-1', VlLocale.zhCN);

        await tester.pumpWidget(_wrapTestApp(ctrl, const DoseEditView()));
        await tester.pumpAndSettle();

        // Live dosage tiers & Lithium+LSD danger DDI alert are both visible
        expect(find.byType(DosageTiersBox), findsOneWidget);
        expect(find.byType(DdiAlertsBlock), findsOneWidget);

        // Edit amount from 600 -> 900 mg
        final amountField = find.byType(EditableText).first;
        await tester.enterText(amountField, '900');
        await tester.pumpAndSettle();

        // Tapping Save opens high-risk confirmation dialog
        await tester.tap(find.text(ctrl.messages.doseEdit.saveBtn));
        await tester.pumpAndSettle();
        expect(
          find.text(ctrl.messages.doseForm.highRiskDialogTitle),
          findsOneWidget,
        );

        // Cancel keeps the original 600 mg dose unchanged
        await tester.tap(find.text(ctrl.messages.doseForm.highRiskCancelBtn));
        await tester.pumpAndSettle();
        expect(
          ctrl.engine.doses.firstWhere((d) => d.doseId == 'dose-li-1').doseAmount,
          closeTo(600.0, 1e-6),
        );

        // Save again and Confirm updates dose to 900 mg AND preserves memberId!
        await tester.tap(find.text(ctrl.messages.doseEdit.saveBtn));
        await tester.pumpAndSettle();
        await tester.tap(find.text(ctrl.messages.doseForm.highRiskConfirmBtn));
        await tester.pumpAndSettle();

        final updated = ctrl.engine.doses.firstWhere(
          (d) => d.doseId == 'dose-li-1',
        );
        expect(updated.doseAmount, closeTo(900.0, 1e-6));
        expect(updated.memberId, 'alter_nova');
      },
    );

    testWidgets(
      'PlanListPanel shows today adherence badge and guards one-tap apply with high-risk DDI confirmation',
      (tester) async {
        tester.view.physicalSize = const Size(900, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createM1TestController(tester);
        addTearDown(ctrl.dispose);

        final now = DateTime.now();
        final todayWd = now.weekday;

        // Pre-log an active LSD dose so applying the Lithium plan triggers a danger DDI!
        await tester.runAsync(() async {
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dose-lsd-active',
              drugId: 'journal_lsd',
              doseAmount: 0.1,
              timestamp: dateTimeToEpochHours(now) - 0.5,
              route: 'oral',
              inputUnit: 'ug',
            ),
          );
          await ctrl.engine.savePlan(
            Plan(
              id: 'plan-li-daily',
              name: '锂盐日服',
              description: '',
              createdAt: now.toIso8601String(),
              updatedAt: now.toIso8601String(),
              drugId: 'journal_lithium',
              drugName: '锂盐',
              route: 'oral',
              doseUnit: 'mg',
              weekdays: [todayWd],
              slots: [
                PlanScheduleSlot(
                  id: 'slot-am',
                  weekday: todayWd,
                  time: '09:00',
                  doseAmount: 300,
                ),
                PlanScheduleSlot(
                  id: 'slot-pm',
                  weekday: todayWd,
                  time: '21:00',
                  doseAmount: 300,
                ),
              ],
            ),
          );
        });

        await tester.pumpWidget(
          _wrapTestApp(
            ctrl,
            PlanListPanel(
              embedded: true,
              onStartNewPlan: () {},
              onEditPlan: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Today adherence pill shows 0/2 initially
        expect(find.text('今日 0/2'), findsOneWidget);

        // Tap the one-tap Apply icon button -> opens high-risk DDI confirmation dialog
        final applyBtn = find.byType(VlIconButton);
        expect(applyBtn, findsOneWidget);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(
          find.text(ctrl.messages.doseForm.highRiskDialogTitle),
          findsOneWidget,
        );

        // Cancel aborts apply -> dose count remains 1 (only LSD)
        await tester.tap(find.text(ctrl.messages.doseForm.highRiskCancelBtn));
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses.length, 1);
        expect(find.text('今日 0/2'), findsOneWidget);

        // Tap Apply again and Confirm -> logs Lithium dose and updates adherence pill to 1/2!
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.text(ctrl.messages.doseForm.highRiskConfirmBtn));
        await tester.pumpAndSettle();

        expect(ctrl.engine.doses.length, 2);
        expect(find.text('今日 1/2'), findsOneWidget);
      },
    );
  });
}
