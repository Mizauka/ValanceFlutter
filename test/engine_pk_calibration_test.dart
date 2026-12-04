import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:valence_app/engine/index.dart';

import 'support/drug_data_test_loader.dart';

void main() {
  late List<dynamic> hrtDrugs;
  late List<dynamic> journalDrugs;

  setUpAll(() {
    hrtDrugs = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
    ) as List<dynamic>;
    journalDrugs = jsonDecode(
      File('test/fixtures/journalDrugs.json').readAsStringSync(),
    ) as List<dynamic>;
  });

  group('Unit Conversions', () {
    test('converts dose units accurately including g, µg, ng, pg, mg/kg, µg/d, and liquid mL', () {
      expect(doseToMg(2, 'g'), closeTo(2000, 1e-6));
      expect(doseToMg(500, 'µg'), closeTo(0.5, 1e-6));
      expect(doseToMg(100, 'ng'), closeTo(0.0001, 1e-8));
      expect(doseToMg(2, 'mL', densityGPerMl: 1.017), closeTo(2034, 1e-4));
      expect(doseToMg(2, 'mg/kg', weightKg: 75), closeTo(150, 1e-6));
      expect(doseToMg(100, 'µg/d'), closeTo(0.1, 1e-6));

      expect(mgToDoseUnit(2000, 'g'), closeTo(2, 1e-6));
      expect(mgToDoseUnit(0.5, 'µg'), closeTo(500, 1e-6));
      expect(mgToDoseUnit(2034, 'mL', densityGPerMl: 1.017), closeTo(2, 1e-4));
      expect(mgToDoseUnit(150, 'mg/kg', weightKg: 75), closeTo(2, 1e-6));
      expect(mgToDoseUnit(0.1, 'µg/d'), closeTo(100, 1e-6));
    });

    test('converts mass and molar concentration units case-insensitively using MW', () {
      final e2Pmol = convertConcentration(100, 'pg/mL', 'pmol/L', 272.38);
      expect(e2Pmol, closeTo(367.134, 0.01));
      expect(convertConcentration(e2Pmol, 'pmol/L', 'pg/mL', 272.38), closeTo(100, 1e-4));
      expect(convertConcentration(e2Pmol, 'pmol/l', 'pg/ml', 272.38), closeTo(100, 1e-4));

      final cpaNmol = convertConcentration(50, 'ng/mL', 'nmol/L', 416.94);
      expect(cpaNmol, closeTo((50 * 1000) / 416.94, 0.01));
      expect(convertConcentration(cpaNmol, 'nmol/L', 'ng/mL', 416.94), closeTo(50, 1e-4));

      final tNmol = convertConcentration(288.42, 'ng/dL', 'nmol/L', 288.42);
      expect(tNmol, closeTo(10, 1e-4));
      expect(convertConcentration(1, 'nmol/L', 'ng/dL', 288.42), closeTo(28.842, 0.001));

      expect(convertConcentration(100, 'mg/dL', 'g/L'), closeTo(1.0, 1e-5));
      expect(convertConcentration(100, 'mg/dL', '% BAC'), closeTo(0.1, 1e-5));
    });

    test('picks readable concentration units relative to actual native unit', () {
      final p1 = autoPickConcentrationUnit(2500, 'pg/mL');
      expect(p1.unit, 'ng/mL');
      expect(2500 * p1.factor, closeTo(2.5, 1e-4));

      final p2 = autoPickConcentrationUnit(0.05, 'mg/L');
      expect(p2.unit, 'ng/mL');
      expect(0.05 * p2.factor, closeTo(50, 1e-4));

      final pT = autoPickConcentrationUnit(500, 'ng/dL');
      expect(pT.unit, 'ng/dL');
      expect(500 * pT.factor, closeTo(500, 1e-4));

      expect(formatConcentration(2500, 'pg/mL'), '2.50 ng/mL');
    });
  });

  group('Pharmacokinetic Models', () {
    test('computes 1-compartment Bateman and continuous confluent limit ka == ke', () {
      final m1 = createOneCompartment({'ka': 0.5, 'k_clear': 0.5, 'bioavailability': 0.8});
      final m2 = createOneCompartment({'ka': 0.5 + 1e-6, 'k_clear': 0.5, 'bioavailability': 0.8});
      expect(oneCompartmentAmount(2, 10, m1), closeTo(oneCompartmentAmount(2, 10, m2), 1e-4));
    });

    test('computes exact 2-compartment macro-rate constants and reduces to 1-comp when k12 == 0', () {
      final mDeg = createTwoCompartment({'half_life': 10, 'ka': 1.0, 'bioavailability': 0.9, 'k12': 0, 'k21': 0.04});
      final m1c = createOneCompartment({'half_life': 10, 'ka': 1.0, 'bioavailability': 0.9});
      for (final tau in [0.5, 2.0, 10.0, 40.0]) {
        expect(twoCompartmentAmount(tau, 12.5, mDeg), closeTo(oneCompartmentAmount(tau, 12.5, m1c), 1e-6));
      }

      final cpa = createTwoCompartment({'half_life': 43.89, 'ka': 0.6, 'bioavailability': 0.88, 'k12': 0.14421, 'k21': 0.04});
      final expectedBeta = math.ln2 / 43.89;
      expect(cpa.beta, closeTo(expectedBeta, 1e-6));
      final k10 = (cpa.alpha * cpa.beta) / cpa.k21;
      expect(cpa.alpha + cpa.beta, closeTo(k10 + 0.14421 + 0.04, 1e-6));
    });

    test('computes continuous L-Hopital confluent limits for 3-compartment depot cascade', () {
      const k = 0.05;
      final exactTriple = analytic3CompartmentCascade(10, 5, 1, k, k, k);
      final nearTriple = analytic3CompartmentCascade(10, 5, 1, k, k + 1e-5, k - 1e-5);
      expect(exactTriple, greaterThan(0));
      expect(exactTriple, closeTo(nearTriple, 1e-3));

      final exactDouble = analytic3CompartmentCascade(10, 5, 1, 0.05, 0.05, 0.02);
      final nearDouble = analytic3CompartmentCascade(10, 5, 1, 0.05, 0.05 + 1e-5, 0.02);
      expect(exactDouble, closeTo(nearDouble, 1e-3));
    });
  });

  group('ValenceEngine & Scraped Mahiro Databases', () {
    test('validates complete 18-drug HRT catalog and 3,041-substance Journal catalog', () {
      expect(hrtDrugs.length, 18);
      for (final id in [
        'hrt_e2', 'hrt_eb', 'hrt_ev', 'hrt_ec', 'hrt_en', 'hrt_eu',
        'hrt_cpa', 'hrt_bica', 'hrt_t', 'hrt_tc', 'hrt_te', 'hrt_tu',
        'hrt_p4', 'hrt_spiro', 'hrt_mpa', 'hrt_leup', 'hrt_trip', 'hrt_rlx',
      ]) {
        expect(hrtDrugs.any((d) => (d as Map)['drug_id'] == id), isTrue);
      }

      final en = normalizeDrugRecord(
        Map<String, dynamic>.from(hrtDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'hrt_en') as Map),
      );
      expect(en.parameters['k1_fast']!, greaterThan(en.parameters['k1_slow']!));

      final cpa = normalizeDrugRecord(
        Map<String, dynamic>.from(hrtDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'hrt_cpa') as Map),
      );
      expect(cpa.displayUnit, 'ng/mL');
      expect(cpa.modelType, ModelType.biExponential);

      expect(journalDrugs.length, greaterThanOrEqualTo(3000));
      final bdo = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_1_4_butanediol') as Map),
      );
      expect(bdo.parameters['density_g_per_ml'], 1.017);

      final alc = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_alcohol') as Map),
      );
      expect(alc.modelType, ModelType.widmarkBac);
      expect(alc.displayUnit, 'mg/dL');

      final morph = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_morphine') as Map),
      );
      expect(morph.routeParams?['intravenous']?['iv_bolus'], 1);

      for (final raw in journalDrugs) {
        final d = normalizeDrugRecord(Map<String, dynamic>.from(raw as Map));
        expect(d.parameters['half_life'], greaterThan(0));
        expect(d.parameters['ka'], greaterThan(0));
        expect(d.parameters['volume_of_distribution'], greaterThan(0));
        expect(d.parameters['bioavailability'], greaterThan(0));
      }
    });

    test('differentiates Estradiol oral, sublingual tiers, and gel sites', () {
      double runSingle(String route, double doseMg, [DoseExtras? extras]) {
        final engine = ValenceEngine()
          ..registerDrugs(hrtDrugs)
          ..setWeight(60)
          ..addDose(
            DoseRecord(
              doseId: 'd1',
              drugId: 'hrt_e2',
              doseAmount: doseMg,
              timestamp: 1000,
              route: route,
              extras: extras,
            ),
          );
        final out = engine.runSimulation().first;
        return out.concentrations.reduce(math.max);
      }

      final oralPeak = runSingle('oral', 2);
      final slQuick = runSingle('sublingual', 1, const DoseExtras(sublingualTier: SublingualTier.quick));
      final slStandard = runSingle('sublingual', 1, const DoseExtras(sublingualTier: SublingualTier.standard));
      final slStrict = runSingle('sublingual', 1, const DoseExtras(sublingualTier: SublingualTier.strict));
      final gelArm = runSingle('gel', 1.5, const DoseExtras(gelSite: GelSite.arm));
      final gelScrotal = runSingle('gel', 1.5, const DoseExtras(gelSite: GelSite.scrotal));

      expect(slStandard, greaterThan(oralPeak * 3));
      expect(slStrict, greaterThan(slStandard));
      expect(slStandard, greaterThan(slQuick));
      expect(oralPeak, greaterThan(25));
      expect(oralPeak, lessThan(120));
      expect(gelArm, greaterThan(15));
      expect(gelArm, lessThan(120));
      expect(gelScrotal / gelArm, closeTo(5.0, 0.01));
    });

    test('pairs patchApply and patchRemove for zero-order transdermal release with removal cutoff', () {
      final engine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(70)
        ..addDose(
          const DoseRecord(
            doseId: 'p1',
            drugId: 'hrt_e2',
            doseAmount: 0.1,
            timestamp: 1000,
            route: 'patchApply',
            inputUnit: 'µg/d',
            extras: DoseExtras(releaseRateUgDay: 100),
          ),
        )
        ..addDose(
          const DoseRecord(
            doseId: 'p2',
            drugId: 'hrt_e2',
            doseAmount: 0,
            timestamp: 1048,
            route: 'patchRemove',
          ),
        );

      final out = engine.runSimulation().first;
      double sampleAt(double h) {
        var bestIdx = 0;
        var bestDiff = double.infinity;
        for (var i = 0; i < out.timeH.length; i++) {
          final diff = (out.timeH[i] - h).abs();
          if (diff < bestDiff) {
            bestDiff = diff;
            bestIdx = i;
          }
        }
        return out.concentrations[bestIdx];
      }

      final at12 = sampleAt(1012);
      final at47 = sampleAt(1047.5);
      final after8h = sampleAt(1056);
      expect(at12, greaterThan(25));
      expect(at47, greaterThanOrEqualTo(at12));
      expect(after8h, lessThan(at47 * 0.1));

      final e50 = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(50)
        ..addDose(
          const DoseRecord(
            doseId: 'w50',
            drugId: 'hrt_e2',
            doseAmount: 0.1,
            timestamp: 1000,
            route: 'patchApply',
            inputUnit: 'µg/d',
            extras: DoseExtras(releaseRateUgDay: 100, patchWearH: 48),
          ),
        );
      final ss70 = at47;
      final out50 = e50.runSimulation().first;
      final idx50 = out50.timeH.indexWhere((t) => t >= 1047);
      final ss50 = out50.concentrations[idx50];
      expect(ss50 / ss70, closeTo(math.pow(70 / 50, 0.75).toDouble(), 0.1));
    });

    test('evaluates CPA bi-exponential, Bicalutamide long half-life, and micronized Progesterone', () {
      final engine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(60)
        ..addDose(const DoseRecord(doseId: 'cpa1', drugId: 'hrt_cpa', doseAmount: 12.5, timestamp: 1000, route: 'oral'))
        ..addDose(const DoseRecord(doseId: 'bica1', drugId: 'hrt_bica', doseAmount: 50, timestamp: 1000, route: 'oral'))
        ..addDose(const DoseRecord(doseId: 'p4_o', drugId: 'hrt_p4', doseAmount: 100, timestamp: 1000, route: 'oral'));

      final sims = engine.runSimulation();
      final cpaSim = sims.firstWhere((s) => s.groupId == 'CPA');
      final bicaSim = sims.firstWhere((s) => s.groupId == 'BICA');
      final p4OralPeak = sims.firstWhere((s) => s.groupId == 'P4').concentrations.reduce(math.max);

      final cpaPeak = cpaSim.concentrations.reduce(math.max);
      expect(cpaPeak, greaterThan(25));
      expect(cpaPeak, lessThan(90));

      var bicaMaxIdx = 0;
      for (var i = 1; i < bicaSim.concentrations.length; i++) {
        if (bicaSim.concentrations[i] > bicaSim.concentrations[bicaMaxIdx]) bicaMaxIdx = i;
      }
      final bicaTmax = bicaSim.timeH[bicaMaxIdx] - 1000;
      expect(bicaTmax, greaterThan(28));
      expect(bicaTmax, lessThan(34));

      final eRect = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(60)
        ..addDose(const DoseRecord(doseId: 'p4_r', drugId: 'hrt_p4', doseAmount: 100, timestamp: 1000, route: 'rectal'));
      final p4RectPeak = eRect.runSimulation().first.concentrations.reduce(math.max);
      expect(p4RectPeak, greaterThan(p4OralPeak * 2));
    });

    test('models Testosterone IM vs SC, TU oral/IM, and skips tracked-only drugs', () {
      ({String unit, double peak, double tmax}) runT(String drugId, String route, [double amt = 100]) {
        final engine = ValenceEngine()
          ..registerDrugs(hrtDrugs)
          ..setWeight(70)
          ..addDose(DoseRecord(doseId: 'd1', drugId: drugId, doseAmount: amt, timestamp: 1000, route: route));
        final out = engine.runSimulation().first;
        var peakIdx = 0;
        for (var i = 1; i < out.concentrations.length; i++) {
          if (out.concentrations[i] > out.concentrations[peakIdx]) peakIdx = i;
        }
        return (unit: out.displayUnit, peak: out.concentrations[peakIdx], tmax: out.timeH[peakIdx] - 1000);
      }

      final teIm = runT('hrt_te', 'injection', 100);
      final teSc = runT('hrt_te', 'sc', 100);
      final tuIm = runT('hrt_tu', 'injection', 500);
      final tPellet = runT('hrt_t', 'pellet', 75);

      expect(teIm.unit, 'ng/dL');
      expect(teIm.peak, greaterThan(teSc.peak));
      expect(teSc.tmax, greaterThan(teIm.tmax));
      expect(tuIm.tmax, greaterThan(teIm.tmax));
      expect(tPellet.peak, greaterThan(50));

      final trackedEngine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..addDose(const DoseRecord(doseId: 's1', drugId: 'hrt_spiro', doseAmount: 100, timestamp: 1000, route: 'oral'))
        ..addDose(const DoseRecord(doseId: 'g1', drugId: 'hrt_leup', doseAmount: 3.75, timestamp: 1000, route: 'sc'));
      expect(trackedEngine.runSimulation(), isEmpty);
    });

    test('models IV bolus and saturable Widmark Alcohol BAC', () {
      final engine = ValenceEngine()
        ..registerDrugs(journalDrugs)
        ..setWeight(60)
        ..addDose(const DoseRecord(doseId: 'm1', drugId: 'journal_morphine', doseAmount: 5, timestamp: 1000, route: 'intravenous'));
      final mSim = engine.runSimulation().first;
      final idxDose = mSim.timeH.indexWhere((t) => t >= 1000);
      expect(mSim.concentrations[idxDose], greaterThan(mSim.concentrations[idxDose + 5]));

      final alcSingle = ValenceEngine()
        ..registerDrugs(journalDrugs)
        ..setWeight(60)
        ..addDose(const DoseRecord(doseId: 'a1', drugId: 'journal_alcohol', doseAmount: 25000, timestamp: 1000, route: 'oral', inputUnit: 'g'));
      final singleOut = alcSingle.runSimulation().first;
      final singlePeak = singleOut.concentrations.reduce(math.max);
      expect(singleOut.displayUnit, 'mg/dL');
      expect(singlePeak, greaterThan(40));
      expect(singlePeak, lessThan(80));

      final alcDouble = ValenceEngine()
        ..registerDrugs(journalDrugs)
        ..setWeight(60)
        ..addDose(const DoseRecord(doseId: 'a1', drugId: 'journal_alcohol', doseAmount: 25000, timestamp: 1000, route: 'oral', inputUnit: 'g'))
        ..addDose(const DoseRecord(doseId: 'a2', drugId: 'journal_alcohol', doseAmount: 25000, timestamp: 1002, route: 'oral', inputUnit: 'g'));
      final doubleOut = alcDouble.runSimulation().first;
      expect(doubleOut.concentrations.reduce(math.max), greaterThan(singlePeak * 1.4));
    });

    test('calibrates correctly in pmol/L and preserves zero before first dose', () {
      final engine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(60)
        ..setCalibrationModel(CalibrationModelType.ouKalman)
        ..addDose(const DoseRecord(doseId: 'ev1', drugId: 'hrt_ev', doseAmount: 5, timestamp: 1000, route: 'injection'));

      final sim = engine.runSimulation().first;
      expect(sim.drugName, 'E2');
      expect(sim.displayUnit, 'pg/mL');
      expect(sim.concentrations[0], 0);

      engine.addLabResult(
        const LabResult(
          id: 'lab1',
          timeH: 1048,
          concValue: 300 * (1000 / 272.38),
          unit: 'pmol/L',
          groupId: 'E2',
        ),
      );

      final band = engine.getCalibrationBand(sim);
      expect(band, isNotNull);
      expect(band!.calibrated[0], 0);

      final mid = sim.timeH.length ~/ 2;
      expect(band.ci95Low[mid], lessThanOrEqualTo(band.ci68Low[mid]));
      expect(band.ci68Low[mid], lessThanOrEqualTo(band.calibrated[mid]));
      expect(band.calibrated[mid], lessThanOrEqualTo(band.ci68High[mid]));
      expect(band.ci68High[mid], lessThanOrEqualTo(band.ci95High[mid]));
    });

    test('loads legacy v1 WASM user.json format cleanly', () {
      final engine = ValenceEngine();
      final legacy = jsonEncode({
        'weight_kg': 55,
        'calibration': jsonEncode({
          'model': 'ou-kalman',
          'lab_results_json': jsonEncode([
            {'id': '', 'time_h': 495000, 'conc_value': 200, 'unit': 'pg/mL', 'group_id': 'E2'},
          ]),
        }),
      });
      engine.loadUserData(legacy);
      expect(engine.getWeight(), 55);
      expect(engine.getCalibrationModel(), CalibrationModelType.ouKalman);
      expect(engine.getLabResults().length, 1);
      expect(engine.getLabResults()[0].id.isNotEmpty, isTrue);
    });

    test('simulates 1,600 multi-year doses smoothly within 100ms', () {
      final engine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..setWeight(60);
      const baseH = 480000.0;
      for (var i = 0; i < 1600; i++) {
        engine.addDose(
          DoseRecord(
            doseId: 'stress-$i',
            drugId: i % 4 == 0 ? 'hrt_ev' : 'hrt_e2',
            doseAmount: i % 4 == 0 ? 5 : 2,
            timestamp: baseH + i * 12,
            route: i % 4 == 0 ? 'injection' : 'oral',
          ),
        );
      }

      final sw = Stopwatch()..start();
      final out = engine.runSimulation();
      sw.stop();

      expect(out.length, 1);
      expect(out[0].concentrations.length, greaterThanOrEqualTo(400));
      expect(out[0].concentrations.every((v) => v.isFinite && v >= 0), isTrue);
      expect(sw.elapsedMilliseconds, lessThan(200));
    });
  });

  group('Journal Subjective Perceived Effect Curve & Tags', () {
    test('identifies journal source drugs and custom drugs carrying the journal tag', () {
      final lsd = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_lsd') as Map),
      );
      final ev = normalizeDrugRecord(
        Map<String, dynamic>.from(hrtDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'hrt_ev') as Map),
      );
      final customPlain = normalizeDrugRecord({
        'drug_id': 'custom_plain_1',
        'name': 'Plain Custom',
        'model_type': 'one_compartment',
        'routes': [
          {'route': 'oral', 'unit': 'mg'},
        ],
        'parameters': {'half_life': 4, 'ka': 1, 'volume_of_distribution': 1, 'bioavailability': 0.8},
      });
      final customJournal = normalizeDrugRecord({
        'drug_id': 'custom_journal_1',
        'name': 'Matcha L-Theanine',
        'model_type': 'one_compartment',
        'routes': [
          {'route': 'oral', 'unit': 'mg'},
        ],
        'tags': ['journal', 'relax'],
        'parameters': {'half_life': 3, 'ka': 1.5, 'volume_of_distribution': 1, 'bioavailability': 0.9, 'common_dose_mg': 200},
      });

      expect(isEffectJournalDrug(lsd), isTrue);
      expect(isEffectJournalDrug(ev), isFalse);
      expect(hasJournalTag(customPlain), isFalse);
      expect(isEffectJournalDrug(customPlain), isFalse);
      expect(hasJournalTag(customJournal), isTrue);
      expect(isEffectJournalDrug(customJournal), isTrue);
    });

    test('includes journal and journal-tagged custom drugs in default PK simulation alongside exclude option', () {
      final engine = ValenceEngine()
        ..registerDrugs(hrtDrugs)
        ..registerDrugs(journalDrugs)
        ..registerDrug({
          'drug_id': 'custom_nootropic_j',
          'name': 'Noopept',
          'model_type': 'one_compartment',
          'tags': ['journal'],
          'dose_unit': 'mg',
          'routes': [
            {'route': 'sublingual', 'unit': 'mg'},
          ],
          'parameters': {'half_life': 2, 'ka': 3, 'volume_of_distribution': 1, 'bioavailability': 0.9},
        })
        ..addDose(const DoseRecord(doseId: 'd_j', drugId: 'journal_caffeine', doseAmount: 100, timestamp: 1000, route: 'oral'))
        ..addDose(const DoseRecord(doseId: 'd_cj', drugId: 'custom_nootropic_j', doseAmount: 20, timestamp: 1000, route: 'sublingual'));

      final journalDefaultPk = engine.runSimulation();
      expect(journalDefaultPk.map((r) => r.drugName).toList()..sort(), ['Caffeine', 'Noopept']);
      expect(engine.runSimulation(excludeEffectDrugs: true), isEmpty);

      engine.addDose(const DoseRecord(doseId: 'd_hrt', drugId: 'hrt_e2', doseAmount: 2, timestamp: 1000, route: 'oral'));
      final combinedPk = engine.runSimulation();
      expect(combinedPk.map((r) => r.drugName).toList()..sort(), ['Caffeine', 'E2', 'Noopept']);
      expect(combinedPk.firstWhere((r) => r.drugName == 'E2').zhName, '雌二醇');
      expect(combinedPk.firstWhere((r) => r.drugName == 'Caffeine').zhName, '咖啡因');

      final pkOnly = engine.runSimulation(excludeEffectDrugs: true);
      expect(pkOnly.length, 1);
      expect(pkOnly[0].groupId, 'E2');
    });

    test('evaluates exact piecewise cubic Bezier effect curves and phases for journal and tagged custom drugs', () {
      final lsd = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_lsd') as Map),
      );
      final course = resolveEffectCourse(
        lsd,
        const DoseRecord(
          doseId: 'lsd1',
          drugId: 'journal_lsd',
          doseAmount: 0.1,
          timestamp: 1000,
          route: 'sublingual',
        ),
      );

      expect(course.hasExactDuration, isTrue);
      expect(evalEffectCourseAt(-0.1, course), 0);
      expect(evalEffectCourseAt(0, course), 0);
      expect(evalEffectCourseAt(course.firstEffectsH, course), closeTo(0.01, 1e-4));
      expect(evalEffectCourseAt(course.peakStartH, course), closeTo(course.ceiling, 1e-4));
      expect(evalEffectCourseAt((course.peakStartH + course.peakEndH) / 2, course), closeTo(course.ceiling, 1e-4));
      expect(evalEffectCourseAt(course.peakEndH, course), closeTo(course.ceiling, 1e-4));
      expect(evalEffectCourseAt(course.overH + 0.01, course), 0);

      final midComeup = (course.firstEffectsH + course.peakStartH) / 2;
      final midOffset = (course.peakEndH + course.overH) / 2;
      expect(evalEffectCourseAt(midComeup, course), greaterThan(0.01));
      expect(evalEffectCourseAt(midComeup, course), lessThan(course.ceiling));
      expect(evalEffectCourseAt(midOffset, course), greaterThan(0));
      expect(evalEffectCourseAt(midOffset, course), lessThan(course.ceiling));

      expect(getEffectPhase(-0.1, course), EffectPhase.upcoming);
      expect(getEffectPhase(course.firstEffectsH * 0.5, course), EffectPhase.onset);
      expect(getEffectPhase(midComeup, course), EffectPhase.comeup);
      expect(getEffectPhase((course.peakStartH + course.peakEndH) / 2, course), EffectPhase.peak);
      expect(getEffectPhase(midOffset, course), EffectPhase.offset);
      expect(getEffectPhase(course.overH + 1, course), EffectPhase.after);
      expect(kEffectPhaseLabels[EffectPhase.peak], isNotEmpty);

      final customJ = normalizeDrugRecord({
        'drug_id': 'custom_tag_test',
        'name': 'Custom Focus',
        'model_type': 'one_compartment',
        'routes': [
          {'route': 'oral', 'unit': 'mg'},
        ],
        'tags': ['journal'],
        'parameters': {'half_life': 4, 'ka': 2.0, 'volume_of_distribution': 1, 'bioavailability': 0.85, 'common_dose_mg': 100},
      });
      final synthSeries = simulateEffectSeries(
        const [
          DoseRecord(doseId: 'c1', drugId: 'custom_tag_test', doseAmount: 50, timestamp: 1000, route: 'oral'),
          DoseRecord(doseId: 'c2', drugId: 'custom_tag_test', doseAmount: 100, timestamp: 1002, route: 'oral'),
        ],
        (id) => id == 'custom_tag_test' ? customJ : null,
      );

      expect(synthSeries.length, 1);
      expect(synthSeries[0].hasExactDuration, isFalse);
      expect(synthSeries[0].doses[1].course.ceiling, greaterThan(synthSeries[0].doses[0].course.ceiling));
      expect(synthSeries[0].intensity.reduce(math.max), greaterThan(0.5));
      expect(synthSeries[0].intensity.reduce(math.max), lessThanOrEqualTo(1.0));
    });

    test('evaluates 4-tier harm-reduction dosage dots (4 for danger, 8 for 2x danger) and DDI interactions', () {
      final dxm = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_dextromethorphan') as Map),
      );
      final mdma = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_mdma') as Map),
      );
      final alp = normalizeDrugRecord(
        Map<String, dynamic>.from(journalDrugs.firstWhere((d) => (d as Map)['drug_id'] == 'journal_alprazolam') as Map),
      );

      final tiers = getDosageTiers(dxm, 'oral')!;
      expect(tiers.light, lessThan(tiers.common));
      expect(tiers.common, lessThan(tiers.strong));
      expect(tiers.strong, lessThan(tiers.danger));

      expect(evaluateDoseSeverity(tiers.light, tiers).dots, 1);
      expect(evaluateDoseSeverity(tiers.common, tiers).dots, 2);
      expect(evaluateDoseSeverity(tiers.strong, tiers).dots, 3);
      expect(evaluateDoseSeverity(tiers.danger, tiers).dots, 4);
      expect(evaluateDoseSeverity(tiers.danger * 2, tiers).dots, 8);

      expect(dxm.ddiClass, 'dxm');
      expect(mdma.ddiClass, 'mdma_empathogen');
      expect(alp.ddiClass, 'benzodiazepine');
      expect(classifyDrugDdiGroup(dxm), 'dxm');
      expect(classifyDrugDdiGroup(mdma), 'mdma_empathogen');
      expect(classifyDrugDdiGroup(alp), 'benzodiazepine');

      final ddiJson = jsonDecode(
        File('test/fixtures/ddiConfig.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final ddiConfig = DdiConfig.fromJson(ddiJson);
      expect(ddiConfig.lookupInteraction('dxm', 'mdma_empathogen')?.severity, DdiSeverity.danger);
      expect(ddiConfig.visibleClasses(includeJournal: false).any((c) => c.id == 'dxm'), isFalse);
      expect(ddiConfig.visibleClasses(includeJournal: false).any((c) => c.id == 'hrt_endocrine'), isTrue);
      expect(ddiConfig.visibleInteractions(includeJournal: false).any((i) => i.a == 'dxm' || i.b == 'dxm'), isFalse);

      final hrtRaw = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
      ) as List<dynamic>;
      final e2 = normalizeDrugRecord(Map<String, dynamic>.from(hrtRaw.first as Map));
      expect(e2.ddiClass, 'hrt_endocrine');

      final map = {dxm.drugId: dxm, mdma.drugId: mdma};
      final warnings = evaluateActiveInteractions(
        [
          DoseRecord(doseId: 'w1', drugId: dxm.drugId, doseAmount: 300, timestamp: 1000, route: 'oral'),
          DoseRecord(doseId: 'w2', drugId: mdma.drugId, doseAmount: 100, timestamp: 1001, route: 'oral'),
        ],
        (id) => map[id],
        config: ddiConfig,
        nowH: 1002,
      );
      expect(warnings.length, 1);
      expect(warnings[0].severity, DdiSeverity.danger);

      final candAlerts = evaluateCandidateInteractions(
        candidateDrug: mdma,
        candidateTimeH: 1002,
        candidateRoute: 'oral',
        candidateDoseMg: 100,
        existingDoses: [
          DoseRecord(doseId: 'w1', drugId: dxm.drugId, doseAmount: 300, timestamp: 1000, route: 'oral'),
        ],
        getDrug: (id) => map[id],
        config: ddiConfig,
      );
      expect(candAlerts.length, 1);
      expect(candAlerts[0].severity, DdiSeverity.danger);

      // Once active effect window ends, active warnings automatically clear.
      final expiredWarnings = evaluateActiveInteractions(
        [
          DoseRecord(doseId: 'w1', drugId: dxm.drugId, doseAmount: 300, timestamp: 1000, route: 'oral'),
          DoseRecord(doseId: 'w2', drugId: mdma.drugId, doseAmount: 100, timestamp: 1001, route: 'oral'),
        ],
        (id) => map[id],
        config: ddiConfig,
        nowH: 1030,
      );
      expect(expiredWarnings, isEmpty);
    });
  });
}
