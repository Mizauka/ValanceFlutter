import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/engine_persistence.dart';
import 'package:valence_app/state/engine_store.dart';
import 'package:valence_app/ui/views/ddi_lookup_view.dart';

import '../support/drug_data_test_loader.dart';

List<dynamic> _loadCoreAndJournalPresets() => [
  ...loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
  ...loadDrugDataListSync(ValenceDrugAssets.journalCommon),
  ...loadDrugDataListSync(ValenceDrugAssets.journalPrescription),
  ...loadDrugDataListSync(ValenceDrugAssets.journalChinaClass2),
];

void main() {
  group('Backup v2.0.0-alpha.8 compatibility & trust-boundary contract', () {
    test(
      'imports real anonymized 2.0.0-alpha.8 backup without losing doses when legacy/corrupt custom drugs exist',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init(
          presetDrugs: _loadCoreAndJournalPresets(),
          ddiConfigJson: loadBundledDdiConfigJsonSync(),
          loadBundledAssets: false,
        );

        final fixtureJson = File(
          'test/fixtures/backup_2_0_0_alpha_8_export.json',
        ).readAsStringSync();

        final report = await store.importAllDataJson(fixtureJson);

        // Contract & diagnostics assertions
        expect(report.sourceVersion, 2);
        expect(report.drugs, 3); // 1 strict + 2 repaired
        expect(report.repairedDrugs, 2);
        expect(report.skippedDrugs, 1); // corrupt entry without id/name
        expect(report.doses, 8); // ALL 8 valid doses survive after bad drug!
        expect(report.skippedDoses, 1); // 1 unresolvable event skipped cleanly
        expect(report.labs, 1);
        expect(report.hasDiagnostics, isTrue);
        expect(report.warnings, isNotEmpty);

        // User biometrics, calibration & plans restored
        expect(store.weight, closeTo(58.5, 1e-6));
        expect(store.calibrationModel, CalibrationModelType.ouKalman);
        expect(store.labResults.length, 1);
        expect(store.labResults.first.groupId, 'E2');
        expect(store.labResults.first.concValue, closeTo(182.5, 1e-6));

        expect(store.plans.length, 2);
        final v2Plan = store.plans.firstWhere((p) => p.id == 'plan-e2-weekly');
        expect(v2Plan.slots.length, 2);
        final legacyPlan = store.plans.firstWhere(
          (p) => p.id == 'plan-legacy-v1',
        );
        expect(legacyPlan.drugId, 'journal_sertraline');
        expect(legacyPlan.slots.length, 7);
        expect(legacyPlan.slots.first.time, '08:30');
        expect(legacyPlan.reminderEnabled, isTrue);

        // Verify legacy camelCase DoseExtras & ester alias resolution
        final slDose = store.doses.firstWhere(
          (d) => d.doseId == 'a8-dose-e2-sl-2',
        );
        expect(slDose.extras?.sublingualTier, SublingualTier.standard);
        expect(slDose.extras?.sublingualTheta, closeTo(0.11, 1e-6));

        final patchDose = store.doses.firstWhere(
          (d) => d.doseId == 'a8-dose-e2-patch-3',
        );
        expect(patchDose.extras?.releaseRateUgDay, closeTo(100.0, 1e-6));
        expect(patchDose.extras?.patchWearH, closeTo(84.0, 1e-6));

        final aliasDose = store.doses.firstWhere(
          (d) => d.doseId == 'a8-dose-ev-alias-4',
        );
        expect(aliasDose.drugId, 'hrt_ev');

        // Verify repaired custom drugs:
        // 1) Legacy drug with numeric PK params recovers cleanly & simulates finite curve
        final theanine = store.getDrug('custom_theanine_legacy');
        expect(theanine, isNotNull);
        expect(theanine!.source, DrugSource.custom);
        expect(theanine.trackedOnly, isFalse);
        expect(theanine.routes, isNotEmpty);

        // 2) Legacy stub with NO PK params safely becomes tracked_only (never fabricates fake PK!)
        final herbalStub = store.getDrug('custom_herbal_stub');
        expect(herbalStub, isNotNull);
        expect(herbalStub!.source, DrugSource.custom);
        expect(herbalStub.trackedOnly, isTrue);

        // Every simulated curve is finite and non-negative
        expect(store.rawResults, isNotEmpty);
        for (final curve in store.rawResults) {
          expect(
            curve.concentrations.every((c) => c.isFinite && c >= 0),
            isTrue,
            reason: 'Non-finite/negative concentration on ${curve.groupId}',
          );
        }

        // Re-export keeps meta.version == 2 (independent of app 3.0.0-alpha.1)
        final reExported = store.exportAllDataJson();
        final decoded = jsonDecode(reExported) as Map<String, dynamic>;
        expect((decoded['meta'] as Map)['version'], 2);

        // Re-importing the normalized export into a clean store produces zero warnings/repairs
        final freshStore = EngineStore();
        await freshStore.init(
          presetDrugs: _loadCoreAndJournalPresets(),
          ddiConfigJson: loadBundledDdiConfigJsonSync(),
          loadBundledAssets: false,
        );
        final roundTrip = await freshStore.importAllDataJson(reExported);
        expect(roundTrip.doses, 8);
        expect(roundTrip.drugs, 3);
        expect(roundTrip.labs, 1);
        expect(roundTrip.repairedDrugs, 0);
        expect(roundTrip.skippedDrugs, 0);
        expect(roundTrip.skippedDoses, 0);
        expect(roundTrip.hasDiagnostics, isFalse);
      },
    );

    test(
      'migrates legacy v1 backup without meta (weight_kg + stringified calibration JSON)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init(
          presetDrugs: _loadCoreAndJournalPresets(),
          ddiConfigJson: loadBundledDdiConfigJsonSync(),
          loadBundledAssets: false,
        );

        final v1Payload = jsonEncode({
          'weight_kg': 62.5,
          'calibration': jsonEncode({
            'model': 'ou-kalman',
            'lab_results_json': jsonEncode([
              {
                'id': 'v1-lab-1',
                'time_h': 498500.0,
                'conc_value': 145.0,
                'unit': 'pg/mL',
                'group_id': 'E2',
              },
            ]),
          }),
          'events': [
            {
              'id': 'v1-dose-1',
              'route': 'injection',
              'ester': 'EV',
              'timeH': 498480.0,
              'doseMG': 5.0,
            },
          ],
        });

        final report = await store.importAllDataJson(v1Payload);
        expect(report.sourceVersion, 1);
        expect(report.doses, 1);
        expect(report.labs, 1);
        expect(store.weight, closeTo(62.5, 1e-6));
        expect(store.calibrationModel, CalibrationModelType.ouKalman);
        expect(store.labResults.length, 1);
        expect(store.doses.first.drugId, 'hrt_ev');
      },
    );

    test(
      'explicitly rejects future meta.version > 2 without mutating existing user state',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init(
          presetDrugs: _loadCoreAndJournalPresets(),
          ddiConfigJson: loadBundledDdiConfigJsonSync(),
          loadBundledAssets: false,
        );
        await store.setWeight(64.0);
        await store.addDose(
          const DoseRecord(
            doseId: 'existing-1',
            drugId: 'hrt_e2',
            doseAmount: 2.0,
            timestamp: 499000.0,
            route: 'oral',
          ),
        );

        final futureBackup = jsonEncode({
          'meta': {
            'version': 99,
            'exportedAt': '2030-01-01T00:00:00.000Z',
          },
          'weight': 90.0,
          'events': const [],
        });

        await expectLater(
          () => store.importAllDataJson(futureBackup),
          throwsA(
            isA<UnsupportedBackupVersionException>()
                .having((e) => e.foundVersion, 'foundVersion', 99)
                .having(
                  (e) => e.maxSupportedVersion,
                  'maxSupportedVersion',
                  EnginePersistence.maxSupportedBackupVersion,
                ),
          ),
        );

        // Existing user state remained untouched
        expect(store.weight, closeTo(64.0, 1e-6));
        expect(store.doses.length, 1);
        expect(store.doses.first.doseId, 'existing-1');
      },
    );

    test(
      'init() safely recovers legacy custom drugs and skips corrupt entries already stored in SharedPreferences',
      () async {
        SharedPreferences.setMockInitialValues({
          EnginePersistence.customDrugsStorageKey: jsonEncode([
            {'broken': true},
            {
              'drug_id': 'custom_persisted_legacy',
              'name': 'Persisted Legacy Drug',
              'parameters': {
                'half_life': 4.0,
                'ka': 1.0,
                'bioavailability': 0.8,
                'volume_of_distribution': 50.0,
              },
            },
          ]),
        });

        final store = EngineStore();
        await store.init(
          presetDrugs: _loadCoreAndJournalPresets(),
          ddiConfigJson: loadBundledDdiConfigJsonSync(),
          loadBundledAssets: false,
        );

        final recovered = store.getDrug('custom_persisted_legacy');
        expect(recovered, isNotNull);
        expect(recovered!.name, 'Persisted Legacy Drug');
        expect(recovered.modelType, ModelType.oneCompartment);
      },
    );
  });

  group('DDI provenance UI rendering', () {
    testWidgets(
      'expanding a DDI interaction card displays reviewed_at date and clinical sources',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription', 'china_class2'],
          }),
        });

        final ctrl = await tester.runAsync(() async {
          final c = ValenceAppController();
          await c.init(
            presetDrugs: _loadCoreAndJournalPresets(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          c.locale.setLocale(VlLocalePreference.zhCN);
          return c;
        });

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl!,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: InteractionsLookupSheet(ctrl: ctrl, inDesktopTab: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap the first collapsed DDI card to expand it
        final firstInteraction = ctrl.visibleDdiInteractions.first;
        final cfg = ctrl.engine.ddiConfig;
        final classMap = {for (final c in cfg.classes) c.id: c};
        final firstTitle =
            '${classMap[firstInteraction.a]!.labelForCode('zhCN')} + ${classMap[firstInteraction.b]!.labelForCode('zhCN')}';

        expect(find.text(firstTitle), findsWidgets);
        await tester.tap(find.text(firstTitle).first);
        await tester.pumpAndSettle();

        expect(find.text('最后复核：2026-12'), findsOneWidget);
        expect(find.textContaining('参考来源'), findsOneWidget);
      },
    );
  });
}
