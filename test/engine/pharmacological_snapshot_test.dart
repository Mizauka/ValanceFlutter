import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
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
  });
}
