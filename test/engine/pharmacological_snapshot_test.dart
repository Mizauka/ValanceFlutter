import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/engine_persistence.dart';
import 'package:valence_app/state/engine_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DoseRecord forward-compatible memberId', () {
    test('omits member_id from JSON when null or empty', () {
      const bare = DoseRecord(
        doseId: 'd-1',
        drugId: 'journal_caffeine',
        doseAmount: 100,
        timestamp: 500000,
        route: 'oral',
      );
      final bareJson = bare.toJson();
      expect(bareJson.containsKey('member_id'), isFalse);
      expect(DoseRecord.fromJson(bareJson).memberId, isNull);

      const emptyMember = DoseRecord(
        doseId: 'd-2',
        drugId: 'journal_caffeine',
        doseAmount: 100,
        timestamp: 500000,
        route: 'oral',
        memberId: '',
      );
      expect(emptyMember.toJson().containsKey('member_id'), isFalse);
    });

    test('round-trips non-empty memberId cleanly', () {
      const attributed = DoseRecord(
        doseId: 'd-3',
        drugId: 'journal_caffeine',
        doseAmount: 100,
        timestamp: 500000,
        route: 'oral',
        memberId: 'alter_alice',
      );
      final json = attributed.toJson();
      expect(json['member_id'], 'alter_alice');
      expect(DoseRecord.fromJson(json).memberId, 'alter_alice');
    });
  });

  group('PharmacologicalSnapshot cross-domain read-only port', () {
    test(
      'snapshotAt(epochH) exposes interpolated PK, PD, tolerance, DDI, and 24h doses & preserves memberId across backup round-trip',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init();
        expect(store.isReady, isTrue);

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final doseT = nowH - 2.0;

        await store.addDose(
          DoseRecord(
            doseId: 'dose-clonaz-1',
            drugId: 'journal_clonazepam',
            doseAmount: 1.0,
            timestamp: doseT,
            route: 'oral',
            memberId: 'member_host',
          ),
        );
        await store.addDose(
          DoseRecord(
            doseId: 'dose-alc-1',
            drugId: 'journal_alcohol',
            doseAmount: 28000.0, // 28 g in mg
            timestamp: doseT + 0.5,
            route: 'oral',
          ),
        );

        // Snapshot at peak window (+2h after dose)
        final peakSnap = store.snapshotAt(nowH);
        expect(peakSnap.epochH, closeTo(nowH, 1e-6));
        expect(peakSnap.concentrations, isNotEmpty);
        expect(peakSnap.activeEffects, isNotEmpty);
        expect(peakSnap.recentDosesWithin24h.length, 2);
        expect(
          peakSnap.recentDosesWithin24h
              .firstWhere((d) => d.doseId == 'dose-clonaz-1')
              .memberId,
          'member_host',
        );
        // Benzodiazepine + Alcohol triggers a high-risk DDI warning
        expect(peakSnap.hasHighRiskDdi, isTrue);
        expect(peakSnap.maxDdiSeverity, DdiSeverity.danger);

        final clonazEff = peakSnap.effectFor('journal_clonazepam');
        expect(clonazEff, isNotNull);
        expect(clonazEff!.intensity, greaterThan(0.1));
        expect(clonazEff.receptorR, inInclusiveRange(0.0, 1.0));

        // Snapshot well before any dose -> zero active effects, zero DDI, zero recent doses
        final beforeSnap = store.snapshotAt(doseT - 48.0);
        expect(beforeSnap.activeEffects, isEmpty);
        expect(beforeSnap.activeDdiWarnings, isEmpty);
        expect(beforeSnap.recentDosesWithin24h, isEmpty);

        // Full backup export & re-import preserves memberId and omits when null
        final exported = store.exportAllDataJson();
        final decoded = jsonDecode(exported) as Map<String, dynamic>;
        final events = decoded['events'] as List<dynamic>;
        final clonazEvent = events.firstWhere(
          (e) => (e as Map)['id'] == 'dose-clonaz-1',
        ) as Map;
        final alcEvent = events.firstWhere(
          (e) => (e as Map)['id'] == 'dose-alc-1',
        ) as Map;
        expect(clonazEvent['member_id'], 'member_host');
        expect(alcEvent.containsKey('member_id'), isFalse);

        // Re-import into a fresh EngineStore
        SharedPreferences.setMockInitialValues({});
        final restored = EngineStore();
        await restored.init();
        final counts = await restored.importAllDataJson(exported);
        expect(counts.doses, 2);
        final restoredClonaz = restored.doses.firstWhere(
          (d) => d.doseId == 'dose-clonaz-1',
        );
        expect(restoredClonaz.memberId, 'member_host');
      },
    );

    test(
      'surfaces M1 24h cumulative overdose loads, Lithium+LSD danger DDI, Risperidone+Alcohol unsafe DDI, and Carbamazepine occupancy',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init();
        expect(store.isReady, isTrue);

        // Verify dataset fixes flow all the way from ValenceDrugDataList -> EngineStore
        final carb = store.getDrug('journal_carbamazepin');
        expect(carb, isNotNull);
        expect(carb!.ddiClass, isNot('benzodiazepine'));
        expect(resolvePdMode(carb), PdMode.occupancy);

        final lithium = store.getDrug('journal_lithium');
        final risperidone = store.getDrug('journal_risperidone');
        expect(lithium?.ddiClass, 'lithium');
        expect(risperidone?.ddiClass, 'antipsychotic');

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await store.addDose(
          DoseRecord(
            doseId: 'd-li',
            drugId: 'journal_lithium',
            doseAmount: 900.0,
            timestamp: nowH - 2.0,
            route: 'oral',
            memberId: 'alter_a',
          ),
        );
        await store.addDose(
          DoseRecord(
            doseId: 'd-lsd',
            drugId: 'journal_lsd',
            doseAmount: 0.15,
            timestamp: nowH - 1.0,
            route: 'oral',
            memberId: 'alter_b',
          ),
        );
        // Heavy 24h clonazepam cumulative load -> danger overdose tier
        await store.addDose(
          DoseRecord(
            doseId: 'd-clz-heavy',
            drugId: 'journal_clonazepam',
            doseAmount: 6.0,
            timestamp: nowH - 0.5,
            route: 'oral',
            memberId: 'alter_a',
          ),
        );

        final snap = store.snapshotAt(nowH);
        expect(
          snap.activeDdiWarnings.any(
            (w) =>
                w.severity == DdiSeverity.danger &&
                ((w.classA == 'lithium' && w.classB == 'psychedelic') ||
                    (w.classA == 'psychedelic' && w.classB == 'lithium')),
          ),
          isTrue,
        );
        expect(snap.hasDangerDose, isTrue);
        expect(snap.hasElevatedHarmRisk, isTrue);
        expect(
          snap.dangerDoseLoads.any((p) => p.drugId == 'journal_clonazepam'),
          isTrue,
        );
        expect(snap.doseLoadFor('journal_clonazepam')?.totalInTierUnit, closeTo(6.0, 1e-6));
        expect(snap.recentDosesForMember('alter_a').length, 2);
        expect(snap.recentDosesForMember('alter_b').length, 1);

        // Verify Antipsychotic + Alcohol triggers unsafe DDI
        await store.clearAllDoses();
        await store.addDose(
          DoseRecord(
            doseId: 'd-risp',
            drugId: 'journal_risperidone',
            doseAmount: 2.0,
            timestamp: nowH - 1.0,
            route: 'oral',
          ),
        );
        await store.addDose(
          DoseRecord(
            doseId: 'd-alc',
            drugId: 'journal_alcohol',
            doseAmount: 25000.0,
            timestamp: nowH - 0.5,
            route: 'oral',
          ),
        );
        final rispSnap = store.snapshotAt(nowH);
        expect(
          rispSnap.activeDdiWarnings.any(
            (w) =>
                w.severity == DdiSeverity.unsafe &&
                ((w.classA == 'antipsychotic' && w.classB == 'alcohol_ghb') ||
                    (w.classA == 'alcohol_ghb' && w.classB == 'antipsychotic')),
          ),
          isTrue,
        );
      },
    );

    test(
      'EnginePersistence modular backup envelope supports extra sections without breaking core keys or import',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = EngineStore();
        await store.init();
        await store.addDose(
          const DoseRecord(
            doseId: 'd-core-1',
            drugId: 'journal_caffeine',
            doseAmount: 100.0,
            timestamp: 500000.0,
            route: 'oral',
          ),
        );

        final exported = store.exportAllDataJson(
          extraSections: {
            'feelings': [
              {'id': 'f-1', 'valence': 0.4},
            ],
            'plurality': {
              'members': [
                {'id': 'm-1', 'name': 'Host'},
              ],
            },
            // Attempted overwrite of reserved core key must be ignored
            'events': 'CORRUPTED',
          },
        );

        final decoded = jsonDecode(exported) as Map<String, dynamic>;
        expect(decoded['events'], isA<List>());
        expect((decoded['events'] as List).length, 1);

        final external = EnginePersistence.extractExternalBackupSections(
          decoded,
        );
        expect(external.keys, containsAll(['feelings', 'plurality']));
        expect(external.containsKey('events'), isFalse);
        expect(external.containsKey('meta'), isFalse);

        // Fresh EngineStore imports core medication backup cleanly ignoring extra sections
        SharedPreferences.setMockInitialValues({});
        final fresh = EngineStore();
        await fresh.init();
        final counts = await fresh.importAllDataJson(exported);
        expect(counts.doses, 1);
      },
    );
  });
}
