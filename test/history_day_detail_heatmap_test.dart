import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/charts/valence_effect_chart.dart';
import 'package:valence_app/ui/charts/valence_pk_chart.dart';
import 'package:valence_app/ui/valence_shell.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';
import 'package:valence_app/ui/views/day_detail_view.dart';
import 'package:valence_app/ui/views/substance_stats_view.dart';
import 'package:valence_app/ui/views/tolerance_detail_view.dart';
import 'package:valence_app/ui/widgets/dose_day_timeline_block.dart';
import 'package:valence_app/ui/widgets/home_stats_cards.dart';
import 'package:valence_app/ui/widgets/tolerance_timeline_chart.dart';

Future<ValenceAppController> _createSeededController(
  WidgetTester tester, {
  required double width,
}) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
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
          'model_type': '1-compartment',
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
          'model_type': '1-compartment',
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

void main() {
  group('Tolerance prediction engine (PK/PD Receptor Downregulation ODE)', () {
    test(
      'excludes HRT, simulates receptor downregulation 1 - R(t), stacked accumulation, exponential recovery, cross-tolerance pooling, and Hill effect attenuation',
      () {
        final hrt = DrugRecord.fromRawJson({
          'drug_id': 'estradiol_valerate',
          'name': 'Estradiol Valerate',
          'source': 'hrt',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'injection', 'unit': 'mg'},
          ],
          'parameters': {'ka': 0.05, 'ke': 0.01},
        });
        final dxm = DrugRecord.fromRawJson({
          'drug_id': 'journal_dxm',
          'name': 'DXM',
          'zh_name': '右美沙芬',
          'category': 'Dissociative',
          'ddi_class': 'dxm',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'parameters': {'ka': 1.0, 'ke': 0.1},
        });
        final ket = DrugRecord.fromRawJson({
          'drug_id': 'journal_ketamine',
          'name': 'Ketamine',
          'zh_name': '氯胺酮',
          'category': 'Dissociative',
          'ddi_class': 'dissociative',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'insufflated', 'unit': 'mg'},
          ],
          'parameters': {'ka': 1.0, 'ke': 0.2},
        });

        expect(isToleranceTrackedDrug(hrt), isFalse);
        expect(isToleranceTrackedDrug(dxm), isTrue);

        final drugs = {
          hrt.drugId: hrt,
          dxm.drugId: dxm,
          ket.drugId: ket,
        };

        const t0 = 10000.0;
        final singleDoses = [
          const DoseRecord(
            doseId: '1',
            drugId: 'estradiol_valerate',
            doseAmount: 4.0,
            timestamp: t0,
            route: 'injection',
          ),
          const DoseRecord(
            doseId: '2',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0,
            route: 'oral',
          ),
        ];
        final stackedDoses = [
          ...singleDoses,
          const DoseRecord(
            doseId: '3',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0 + 24.0,
            route: 'oral',
          ),
          const DoseRecord(
            doseId: '4',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0 + 48.0,
            route: 'oral',
          ),
        ];

        // 1. Single dose produces realistic partial receptor downregulation (0 < 1-R < 1)
        final afterSingle = computeToleranceStates(
          doses: singleDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 12.0,
        );
        expect(afterSingle.length, 1); // HRT excluded
        final singleState = afterSingle.first;
        expect(singleState.drugId, 'journal_dxm');
        expect(singleState.currentTolerance, greaterThan(0.05));
        expect(singleState.currentTolerance, lessThan(0.8));
        expect(
          singleState.currentReceptorR + singleState.currentTolerance,
          closeTo(1.0, 1e-6),
        );
        expect(
          singleState.ec50Multiplier,
          closeTo(1.0 / singleState.currentReceptorR, 1e-6),
        );
        expect(singleState.curveTimeH.length, greaterThan(20));

        // 2. Stacked repeated dosing accumulates strictly higher tolerance than a single dose
        final afterStacked = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 60.0,
        );
        final stackedState = afterStacked.first;
        expect(
          stackedState.currentTolerance,
          greaterThan(singleState.currentTolerance * 1.5),
        );
        expect(stackedState.ec50Multiplier, greaterThan(singleState.ec50Multiplier));
        // Journal merged bar segments remain intact (1 merged full + 1 trailing half)
        expect(
          stackedState.segments
              .where((s) => s.level == ToleranceBarLevel.full)
              .length,
          1,
        );
        expect(
          stackedState.segments
              .where((s) => s.level == ToleranceBarLevel.half)
              .length,
          1,
        );

        // 3. Exponential recovery: after halfDays (5d) without stimulus, tolerance drops ~50%
        final washoutBaseH = t0 + 48.0 + 48.0; // after acute pulse ends
        final atWashoutBase = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: washoutBaseH,
        ).first.currentTolerance;
        final atHalfLater = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: washoutBaseH + 5.0 * 24.0,
        ).first.currentTolerance;
        expect(atHalfLater / atWashoutBase, closeTo(0.5, 0.08));

        // Long washout clears tolerance below active threshold
        final atLongWashout = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 48.0 + 35.0 * 24.0,
        ).first;
        expect(atLongWashout.currentTolerance, lessThan(0.02));
        expect(atLongWashout.isActive, isFalse);

        // 4. Cross-tolerance pooling: co-dosing Ketamine reduces DXM R(t) further than DXM alone
        final crossDoses = [
          ...stackedDoses,
          const DoseRecord(
            doseId: '5',
            drugId: 'journal_ketamine',
            doseAmount: 50.0,
            timestamp: t0 + 48.0,
            route: 'insufflated',
          ),
        ];
        final crossStates = computeToleranceStates(
          doses: crossDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 60.0,
        );
        expect(crossStates.length, 2);
        final dxmWithCross = crossStates.firstWhere(
          (s) => s.drugId == 'journal_dxm',
        );
        expect(
          dxmWithCross.currentTolerance,
          greaterThan(stackedState.currentTolerance),
        );
        expect(dxmWithCross.crossTolerantDrugNames, contains('氯胺酮'));

        // 5. Effect attenuation linkage via EC50 right-shift (preserves E_max)
        final rawEff = EffectSeries(
          drugId: 'journal_dxm',
          name: 'DXM',
          zhName: '右美沙芬',
          hasExactDuration: true,
          doses: const [],
          timeH: [t0 + 48.0, t0 + 51.0, t0 + 54.0, t0 + 60.0],
          intensity: [0.0, 0.85, 0.70, 0.25],
          rawIntensity: [0.0, 0.85, 0.70, 0.25],
        );
        final adjEffList = applyToleranceToEffectSeries([rawEff], afterStacked);
        final adjEff = adjEffList.first;
        expect(adjEff.rawIntensity, equals(rawEff.rawIntensity));
        expect(adjEff.receptorR.length, equals(rawEff.timeH.length));
        expect(adjEff.intensity[1], lessThan(adjEff.rawIntensity[1]));
        expect(
          adjEff.intensity[1],
          closeTo(
            applyHillEc50Tolerance(adjEff.rawIntensity[1], adjEff.receptorR[1]),
            1e-6,
          ),
        );
        // High dose still breaks through tolerance much higher than a lower dose
        expect(adjEff.intensity[1], greaterThan(adjEff.intensity[3] + 0.25));
      },
    );

    test(
      'long half-life Clonazepam avoids tolerance blowup, keeps PK-coupled effect active overnight, and breaks through EC50 shift on 6mg stack',
      () {
        final clonazepam = DrugRecord.fromRawJson({
          'drug_id': 'journal_clonazepam',
          'name': 'Clonazepam',
          'zh_name': '氯硝西泮',
          'group_id': 'journal_clonazepam',
          'source': 'journal',
          'category': 'Depressant',
          'ddi_class': 'benzodiazepine',
          'model_type': 'one_compartment',
          'depot_model': false,
          'dose_unit': 'mg',
          'display_unit': 'ng/mL',
          'molecular_weight': 315.71,
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'parameters': {
            'half_life': 39.5,
            'volume_of_distribution': 1.0,
            'k_clear': 0.0175,
            'ka': 2.2593,
            'bioavailability': 0.9,
          },
          'duration_phases': {
            'oral': {
              'onset_h': 0.667,
              'peak_h': 3.0,
              'offset_h': 4.5,
              'after_h': 28.0,
              'total_h': 10.0,
            },
          },
        });

        const baseH = 500000.0;
        // 1) Single 2mg dose -> +12h tolerance must remain moderate (no ODE blowup)
        final singleDose = [
          const DoseRecord(
            doseId: 'c_single',
            drugId: 'journal_clonazepam',
            doseAmount: 2.0,
            timestamp: baseH,
            route: 'oral',
          ),
        ];
        final singleEngine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clonazepam]);
        for (final d in singleDose) {
          singleEngine.addDose(d);
        }
        final singlePk = singleEngine.runSimulation();
        final singleTol = computeToleranceStates(
          doses: singleDose,
          resolveDrug: singleEngine.getDrug,
          referenceTimeH: baseH + 12.0,
          pkResults: singlePk,
          weightKg: 60.0,
        ).first;
        expect(singleTol.currentTolerance, greaterThan(0.05));
        expect(singleTol.currentTolerance, lessThan(0.30));

        // 2) Chronic maintenance 0.75mg/day for 5 days + 12/2 16:05 2mg + 12/3 03:34 2mg + 04:05 2mg
        final chronicDoses = <DoseRecord>[
          for (var day = 0; day < 5; day++)
            DoseRecord(
              doseId: 'c_day$day',
              drugId: 'journal_clonazepam',
              doseAmount: 0.75,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
          // 12/2 16:05 (day 5): 2mg
          const DoseRecord(
            doseId: 'c_dec2',
            drugId: 'journal_clonazepam',
            doseAmount: 2.0,
            timestamp: baseH + 5 * 24.0,
            route: 'oral',
          ),
          // 12/3 03:34 (+11.48h) and 04:05 (+12.0h): +4mg stacked (6mg in 12h)
          const DoseRecord(
            doseId: 'c_dec3a',
            drugId: 'journal_clonazepam',
            doseAmount: 2.0,
            timestamp: baseH + 5 * 24.0 + 11.48,
            route: 'oral',
          ),
          const DoseRecord(
            doseId: 'c_dec3b',
            drugId: 'journal_clonazepam',
            doseAmount: 2.0,
            timestamp: baseH + 5 * 24.0 + 12.0,
            route: 'oral',
          ),
        ];
        final engine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clonazepam]);
        for (final d in chronicDoses) {
          engine.addDose(d);
        }
        final pkList = engine.runSimulation();
        final rawEff = simulateEffectSeries(
          chronicDoses,
          engine.getDrug,
          pkResults: pkList,
          weightKg: 60.0,
        );
        final tAt0408 = baseH + 5 * 24.0 + 12.05;
        final tolStates = computeToleranceStates(
          doses: chronicDoses,
          resolveDrug: engine.getDrug,
          referenceTimeH: tAt0408,
          pkResults: pkList,
          effectSeries: rawEff,
          weightKg: 60.0,
        );
        final adjEff = applyToleranceToEffectSeries(rawEff, tolStates).first;
        final tol = tolStates.first;

        // Realistic chronic tolerance (5d maintenance -> ~25-55%; 6d heavy 2mg -> ~35-50%, 3w -> ~65%+)
        expect(tol.currentTolerance, inInclusiveRange(0.25, 0.65));
        expect(adjEff.isPkCoupled, isTrue);

        // Verify 6 days daily 2mg lands in realistic ~35%-52% range (not 66%+ or 90%!)
        final sixDayHeavy = <DoseRecord>[
          for (var day = 0; day < 6; day++)
            DoseRecord(
              doseId: 'h_day$day',
              drugId: 'journal_clonazepam',
              doseAmount: 2.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
        ];
        final heavyEngine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clonazepam]);
        for (final d in sixDayHeavy) {
          heavyEngine.addDose(d);
        }
        final heavyPk = heavyEngine.runSimulation();
        final tolAtDay6 = computeToleranceStates(
          doses: sixDayHeavy,
          resolveDrug: heavyEngine.getDrug,
          referenceTimeH: baseH + 5 * 24.0 + 12.0,
          pkResults: heavyPk,
          weightKg: 60.0,
        ).first;
        expect(tolAtDay6.currentTolerance, inInclusiveRange(0.35, 0.46));

        // After 21 days daily 2mg, chronic tolerance climbs toward ~65%
        final threeWeekHeavy = <DoseRecord>[
          for (var day = 0; day < 21; day++)
            DoseRecord(
              doseId: 'w3_day$day',
              drugId: 'journal_clonazepam',
              doseAmount: 2.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
        ];
        final w3Engine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clonazepam]);
        for (final d in threeWeekHeavy) {
          w3Engine.addDose(d);
        }
        final w3Pk = w3Engine.runSimulation();
        final tolAtWeek3 = computeToleranceStates(
          doses: threeWeekHeavy,
          resolveDrug: w3Engine.getDrug,
          referenceTimeH: baseH + 20 * 24.0 + 12.0,
          pkResults: w3Pk,
          weightKg: 60.0,
        ).first;
        expect(tolAtWeek3.currentTolerance, inInclusiveRange(0.58, 0.72));

        // Overnight (+8h after 12/2 16:05): still active, NOT 0%
        final atMidnight = adjEff.interpolateIntensity(
          baseH + 5 * 24.0 + 8.0,
          applyTolerance: true,
        );
        expect(atMidnight, greaterThan(0.25));

        // At 12/3 04:08 (plasma concentration already elevated & rising): NOT 0% / over!
        final at0408 = adjEff.interpolateIntensity(
          tAt0408,
          applyTolerance: true,
        );
        expect(at0408, greaterThan(0.40));
        expect(
          adjEff.phaseAt(tAt0408, applyTolerance: true),
          isNot(EffectPhase.over),
        );

        // Peak after stacking +4mg (total 6mg in 12h) MUST clearly break through
        // tolerance well above the prior 2mg peak (never locked at ~10%!)
        final peakAfter2mg = adjEff.interpolateIntensity(
          baseH + 5 * 24.0 + 2.2,
          applyTolerance: true,
        );
        final peakAfter6mgStack = adjEff.interpolateIntensity(
          baseH + 5 * 24.0 + 13.8,
          applyTolerance: true,
        );
        expect(peakAfter6mgStack, greaterThan(0.85));
        expect(peakAfter6mgStack, greaterThan(peakAfter2mg + 0.06));

        // Meanwhile, a standard 0.75mg common concentration under 3-week heavy
        // tolerance is strongly blunted (genuine tolerance to normal doses)
        final commonAtWeek3Tol = evalHillEffect(
          adjEff.ec50!,
          adjEff.ec50!,
          receptorR: tolAtWeek3.currentReceptorR,
          hillN: adjEff.hillN,
        );
        expect(commonAtWeek3Tol, lessThan(0.22));
      },
    );

    test(
      '3-mode target-based PD engine: PET SERT/NET occupancy (70-85% window), SSRI+SNRI curve merge with separate cards, BZD shared R(t) merge, and non-colliding tolerance washout dates',
      () {
        final rawList = jsonDecode(
          File('assets/data/journal/prescription_psychiatric.json')
              .readAsStringSync(),
        ) as List<dynamic>;
        final byId = <String, DrugRecord>{};
        for (final item in rawList) {
          if (item is Map) {
            final rec = DrugRecord.fromRawJson(
              Map<String, dynamic>.from(item),
            );
            byId[rec.drugId] = rec;
          }
        }
        final hrtRaw = jsonDecode(
          File('assets/data/hrtDrugs.json').readAsStringSync(),
        ) as List<dynamic>;
        final e2 = DrugRecord.fromRawJson(
          Map<String, dynamic>.from(hrtRaw.first as Map),
        );

        final citalopram = byId['journal_citalopram']!;
        final escitalopram = byId['journal_escitalopram']!;
        final sertraline = byId['journal_sertraline']!;
        final venlafaxine = byId['journal_venlafaxine']!;
        final olanzapine = byId['journal_olanzapine']!;
        final lamotrigine = byId['journal_lamotrigine']!;
        final quetiapine = byId['journal_quetiapine']!;

        // 1. Canonical 3-mode PdMode + TargetGroup classification
        expect(resolvePdMode(e2), PdMode.pkOnly);
        expect(resolvePdMode(citalopram), PdMode.occupancy);
        expect(resolvePdMode(escitalopram), PdMode.occupancy);
        expect(resolvePdMode(sertraline), PdMode.occupancy);
        expect(resolvePdMode(venlafaxine), PdMode.occupancy);
        expect(resolvePdMode(olanzapine), PdMode.occupancy);
        expect(resolvePdMode(lamotrigine), PdMode.occupancy);
        expect(resolvePdMode(quetiapine), PdMode.acuteTolerance);

        expect(resolvePdTargetGroup(citalopram), PdTargetGroup.sert);
        expect(resolvePdTargetGroup(sertraline), PdTargetGroup.sert);
        expect(resolvePdTargetGroup(venlafaxine), PdTargetGroup.sert);
        expect(resolvePdTargetGroup(olanzapine), PdTargetGroup.d2);
        expect(resolvePdTargetGroup(lamotrigine), PdTargetGroup.moodStabilizer);

        expect(isToleranceTrackedDrug(e2), isFalse);
        expect(isToleranceTrackedDrug(citalopram), isFalse);
        expect(isToleranceTrackedDrug(venlafaxine), isFalse);
        expect(isToleranceTrackedDrug(quetiapine), isTrue);

        // 2. Clinical PK + PET SERT Occupancy (70%-85% window) for 30mg/d Citalopram
        expect(citalopram.parameters['volume_of_distribution'], closeTo(12.0, 0.5));
        const baseH = 500000.0;
        final citDoses = <DoseRecord>[
          for (var day = 0; day < 21; day++)
            DoseRecord(
              doseId: 'cit_$day',
              drugId: 'journal_citalopram',
              doseAmount: 30.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
        ];
        final engine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([citalopram, sertraline, venlafaxine, e2]);
        for (final d in citDoses) {
          engine.addDose(d);
        }
        final pkList = engine.runSimulation();
        expect(pkList.length, 1);
        final pk = pkList.first;

        double concAtNgMl(SimulationOutput s, double th) {
          var bestIdx = 0;
          var bestDiff = double.infinity;
          for (var i = 0; i < s.timeH.length; i++) {
            final diff = (s.timeH[i] - th).abs();
            if (diff < bestDiff) {
              bestDiff = diff;
              bestIdx = i;
            }
          }
          return convertConcentration(
            s.concentrations[bestIdx],
            s.displayUnit.isNotEmpty ? s.displayUnit : 'mg/L',
            'ng/mL',
            s.molecularWeight,
          );
        }

        final troughDay7 = concAtNgMl(pk, baseH + 6 * 24.0 - 0.5);
        final peakDay7 = concAtNgMl(pk, baseH + 6 * 24.0 + 3.0);
        expect(troughDay7, inInclusiveRange(45.0, 90.0));
        expect(peakDay7, inInclusiveRange(65.0, 120.0));

        final effList = simulateEffectSeries(
          citDoses,
          engine.getDrug,
          pkResults: pkList,
          weightKg: 60.0,
        );
        expect(effList.length, 1);
        final citEff = effList.first;
        expect(citEff.pdMode, PdMode.occupancy);
        expect(citEff.targetGroup, PdTargetGroup.sert);
        expect(citEff.therapeuticLow, closeTo(0.70, 1e-6));
        expect(citEff.therapeuticHigh, closeTo(0.85, 1e-6));

        // Live SERT occupancy sits smoothly inside 70%-85% therapeutic window at steady state
        final occDay7Trough = citEff.interpolateIntensity(baseH + 6 * 24.0 - 0.5);
        final occDay7Peak = citEff.interpolateIntensity(baseH + 6 * 24.0 + 3.0);
        expect(occDay7Trough, inInclusiveRange(0.72, 0.85));
        expect(occDay7Peak, inInclusiveRange(0.78, 0.89));
        // Langmuir saturation keeps daily occupancy fluctuation smooth (< 8%)
        expect((occDay7Peak - occDay7Trough).abs(), lessThan(0.08));

        // Slow 14-28d clinical steady-state onset curve lags underneath and catches up
        final onsetDay1 = citEff.interpolateClinicalOnset(baseH + 24.0);
        final onsetDay7 = citEff.interpolateClinicalOnset(baseH + 7 * 24.0);
        final onsetDay20 = citEff.interpolateClinicalOnset(baseH + 20 * 24.0);
        expect(onsetDay1, lessThan(0.20));
        expect(onsetDay7, greaterThan(onsetDay1 + 0.20));
        expect(onsetDay20, greaterThan(onsetDay7 + 0.15));

        // Zero acute tolerance loss
        final tol = computeToleranceStates(
          doses: citDoses,
          resolveDrug: engine.getDrug,
          referenceTimeH: baseH + 6 * 24.0 + 3.0,
          pkResults: pkList,
          effectSeries: effList,
          weightKg: 60.0,
        );
        expect(tol, isEmpty);

        // 3. SSRI + SNRI Cross-Tapering: separate molecule series, ONE merged 5-HT/SERT chart curve,
        //    plus dose-dependent Venlafaxine NET activation (>= 25% at 225mg/d vs < 25% at 75mg/d).
        final crossEngine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([sertraline, venlafaxine]);
        final crossDoses = <DoseRecord>[
          for (var day = 0; day < 7; day++)
            DoseRecord(
              doseId: 'sert_$day',
              drugId: 'journal_sertraline',
              doseAmount: 50.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
          for (var day = 4; day < 11; day++)
            DoseRecord(
              doseId: 'ven_$day',
              drugId: 'journal_venlafaxine',
              doseAmount: 225.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
        ];
        for (final d in crossDoses) {
          crossEngine.addDose(d);
        }
        final crossPk = crossEngine.runSimulation();
        final crossIndiv = simulateEffectSeries(
          crossDoses,
          crossEngine.getDrug,
          pkResults: crossPk,
          weightKg: 60.0,
        );
        // Individual molecule series stay separate (for separate KPI cards!)
        expect(crossIndiv.length, 2);
        // Target chart merger combines SSRI + SNRI into ONE unified 5-HT / SERT curve!
        final crossChart = buildTargetEffectChartSeries(crossIndiv);
        expect(crossChart.length, 1);
        final mergedSert = crossChart.first;
        expect(mergedSert.isMergedTarget, isTrue);
        expect(mergedSert.targetGroup, PdTargetGroup.sert);
        expect(mergedSert.memberDrugIds.length, 2);

        final tOverlap = baseH + 6 * 24.0 + 3.0;
        final sertAlone = crossIndiv
            .firstWhere((s) => s.drugId == 'journal_sertraline')
            .interpolateIntensity(tOverlap);
        final venAlone = crossIndiv
            .firstWhere((s) => s.drugId == 'journal_venlafaxine')
            .interpolateIntensity(tOverlap);
        final mergedOcc = mergedSert.interpolateIntensity(tOverlap);
        expect(mergedOcc, greaterThan(math.max(sertAlone, venAlone)));
        expect(mergedOcc, lessThan(1.0));
        // High-dose Venlafaxine (225mg/d) activates NET >= 25%
        final venNetHigh = crossIndiv
            .firstWhere((s) => s.drugId == 'journal_venlafaxine')
            .interpolateSecondaryOccupancy(baseH + 9 * 24.0 + 3.0);
        expect(venNetHigh, greaterThanOrEqualTo(kNetActivationThreshold));
        expect(
          mergedSert.interpolateSecondaryOccupancy(baseH + 9 * 24.0 + 3.0),
          closeTo(venNetHigh, 0.02),
        );

        // Low-dose Venlafaxine (75mg/d) stays mostly SERT with low NET (< 25%)
        final lowVenEngine = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([venlafaxine]);
        final lowVenDoses = <DoseRecord>[
          for (var day = 0; day < 5; day++)
            DoseRecord(
              doseId: 'lven_$day',
              drugId: 'journal_venlafaxine',
              doseAmount: 75.0,
              timestamp: baseH + day * 24.0,
              route: 'oral',
            ),
        ];
        for (final d in lowVenDoses) {
          lowVenEngine.addDose(d);
        }
        final lowVenEff = simulateEffectSeries(
          lowVenDoses,
          lowVenEngine.getDrug,
          pkResults: lowVenEngine.runSimulation(),
          weightKg: 60.0,
        ).first;
        expect(
          lowVenEff.interpolateSecondaryOccupancy(baseH + 4 * 24.0 + 2.0),
          lessThan(kNetActivationThreshold),
        );

        // 4. BZD (Clonazepam + Alprazolam): shared R_BZD(t), ONE merged GABA/BZD
        //    chart curve with 85% caution line, separate molecule series, and
        //    non-colliding Half / Zero tolerance washout dates at ~10% tolerance.
        final clon = DrugRecord.fromRawJson({
          'drug_id': 'journal_clonazepam',
          'name': 'Clonazepam',
          'zh_name': '氯硝西泮',
          'group_id': 'journal_clonazepam',
          'source': 'journal',
          'category': 'Depressant',
          'ddi_class': 'benzodiazepine',
          'model_type': 'one_compartment',
          'depot_model': false,
          'dose_unit': 'mg',
          'display_unit': 'ng/mL',
          'molecular_weight': 315.71,
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'parameters': {
            'half_life': 39.5,
            'volume_of_distribution': 1.0,
            'k_clear': 0.0175,
            'ka': 2.25,
            'bioavailability': 0.9,
          },
        });
        final alp = DrugRecord.fromRawJson({
          'drug_id': 'journal_alprazolam',
          'name': 'Alprazolam',
          'zh_name': '阿普唑仑',
          'group_id': 'journal_alprazolam',
          'source': 'journal',
          'category': 'Depressant',
          'ddi_class': 'benzodiazepine',
          'model_type': 'one_compartment',
          'depot_model': false,
          'dose_unit': 'mg',
          'display_unit': 'ng/mL',
          'molecular_weight': 308.76,
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'parameters': {
            'half_life': 11.2,
            'volume_of_distribution': 1.0,
            'k_clear': 0.0619,
            'ka': 2.0,
            'bioavailability': 0.9,
          },
        });

        // Low-tolerance (~10%) single Clonazepam dose: Half & Zero dates must NOT collide!
        final singleClonEng = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clon]);
        const singleClonDoses = [
          DoseRecord(
            doseId: 'sc1',
            drugId: 'journal_clonazepam',
            doseAmount: 2.0,
            timestamp: baseH,
            route: 'oral',
          ),
        ];
        singleClonEng.addDose(singleClonDoses.first);
        final singleClonTol = computeToleranceStates(
          doses: singleClonDoses,
          resolveDrug: singleClonEng.getDrug,
          referenceTimeH: baseH + 18.0,
          pkResults: singleClonEng.runSimulation(),
          weightKg: 60.0,
        ).first;
        expect(singleClonTol.currentTolerance, inInclusiveRange(0.06, 0.22));
        expect(singleClonTol.estimatedHalfTimeH, isNotNull);
        expect(singleClonTol.estimatedZeroTimeH, isNotNull);
        expect(
          singleClonTol.estimatedZeroTimeH! - singleClonTol.estimatedHalfTimeH!,
          greaterThan(48.0),
        );

        // Co-dosed Clonazepam base + Alprazolam rescue -> shared R_BZD(t) + merged GABA/BZD curve
        final bzdEng = ValenceEngine()
          ..setWeight(60.0)
          ..registerDrugRecords([clon, alp]);
        const bzdDoses = [
          DoseRecord(
            doseId: 'bc1',
            drugId: 'journal_clonazepam',
            doseAmount: 1.5,
            timestamp: baseH,
            route: 'oral',
          ),
          DoseRecord(
            doseId: 'ba1',
            drugId: 'journal_alprazolam',
            doseAmount: 1.0,
            timestamp: baseH + 10.0,
            route: 'oral',
          ),
        ];
        for (final d in bzdDoses) {
          bzdEng.addDose(d);
        }
        final bzdPk = bzdEng.runSimulation();
        final bzdRawEff = simulateEffectSeries(
          bzdDoses,
          bzdEng.getDrug,
          pkResults: bzdPk,
          weightKg: 60.0,
        );
        final bzdTol = computeToleranceStates(
          doses: bzdDoses,
          resolveDrug: bzdEng.getDrug,
          referenceTimeH: baseH + 12.0,
          pkResults: bzdPk,
          effectSeries: bzdRawEff,
          weightKg: 60.0,
        );
        expect(bzdTol.length, 2);
        // Both BZDs share the exact same target receptor sensitivity R_BZD(t)
        expect(
          bzdTol[0].currentReceptorR,
          closeTo(bzdTol[1].currentReceptorR, 1e-9),
        );
        final bzdAdjIndiv = applyToleranceToEffectSeries(bzdRawEff, bzdTol);
        expect(bzdAdjIndiv.length, 2);
        final bzdChart = buildTargetEffectChartSeries(
          bzdAdjIndiv,
          toleranceStates: bzdTol,
        );
        expect(bzdChart.length, 1);
        final mergedBzd = bzdChart.first;
        expect(mergedBzd.isMergedTarget, isTrue);
        expect(mergedBzd.targetGroup, PdTargetGroup.gabaBzd);
        expect(mergedBzd.cautionLevel, closeTo(kBzdCautionLevel, 1e-6));
        final clonPeakAt12 = bzdAdjIndiv
            .firstWhere((s) => s.drugId == 'journal_clonazepam')
            .interpolateIntensity(baseH + 11.5);
        final mergedPeakAt12 = mergedBzd.interpolateIntensity(baseH + 11.5);
        expect(mergedPeakAt12, greaterThan(clonPeakAt12 + 0.05));
      },
    );
  });

  group('Borderless timeline, DayDetailView, HomeStatsCards & ToleranceDetailView', () {
    testWidgets(
      'mobile history timeline is borderless & continuous across days; edit button edits dose; tapping day opens DayDetailView with PK + Effect + Tolerance; home cards open Stats & Tolerance push pages',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createSeededController(tester, width: 390);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Home page shows borderless DoseDayTimelineBlock + modular 30d usage & tolerance preview cards
        expect(find.byType(CurveWorkspace), findsOneWidget);
        expect(find.byType(HomeMonthlyUsageCard), findsOneWidget);
        expect(find.byType(HomeTolerancePreviewCard), findsOneWidget);
        final usageCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        final tolCard = find.byKey(const ValueKey('home-tolerance-card'));
        expect(usageCard, findsOneWidget);
        expect(tolCard, findsOneWidget);
        // Preview cards must share identical height both stacked and side-by-side
        final stackedUsageRect = tester.getRect(usageCard);
        final stackedTolRect = tester.getRect(tolCard);
        expect(stackedUsageRect.height, closeTo(stackedTolRect.height, 0.5));
        ctrl.prefs.setHomeCardSpan(
          isDesktop: false,
          card: HomeCardId.usageStats,
          span: HomeCardSpan.half,
        );
        ctrl.prefs.setHomeCardSpan(
          isDesktop: false,
          card: HomeCardId.tolerancePreview,
          span: HomeCardSpan.half,
        );
        await tester.pumpAndSettle();
        final sideUsageRect = tester.getRect(usageCard);
        final sideTolRect = tester.getRect(tolCard);
        expect(sideUsageRect.top, closeTo(sideTolRect.top, 0.5));
        expect(sideUsageRect.height, closeTo(sideTolRect.height, 0.5));
        expect(sideUsageRect.bottom, closeTo(sideTolRect.bottom, 0.5));
        ctrl.prefs.resetHomeLayout(isDesktop: false);
        await tester.pumpAndSettle();
        await tester.ensureVisible(usageCard);
        await tester.tap(usageCard);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.substanceStats,
        );
        expect(find.byType(SubstanceStatsView), findsOneWidget);
        // Switch metric & window cleanly
        await tester.tap(find.text('使用记录'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('14天'));
        await tester.pumpAndSettle();
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // Tap tolerance preview card -> opens level-2 ToleranceDetailView VlPushPage
        await tester.ensureVisible(tolCard);
        await tester.tap(tolCard);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.toleranceDetail,
        );
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(find.text('完全耐受'), findsWidgets);
        expect(find.text('耐受性减半'), findsWidgets);
        expect(find.text('耐受性完全消退'), findsWidgets);
        expect(find.textContaining('解离剂'), findsWidgets);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 2. Switch to mobile Records tab -> verify continuous inter-day timeline flags
        ctrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();

        final now = DateTime.now();
        final todayKey = formatDayKey(DateTime(now.year, now.month, now.day));
        final prevKey = formatDayKey(DateTime(now.year, now.month, now.day - 2));
        final todayBlockFinder = find.byKey(ValueKey('history-day-$todayKey'));
        final prevBlockFinder = find.byKey(ValueKey('history-day-$prevKey'));
        expect(todayBlockFinder, findsOneWidget);
        expect(prevBlockFinder, findsOneWidget);

        final todayBlock = tester.widget<DoseDayTimelineBlock>(todayBlockFinder);
        final prevBlock = tester.widget<DoseDayTimelineBlock>(prevBlockFinder);
        expect(todayBlock.isFirstGroup, isTrue);
        expect(todayBlock.isLastGroup, isFalse);
        expect(prevBlock.isFirstGroup, isFalse);
        expect(prevBlock.isLastGroup, isTrue);

        // 3. Edit button opens editDose ONLY
        final editButtons = find.descendant(
          of: todayBlockFinder,
          matching: find.byWidgetPredicate(
            (w) =>
                w is VlIconButton &&
                w.icon == 'edit' &&
                w.size == VlIconButtonSize.md,
          ),
        );
        expect(editButtons, findsNWidgets(2));
        await tester.tap(editButtons.first);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.editDose);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 4. Clicking dose body inside day block opens level-2 DayDetailView with PK + Effect + Tolerance charts & drug cards
        await tester.tap(
          find
              .descendant(
                of: todayBlockFinder,
                matching: find.text('戊酸雌二醇'),
              )
              .first,
        );
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.dayDetail);
        expect(find.byType(DayDetailView), findsOneWidget);
        final dayPkFinder = find.descendant(
          of: find.byType(DayDetailView),
          matching: find.byType(ValencePkChart),
        );
        final dayEffFinder = find.descendant(
          of: find.byType(DayDetailView),
          matching: find.byType(ValenceEffectChart),
        );
        expect(dayPkFinder, findsOneWidget);
        expect(dayEffFinder, findsOneWidget);
        final dayPkWidget = tester.widget<ValencePkChart>(dayPkFinder);
        final dayEffWidget = tester.widget<ValenceEffectChart>(dayEffFinder);
        expect(dayPkWidget.showToolbar, isTrue);
        expect(dayPkWidget.showScrubber, isTrue);
        expect(
          dayPkWidget.windowOptions,
          equals(const [PkTimeWindow.day, PkTimeWindow.h48]),
        );
        expect(dayEffWidget.showToolbar, isTrue);
        expect(dayEffWidget.showScrubber, isTrue);
        expect(
          dayEffWidget.windowOptions,
          equals(const [EffectWindow.day, EffectWindow.h48]),
        );
        // Only Day / 48h options appear in DayDetailView charts (no 周 / 月 / 全部)
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('48h')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('周')),
          findsNothing,
        );
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('全部')),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: dayPkFinder, matching: find.text('48h')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(DayDetailView),
            matching: find.byType(ToleranceTimelineChart),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(DayDetailView),
            matching: find.byType(CurveKpiTileCard),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desktop HomeStatsCards render side-by-side and open SubstanceStats & Tolerance tabs cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createSeededController(tester, width: 1280);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final usageCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        final tolCard = find.byKey(const ValueKey('home-tolerance-card'));
        expect(usageCard, findsOneWidget);
        expect(tolCard, findsOneWidget);
        // Side-by-side bottom preview cards must align in top, bottom, and height
        final usageCardRect = tester.getRect(usageCard);
        final tolCardRect = tester.getRect(tolCard);
        expect(usageCardRect.top, closeTo(tolCardRect.top, 0.5));
        expect(usageCardRect.height, closeTo(tolCardRect.height, 0.5));
        expect(usageCardRect.bottom, closeTo(tolCardRect.bottom, 0.5));

        await tester.ensureVisible(usageCard);
        await tester.tap(usageCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.substanceStats);
        expect(find.byType(SubstanceStatsView), findsOneWidget);

        ctrl.workbench.openCurveTab();
        await tester.pumpAndSettle();

        await tester.ensureVisible(tolCard);
        await tester.tap(tolCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.toleranceDetail);
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(find.byType(ReceptorToleranceCurveChart), findsOneWidget);

        // Desktop Insights sidebar renders detailed tolerance analysis & opens full tab
        ctrl.workbench.openCurveTab();
        ctrl.workbench.setActivitySection(ActivitySection.help);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insights-tolerance-section')),
          findsOneWidget,
        );
        expect(find.byType(ReceptorToleranceCurveChart), findsWidgets);
        final openFullDesktop = find.byKey(
          const ValueKey('insights-open-tolerance-detail-btn'),
        );
        await tester.ensureVisible(openFullDesktop);
        await tester.tap(openFullDesktop);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.toleranceDetail);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'effect chart has no inline tolerance pill, Settings toggles tolerance attenuation & effect curve visibility, timeline hover avoids dark flash, and Insights shows PK/PD tolerance analysis',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createSeededController(tester, width: 390);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tolerance linkage & effect curve are enabled by default, with NO toolbar pill button on effect chart
        expect(ctrl.prefs.toleranceAttenuationEnabled, isTrue);
        expect(ctrl.prefs.showEffectCurve, isTrue);
        expect(find.byType(ValenceEffectChart), findsOneWidget);
        expect(find.text('耐受联动'), findsNothing);

        // Open Settings push page and verify both switches control preferences & home view
        ctrl.workbench.openSettingsPage(ctrl.locale.locale);
        await tester.pumpAndSettle();
        final showEffSwitch = find.byKey(
          const ValueKey('settings-show-effect-curve-switch'),
        );
        final tolAttenSwitch = find.byKey(
          const ValueKey('settings-tolerance-attenuation-switch'),
        );
        await tester.ensureVisible(tolAttenSwitch);
        await tester.tap(tolAttenSwitch);
        await tester.pumpAndSettle();
        expect(ctrl.prefs.toleranceAttenuationEnabled, isFalse);

        await tester.ensureVisible(showEffSwitch);
        await tester.tap(showEffSwitch);
        await tester.pumpAndSettle();
        expect(ctrl.prefs.showEffectCurve, isFalse);

        // Close Settings -> subjective effect chart is now hidden on Home
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();
        expect(find.byType(ValenceEffectChart), findsNothing);

        // Restore both preferences to true -> chart returns
        ctrl.prefs.setShowEffectCurve(true);
        ctrl.prefs.setToleranceAttenuationEnabled(true);
        await tester.pumpAndSettle();
        expect(find.byType(ValenceEffectChart), findsOneWidget);

        // 2. DoseDayTimelineBlock rest AnimatedContainer uses alpha-0 bgHover (not black 0x00000000)
        final firstDayBlock = find.byType(DoseDayTimelineBlock).first;
        final animContainers = tester.widgetList<AnimatedContainer>(
          find.descendant(
            of: firstDayBlock,
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(animContainers, isNotEmpty);
        final dayBg =
            (animContainers.first.decoration as BoxDecoration?)?.color;
        expect(dayBg, isNotNull);
        expect(dayBg!.a, equals(0.0));
        // RGB channels must NOT all be 0 (Colors.transparent), preventing dark-gray hover flash
        expect(dayBg.r + dayBg.g + dayBg.b, greaterThan(0.0));

        // 3. Mobile Insights tab renders PK/PD Tolerance Analysis (curve + timeline + breakdown)
        ctrl.workbench.setMobileTab(MobileTab.calibration);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insights-tolerance-section')),
          findsOneWidget,
        );
        expect(find.byType(ReceptorToleranceCurveChart), findsOneWidget);
        expect(find.byType(ToleranceTimelineChart), findsOneWidget);
        expect(find.textContaining('EC50 ×'), findsWidgets);
        expect(find.textContaining('k_down'), findsWidgets);

        // Switch range cleanly (7天 / 60天)
        final range7 = find.text('7天');
        await tester.ensureVisible(range7);
        await tester.tap(range7);
        await tester.pumpAndSettle();
        await tester.tap(find.text('60天'));
        await tester.pumpAndSettle();

        // Open full ToleranceDetailView VlPushPage from Insights
        final openFullBtn = find.byKey(
          const ValueKey('insights-open-tolerance-detail-btn'),
        );
        await tester.ensureVisible(openFullBtn);
        await tester.tap(openFullBtn);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.toleranceDetail,
        );
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Plan B renders an independent compact Target Occupancy card below Subjective Effect only when occupancy drugs exist, with separate molecule cards and NE pill',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final rxList = jsonDecode(
          File('assets/data/journal/prescription_psychiatric.json')
              .readAsStringSync(),
        ) as List<dynamic>;
        final citRaw = Map<String, dynamic>.from(
          rxList.firstWhere(
            (d) => (d as Map)['drug_id'] == 'journal_citalopram',
          ) as Map,
        );
        final venRaw = Map<String, dynamic>.from(
          rxList.firstWhere(
            (d) => (d as Map)['drug_id'] == 'journal_venlafaxine',
          ) as Map,
        );

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        await tester.runAsync(
          () => ctrl.init(
            loadBundledAssets: false,
            presetDrugs: [
              {
                'drug_id': 'journal_dxm',
                'name': 'DXM',
                'zh_name': '右美沙芬',
                'group_id': 'DXM',
                'source': 'journal',
                'category': 'Dissociative',
                'ddi_class': 'dxm',
                'model_type': '1-compartment',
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
              },
              citRaw,
              venRaw,
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        ctrl.workbench.updateViewportWidth(390);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await tester.runAsync(() async {
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'planb-dxm',
              drugId: 'journal_dxm',
              doseAmount: 150.0,
              timestamp: nowH - 2.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
        });

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Acute-only doses: Subjective Effect chart renders, Target Occupancy card is hidden
        expect(
          find.byKey(const ValueKey('home-subjective-effect-chart')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('home-target-occupancy-chart')),
          findsNothing,
        );

        // 2. Add Citalopram (SSRI) + Venlafaxine 225mg/d (SNRI) over the past 5 days
        await tester.runAsync(() async {
          for (var day = 4; day >= 0; day--) {
            final ts = nowH - day * 24.0 - 2.0;
            await ctrl.engine.addDose(
              DoseRecord(
                doseId: 'occ-cit-$day',
                drugId: 'journal_citalopram',
                doseAmount: 30.0,
                timestamp: ts,
                route: 'oral',
                inputUnit: 'mg',
              ),
            );
            await ctrl.engine.addDose(
              DoseRecord(
                doseId: 'occ-ven-$day',
                drugId: 'journal_venlafaxine',
                doseAmount: 225.0,
                timestamp: ts,
                route: 'oral',
                inputUnit: 'mg',
              ),
            );
          }
        });
        await tester.pumpAndSettle();

        // Both Subjective Effect AND independent Target Occupancy chart cards render!
        final subjFinder = find.byKey(
          const ValueKey('home-subjective-effect-chart'),
        );
        final occFinder = find.byKey(
          const ValueKey('home-target-occupancy-chart'),
        );
        expect(subjFinder, findsOneWidget);
        expect(occFinder, findsOneWidget);
        expect(
          tester.widget<ValenceEffectChart>(subjFinder).kind,
          EffectChartKind.subjective,
        );
        expect(
          tester.widget<ValenceEffectChart>(occFinder).kind,
          EffectChartKind.occupancy,
        );

        // Merged chart series pools Citalopram + Venlafaxine into ONE 5-HT/SERT curve,
        // while individual molecule KPI cards remain separate (with NE xx% pill on Venlafaxine!)
        final occChartSeries = ctrl.engine.chartEffectSeries
            .where((s) => s.pdMode == PdMode.occupancy)
            .toList();
        expect(occChartSeries.length, 1);
        expect(occChartSeries.first.isMergedTarget, isTrue);
        expect(occChartSeries.first.targetGroup, PdTargetGroup.sert);

        expect(find.text('靶点占有率'), findsOneWidget);
        expect(find.textContaining('SERT'), findsWidgets);
        expect(find.textContaining('NE '), findsWidgets);
        expect(find.text('西酞普兰'), findsWidgets);
        expect(find.text('文拉法辛'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FlClash-style home layout customization: mobile top-right layout button, desktop 2-col/3-col curve breakpoints, reorder/resize/hide/add/reset persistence',
      (tester) async {
        // --- 1. Mobile (390x844): top-right button on Curve tab is "调整布局" ---
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mobileCtrl = await _createSeededController(tester, width: 390);
        addTearDown(mobileCtrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: mobileCtrl,
            child: MaterialApp(
              theme: mobileCtrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mobileLayoutBtn = find.byKey(
          const ValueKey('mobile-home-layout-btn'),
        );
        expect(mobileLayoutBtn, findsOneWidget);
        expect(find.text('调整布局'), findsOneWidget);
        expect(find.byKey(const ValueKey('home-layout-edit-bar')), findsNothing);

        // Tap "调整布局" -> enters edit mode, button flips to "完成"
        await tester.tap(mobileLayoutBtn);
        await tester.pumpAndSettle();
        expect(mobileCtrl.workbench.homeLayoutEditing, isTrue);
        expect(
          find.byKey(const ValueKey('home-layout-edit-bar')),
          findsOneWidget,
        );
        expect(find.text('单栏'), findsOneWidget);

        // Move PK card down by 1 -> order swaps pk & subjectiveEffect
        final nextPkBtn = find.byKey(const ValueKey('home-card-next-pk'));
        await tester.ensureVisible(nextPkBtn);
        await tester.tap(nextPkBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.order.indexOf(HomeCardId.pk),
          greaterThan(
            mobileCtrl.prefs.mobileHomeLayout.order.indexOf(
              HomeCardId.subjectiveEffect,
            ),
          ),
        );

        // Hide usageStats card -> appears in "+ 添加卡片" tray, then restore it
        final hideUsageBtn = find.byKey(
          const ValueKey('home-card-hide-usage_stats'),
        );
        await tester.ensureVisible(hideUsageBtn);
        await tester.tap(hideUsageBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.isHidden(HomeCardId.usageStats),
          isTrue,
        );
        final addUsageChip = find.byKey(
          const ValueKey('home-layout-add-usage_stats'),
        );
        await tester.ensureVisible(addUsageChip);
        await tester.tap(addUsageChip);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.isHidden(HomeCardId.usageStats),
          isFalse,
        );

        // Reset restores default order; switching away from Curve exits edit mode
        final resetBtn = find.byKey(const ValueKey('home-layout-reset-btn'));
        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.order.first,
          HomeCardId.pk,
        );
        mobileCtrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();
        expect(mobileCtrl.workbench.homeLayoutEditing, isFalse);
        expect(mobileLayoutBtn, findsNothing);

        // --- 2. Desktop (1440x900 -> 2-col medium, 1680x900 w/ right closed -> 3-col wide) ---
        tester.view.physicalSize = const Size(1440, 900);
        final deskCtrl = await _createSeededController(tester, width: 1440);
        addTearDown(deskCtrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: deskCtrl,
            child: MaterialApp(
              theme: deskCtrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Medium desktop breakpoint (~756px center): PK & Subjective Effect sit SIDE-BY-SIDE,
        // and Masonry waterfall tucks the 3rd card directly below the shorter top card (no row void!).
        final pkRect = tester.getRect(
          find.byKey(const ValueKey('home-card-pk')),
        );
        final effRect = tester.getRect(
          find.byKey(const ValueKey('home-card-subjective_effect')),
        );
        final usageRect = tester.getRect(
          find.byKey(const ValueKey('home-card-usage_stats')),
        );
        final tolRect = tester.getRect(
          find.byKey(const ValueKey('home-card-tolerance_preview')),
        );
        expect((pkRect.top - effRect.top).abs(), lessThan(2.0));
        expect(effRect.left, greaterThan(pkRect.right));
        final shorterTopBottom = math.min(pkRect.bottom, effRect.bottom);
        expect(usageRect.top, closeTo(shorterTopBottom + 12.0, 2.0));
        // Waterfall staggering: left and right columns flow independently with zero rigid-row gap
        expect(
          (usageRect.top - tolRect.top).abs() > 1.0 ||
              (pkRect.bottom - effRect.bottom).abs() <= 1.0,
          isTrue,
        );

        // Every visible card renders a unified FlatSectionHeader title & meta in normal mode
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-pk')),
            matching: find.text('血药浓度'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-subjective_effect')),
            matching: find.text('主观药效'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-usage_stats')),
            matching: find.text('物质使用分布'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-tolerance_preview')),
            matching: find.text('耐受性预测'),
          ),
          findsOneWidget,
        );

        // Open desktop layout editor from Curve tab bar action
        final deskLayoutBtn = find.byKey(
          const ValueKey('desktop-home-layout-btn'),
        );
        expect(deskLayoutBtn, findsOneWidget);
        await tester.tap(deskLayoutBtn);
        await tester.pumpAndSettle();
        expect(deskCtrl.workbench.homeLayoutEditing, isTrue);
        expect(find.text('双栏'), findsOneWidget);

        // Resize PK card from half -> full: PK now spans full width above Subjective Effect
        final spanPkBtn = find.byKey(const ValueKey('home-card-span-pk'));
        await tester.tap(spanPkBtn);
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.spanOf(HomeCardId.pk),
          HomeCardSpan.full,
        );
        final pkFullRect = tester.getRect(
          find.byKey(const ValueKey('home-card-pk')),
        );
        final effBelowRect = tester.getRect(
          find.byKey(const ValueKey('home-card-subjective_effect')),
        );
        expect(effBelowRect.top, greaterThan(pkFullRect.bottom - 1.0));

        // Add hidden "当日用药" card onto desktop independently of mobile layout
        final addTodayDesktop = find.byKey(
          const ValueKey('home-layout-add-today_doses'),
        );
        expect(addTodayDesktop, findsOneWidget);
        await tester.tap(addTodayDesktop);
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.isHidden(HomeCardId.todayDoses),
          isFalse,
        );

        // Widen desktop canvas (close right panel at 1680px -> >= 1060px wide 3-col breakpoint!)
        tester.view.physicalSize = const Size(1680, 900);
        deskCtrl.workbench.toggleRightPanel();
        await tester.pumpAndSettle();
        expect(find.text('三栏'), findsOneWidget);

        // Cycle PK span on wide breakpoint: full -> third (1/3)
        await tester.tap(find.byKey(const ValueKey('home-card-span-pk')));
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.spanOf(HomeCardId.pk),
          HomeCardSpan.third,
        );

        // Finish editing
        await tester.tap(find.byKey(const ValueKey('home-layout-done-btn')));
        await tester.pumpAndSettle();
        expect(deskCtrl.workbench.homeLayoutEditing, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
