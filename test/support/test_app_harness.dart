import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';

import 'drug_data_test_loader.dart';

/// Shared seeded controller fixture used across UI widget tests (estradiol
/// valerate + DXM doses spanning today and 2 days prior, zh-CN locale).
Future<ValenceAppController> createSeededTestController(
  WidgetTester tester, {
  required double width,
}) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({
      'disclaimerAccepted': true,
      'onboardingCompletedVersion': 1,
    }),
  });
  final ctrl = ValenceAppController();
  await tester.runAsync(
    () => ctrl.init(
      loadBundledAssets: false,
      presetDrugs: [
        {
          'drug_id': 'estradiol_valerate',
          'name': 'Estradiol Valerate',
          'zh_name': '戊酸雌二醇',
          'group_id': 'E2',
          'source': 'hrt',
          'model_type': 'one_compartment',
          'dose_unit': 'mg',
          'display_unit': 'pg/mL',
          'molecular_weight': 356.5,
          'parameters': {
            'ka': 0.05,
            'ke': 0.012,
            'vd_per_kg': 1.2,
            'bioavailability': 1.0,
          },
          'routes': [
            {'route': 'injection', 'unit': 'mg'},
            {'route': 'oral', 'unit': 'mg'},
          ],
        },
        {
          'drug_id': 'journal_dxm',
          'name': 'DXM',
          'zh_name': '右美沙芬',
          'group_id': 'DXM',
          'source': 'journal',
          'category': 'Dissociative',
          'ddi_class': 'dxm',
          'model_type': 'one_compartment',
          'dose_unit': 'mg',
          'display_unit': 'ng/mL',
          'molecular_weight': 271.4,
          'parameters': {
            'ka': 1.1,
            'ke': 0.12,
            'vd_per_kg': 5.0,
            'bioavailability': 0.9,
          },
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'duration_phases': {
            'oral': {
              'onset_h': 0.5,
              'comeup_h': 1.0,
              'peak_h': 3.0,
              'offset_h': 2.5,
              'total_h': 7.0,
            },
          },
        },
      ],
    ),
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);
  ctrl.workbench.updateViewportWidth(width);

  final now = DateTime.now();
  final todayMorning = DateTime(now.year, now.month, now.day, 8, 30);
  final todayNoon = DateTime(now.year, now.month, now.day, 12, 15);
  final twoDaysAgo = DateTime(now.year, now.month, now.day - 2, 10, 0);

  await tester.runAsync(() async {
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-ev-today',
        drugId: 'estradiol_valerate',
        doseAmount: 4.0,
        timestamp: dateTimeToEpochHours(todayMorning),
        route: 'injection',
        inputUnit: 'mg',
      ),
    );
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-dxm-today',
        drugId: 'journal_dxm',
        doseAmount: 150.0,
        timestamp: dateTimeToEpochHours(todayNoon),
        route: 'oral',
        inputUnit: 'mg',
      ),
    );
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-ev-prev',
        drugId: 'estradiol_valerate',
        doseAmount: 2.0,
        timestamp: dateTimeToEpochHours(twoDaysAgo),
        route: 'oral',
        inputUnit: 'mg',
      ),
    );
  });

  return ctrl;
}

/// Loads bundled HRT drugs into a fresh controller with disclaimer pre-accepted.
Future<ValenceAppController> createHrtTestController(
  WidgetTester tester,
) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({
      'disclaimerAccepted': true,
      'onboardingCompletedVersion': 1,
    }),
  });
  final hrt = decodeDrugDataSync(ValenceDrugAssets.hrtDrugs);
  final ctrl = ValenceAppController();
  await tester.runAsync(
    () => ctrl.init(
      presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
      loadBundledAssets: false,
    ),
  );
  return ctrl;
}
