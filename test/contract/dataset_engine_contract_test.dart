import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:valence_app/engine/index.dart';

import '../support/drug_data_test_loader.dart';

/// Cross-package contract suite verifying that every single JSON dataset shipped
/// by `valence_drug_data_list` parses strictly through `valence_pkpd` with zero
/// silent fallback coercions and produces finite, non-negative PK simulations.
void main() {
  group('Cross-Package Contract: ValencePKPD × ValenceDrugDataList', () {
    test(
      'strict DrugRecord.fromRawJson parses all 8 drug datasets with valid PK bounds and zero silent fallbacks',
      () {
        final allAssetPaths = [
          ...ValenceDrugAssets.coreDrugAssets,
          ...ValenceDrugAssets.journalAssetsByGroupId.values,
        ];

        final seenIds = <String>{};
        final recordsByModel = <ModelType, DrugRecord>{};
        var totalParsed = 0;

        for (final assetPath in allAssetPaths) {
          final rawList = loadDrugDataListSync(assetPath);
          expect(rawList, isNotEmpty, reason: 'Empty asset: $assetPath');

          for (final raw in rawList) {
            final map = Map<String, dynamic>.from(raw as Map);
            // Default strict: true throws FormatException on any missing/bad field
            final rec = DrugRecord.fromRawJson(map);
            expect(rec.drugId, isNotEmpty);
            expect(rec.name, isNotEmpty);
            expect(rec.routes, isNotEmpty);
            expect(
              seenIds.add(rec.drugId),
              isTrue,
              reason: 'Duplicate drug_id across datasets: ${rec.drugId}',
            );

            if (!rec.trackedOnly && rec.modelType != ModelType.trackedOnly) {
              final vd = rec.parameters['volume_of_distribution'];
              expect(
                vd,
                isNotNull,
                reason: '${rec.drugId} missing volume_of_distribution',
              );
              expect(vd!, greaterThan(0), reason: '${rec.drugId} vd <= 0');

              if (rec.modelType == ModelType.multiCompartment) {
                for (final key in [
                  'k1_fast',
                  'k1_slow',
                  'hydrolysis_k2',
                  'formation_frac',
                  'depot_clearance',
                ]) {
                  expect(
                    rec.parameters[key],
                    greaterThan(0),
                    reason: '${rec.drugId} missing positive $key',
                  );
                }
              } else {
                expect(
                  rec.parameters['half_life'],
                  greaterThan(0),
                  reason: '${rec.drugId} half_life <= 0',
                );
                expect(
                  rec.parameters['ka'],
                  greaterThan(0),
                  reason: '${rec.drugId} ka <= 0',
                );
                expect(
                  rec.parameters['bioavailability'],
                  inExclusiveRange(0.0, 1.000001),
                  reason: '${rec.drugId} bioavailability out of (0, 1]',
                );
              }
            }

            recordsByModel.putIfAbsent(rec.modelType, () => rec);
            totalParsed++;
          }
        }

        expect(totalParsed, greaterThanOrEqualTo(2900));

        // Simulate one representative dose for every ModelType in the catalog
        for (final entry in recordsByModel.entries) {
          final drug = entry.value;
          final route = drug.routes.first.route;
          final out = simulatePk(
            doses: [
              DoseRecord(
                doseId: 'contract-${drug.drugId}',
                drugId: drug.drugId,
                doseAmount: 10.0,
                timestamp: 500000.0,
                route: route,
              ),
            ],
            drugsById: {drug.drugId: drug},
            weightKg: 60.0,
          );
          if (entry.key == ModelType.trackedOnly) {
            expect(out, isEmpty);
          } else {
            expect(
              out,
              isNotEmpty,
              reason: 'Simulation produced no curve for ${drug.drugId} (${entry.key})',
            );
            expect(
              out.first.concentrations.every((c) => c.isFinite && c >= 0),
              isTrue,
              reason: 'Non-finite or negative concentration for ${drug.drugId}',
            );
          }
        }
      },
    );

    test(
      'DDI JSON datasets are the sole SSOT, parse strictly, and cover every ddi_class referenced across all 8 drug files',
      () {
        // Confirm PKPD engine ships ZERO hardcoded DDI rules
        expect(DdiConfig.empty.isEmpty, isTrue);

        final mergedJson = loadBundledDdiConfigJsonSync();
        final config = DdiConfig.fromJson(mergedJson, strict: true);
        expect(config.classes.length, greaterThanOrEqualTo(16));
        expect(config.interactions.length, greaterThanOrEqualTo(54));
        for (final interaction in config.interactions) {
          expect(
            interaction.sources,
            isNotEmpty,
            reason:
                'DDI ${interaction.a} + ${interaction.b} missing clinical sources[]',
          );
          expect(
            interaction.reviewedAt,
            matches(RegExp(r'^\d{4}-\d{2}(-\d{2})?$')),
            reason:
                'DDI ${interaction.a} + ${interaction.b} missing valid reviewed_at',
          );
        }

        final knownClasses = {for (final c in config.classes) c.id};
        for (final assetPath in [
          ...ValenceDrugAssets.coreDrugAssets,
          ...ValenceDrugAssets.journalAssetsByGroupId.values,
        ]) {
          for (final raw in loadDrugDataListSync(assetPath)) {
            final rec = DrugRecord.fromRawJson(
              Map<String, dynamic>.from(raw as Map),
            );
            final cls = rec.ddiClass?.trim();
            if (cls != null && cls.isNotEmpty) {
              expect(
                knownClasses.contains(cls),
                isTrue,
                reason:
                    '${rec.drugId} references unknown DDI class "$cls" missing from DDI JSON SSOT',
              );
            }
          }
        }
      },
    );

    test(
      'data-driven dosage_tiers and lazy package insert shards parse cleanly across all 8 datasets',
      () {
        var dataTieredCount = 0;
        final byId = <String, DrugRecord>{};
        for (final assetPath in [
          ...ValenceDrugAssets.coreDrugAssets,
          ...ValenceDrugAssets.journalAssetsByGroupId.values,
        ]) {
          for (final raw in loadDrugDataListSync(assetPath)) {
            final rec = DrugRecord.fromRawJson(
              Map<String, dynamic>.from(raw as Map),
            );
            byId[rec.drugId] = rec;
            if (rec.dosageTiers != null) {
              dataTieredCount++;
              final dt = rec.dosageTiers!;
              expect(dt.light, greaterThan(0));
              expect(dt.common, greaterThanOrEqualTo(dt.light));
              expect(dt.strong, greaterThanOrEqualTo(dt.common));
              expect(dt.danger, greaterThan(dt.strong));
            }
          }
        }
        expect(dataTieredCount, greaterThan(750));

        // Spot-check calibrated HRT, OTC, and psychiatric clinical tiers
        expect(getDosageTiers(byId['hrt_e2'], 'oral')?.common, 2);
        expect(getDosageTiers(byId['hrt_e2'], 'patchApply')?.unit, 'µg/d');
        expect(getDosageTiers(byId['hrt_e2'], 'patchApply')?.common, 100);
        expect(getDosageTiers(byId['hrt_p4'], 'oral')?.common, 200);
        expect(getDosageTiers(byId['hrt_cpa'], 'oral')?.common, 12.5);
        expect(getDosageTiers(byId['journal_apap'], 'oral')?.danger, 4000);
        expect(
          evaluateDoseSeverity(
            900,
            getDosageTiers(byId['journal_lithium_carbonate'], 'oral')!,
          ).tier,
          DoseSeverityTier.common,
        );

        // Verify all 8 insert shards parse into non-empty DrugPackageInsert records
        var totalInserts = 0;
        for (final assetPath in ValenceDrugAssets.insertAssetsByShard.values) {
          final rel = ValenceDrugAssets.relativePath(assetPath);
          final file = File('../ValenceDrugDataList/$rel');
          expect(file.existsSync(), isTrue, reason: 'Missing $rel');
          final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
          for (final e in map.entries) {
            final ins = DrugPackageInsert.fromJson(
              e.key,
              Map<String, dynamic>.from(e.value as Map),
            );
            expect(ins.hasContent, isTrue, reason: 'Empty insert for ${e.key}');
            totalInserts++;
          }
        }
        expect(totalInserts, greaterThan(1000));
      },
    );
  });
}
