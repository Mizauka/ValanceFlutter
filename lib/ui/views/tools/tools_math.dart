import 'dart:math' as math;

import '../../../engine/index.dart';

// ---------------------------------------------------------------------------
// 1. Half-life decay math
// ---------------------------------------------------------------------------

double eliminationRateFromHalfLife(double halfLifeH) {
  if (!halfLifeH.isFinite || halfLifeH <= 0) return 0.0;
  return math.ln2 / halfLifeH;
}

double remainingAfterHours({
  required double initialDoseMg,
  required double halfLifeH,
  required double elapsedH,
}) {
  if (initialDoseMg <= 0 || halfLifeH <= 0 || elapsedH < 0) return 0.0;
  final ke = eliminationRateFromHalfLife(halfLifeH);
  return initialDoseMg * math.exp(-ke * elapsedH);
}

double hoursToFraction({
  required double halfLifeH,
  required double targetFraction,
}) {
  if (halfLifeH <= 0 || targetFraction <= 0 || targetFraction >= 1.0) {
    return 0.0;
  }
  return -halfLifeH * (math.log(targetFraction) / math.ln2);
}

List<({double hour, double amount})> buildHalfLifeCurve({
  required double initialDoseMg,
  required double halfLifeH,
  int steps = 60,
}) {
  if (initialDoseMg <= 0 || halfLifeH <= 0) return const [];
  final horizonH = halfLifeH * 6.0;
  return List.generate(steps, (i) {
    final h = (i / (steps - 1)) * horizonH;
    return (
      hour: h,
      amount: remainingAfterHours(
        initialDoseMg: initialDoseMg,
        halfLifeH: halfLifeH,
        elapsedH: h,
      ),
    );
  }, growable: false);
}

// ---------------------------------------------------------------------------
// 2. Repeated-dose steady state math
// ---------------------------------------------------------------------------

class SteadyStateResult {
  const SteadyStateResult({
    required this.ke,
    required this.accumulationR,
    required this.peakTroughRatio,
    required this.peakBodyMg,
    required this.troughBodyMg,
    required this.avgBodyMg,
    required this.timeTo90H,
    required this.timeTo97H,
    required this.loadingDoseRefMg,
    required this.trajectory,
  });

  final double ke;
  final double accumulationR;
  final double peakTroughRatio;
  final double peakBodyMg;
  final double troughBodyMg;
  final double avgBodyMg;
  final double timeTo90H;
  final double timeTo97H;
  final double loadingDoseRefMg;
  final List<({double hour, double amount})> trajectory;
}

SteadyStateResult computeSteadyState({
  required double doseMg,
  required double intervalH,
  required double halfLifeH,
  double bioavailability = 1.0,
}) {
  if (doseMg <= 0 || intervalH <= 0 || halfLifeH <= 0) {
    return const SteadyStateResult(
      ke: 0,
      accumulationR: 1,
      peakTroughRatio: 1,
      peakBodyMg: 0,
      troughBodyMg: 0,
      avgBodyMg: 0,
      timeTo90H: 0,
      timeTo97H: 0,
      loadingDoseRefMg: 0,
      trajectory: [],
    );
  }
  final f = bioavailability.clamp(0.01, 1.0);
  final ke = math.ln2 / halfLifeH;
  final decayPerInterval = math.exp(-ke * intervalH);
  final r = 1.0 / math.max(1e-6, 1.0 - decayPerInterval);
  final peak = f * doseMg * r;
  final trough = peak * decayPerInterval;
  final avg = (f * doseMg) / (ke * intervalH);
  final ratio = decayPerInterval > 1e-9 ? (1.0 / decayPerInterval) : 999.0;
  final t90 = 3.321928 * halfLifeH;
  final t97 = 5.0 * halfLifeH;
  final loading = doseMg * r;

  // Multi-dose sawtooth trajectory up to max(6 * t1/2, 6 * tau)
  final totalHours = math.max(halfLifeH * 5.5, intervalH * 6.0);
  final doseCount = math.min(48, (totalHours / intervalH).ceil() + 1);
  final pts = <({double hour, double amount})>[];
  const samples = 120;
  for (var i = 0; i < samples; i++) {
    final t = (i / (samples - 1)) * totalHours;
    var amt = 0.0;
    for (var n = 0; n < doseCount; n++) {
      final td = n * intervalH;
      if (td > t) break;
      amt += f * doseMg * math.exp(-ke * (t - td));
    }
    pts.add((hour: t, amount: amt));
  }

  return SteadyStateResult(
    ke: ke,
    accumulationR: r,
    peakTroughRatio: ratio,
    peakBodyMg: peak,
    troughBodyMg: trough,
    avgBodyMg: avg,
    timeTo90H: t90,
    timeTo97H: t97,
    loadingDoseRefMg: loading,
    trajectory: pts,
  );
}

// ---------------------------------------------------------------------------
// 3. Post-injection ester simulator (powered by ValencePKPD)
// ---------------------------------------------------------------------------

class InjectionSimulationSummary {
  const InjectionSimulationSummary({
    required this.timeDays,
    required this.concentrations,
    required this.unit,
    required this.peak,
    required this.trough,
    required this.mean,
    required this.tMaxDays,
  });

  final List<double> timeDays;
  final List<double> concentrations;
  final String unit;
  final double peak;
  final double trough;
  final double mean;
  final double tMaxDays;
}

InjectionSimulationSummary? simulateInjectableEster({
  required DrugRecord ester,
  required List<DrugRecord> allDrugs,
  required double doseMg,
  required double intervalDays,
  required double weightKg,
  required bool steadyState,
}) {
  if (doseMg <= 0 || intervalDays <= 0 || weightKg <= 0) return null;
  final byId = <String, DrugRecord>{for (final d in allDrugs) d.drugId: d};
  byId[ester.drugId] = ester;
  final route = ester.routes.any((r) => r.route.toLowerCase() == 'injection')
      ? 'injection'
      : (ester.routes.any((r) => r.route.toLowerCase() == 'im')
            ? 'im'
            : ester.routes.first.route);

  final intervalH = intervalDays * 24.0;
  final cycles = steadyState
      ? math.max(8, (120.0 / intervalDays).ceil().clamp(8, 24))
      : 1;
  final doses = <DoseRecord>[
    for (var i = 0; i < cycles; i++)
      DoseRecord(
        doseId: 'sim-inj-$i',
        drugId: ester.drugId,
        doseAmount: doseMg,
        timestamp: i * intervalH,
        route: route,
        inputUnit: 'mg',
      ),
  ];

  final outputs = simulatePk(
    doses: doses,
    drugsById: byId,
    weightKg: weightKg,
  );
  if (outputs.isEmpty) return null;
  final out = outputs.first;
  if (out.timeH.isEmpty || out.concentrations.isEmpty) return null;

  final windowStartH = steadyState ? (cycles - 1) * intervalH : 0.0;
  final windowEndH = steadyState
      ? cycles * intervalH
      : math.max(intervalH * 2.0, 14.0 * 24.0);
  const sampleCount = 72;
  final days = <double>[];
  final concs = <double>[];
  var peak = 0.0;
  var trough = double.infinity;
  var sum = 0.0;
  var tMaxDays = 0.0;

  for (var i = 0; i < sampleCount; i++) {
    final tH =
        windowStartH + (i / (sampleCount - 1)) * (windowEndH - windowStartH);
    final c = interpolateConcentration(out.timeH, out.concentrations, tH) ?? 0.0;
    final relDay = (tH - windowStartH) / 24.0;
    days.add(relDay);
    concs.add(c);
    if (c > peak) {
      peak = c;
      tMaxDays = relDay;
    }
    if (c < trough) trough = c;
    sum += c;
  }

  return InjectionSimulationSummary(
    timeDays: days,
    concentrations: concs,
    unit: out.displayUnit.isNotEmpty ? out.displayUnit : 'pg/mL',
    peak: peak,
    trough: trough.isFinite ? trough : 0.0,
    mean: sum / sampleCount,
    tMaxDays: tMaxDays,
  );
}

// ---------------------------------------------------------------------------
// 4. Published Benzodiazepine / Z-Drug Equivalencies (Ashton / Clinical Ref)
// ---------------------------------------------------------------------------

class BenzodiazepineEquivEntry {
  const BenzodiazepineEquivEntry({
    required this.id,
    required this.enName,
    required this.zhName,
    required this.mgPer10mgDiazepam,
    required this.halfLifeRange,
    required this.isZDrug,
  });

  final String id;
  final String enName;
  final String zhName;
  final double mgPer10mgDiazepam;
  final String halfLifeRange;
  final bool isZDrug;
}

const List<BenzodiazepineEquivEntry> kBenzodiazepineEquivalents = [
  BenzodiazepineEquivEntry(
    id: 'diazepam',
    enName: 'Diazepam',
    zhName: '地西泮 (安定)',
    mgPer10mgDiazepam: 10.0,
    halfLifeRange: '20–100 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'alprazolam',
    enName: 'Alprazolam',
    zhName: '阿普唑仑 (佳静安定)',
    mgPer10mgDiazepam: 0.5,
    halfLifeRange: '6–12 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'clonazepam',
    enName: 'Clonazepam',
    zhName: '氯硝西泮',
    mgPer10mgDiazepam: 0.5,
    halfLifeRange: '18–50 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'lorazepam',
    enName: 'Lorazepam',
    zhName: '劳拉西泮',
    mgPer10mgDiazepam: 1.0,
    halfLifeRange: '10–20 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'estazolam',
    enName: 'Estazolam',
    zhName: '艾司唑仑 (舒乐安定)',
    mgPer10mgDiazepam: 1.5,
    halfLifeRange: '10–24 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'etizolam',
    enName: 'Etizolam',
    zhName: '依替唑仑',
    mgPer10mgDiazepam: 1.0,
    halfLifeRange: '3.5–8 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'oxazepam',
    enName: 'Oxazepam',
    zhName: '奥沙西泮',
    mgPer10mgDiazepam: 20.0,
    halfLifeRange: '4–15 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'temazepam',
    enName: 'Temazepam',
    zhName: '替马西泮',
    mgPer10mgDiazepam: 20.0,
    halfLifeRange: '8–22 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'nitrazepam',
    enName: 'Nitrazepam',
    zhName: '硝西泮',
    mgPer10mgDiazepam: 10.0,
    halfLifeRange: '15–38 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'bromazepam',
    enName: 'Bromazepam',
    zhName: '溴西泮',
    mgPer10mgDiazepam: 5.5,
    halfLifeRange: '10–20 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'midazolam',
    enName: 'Midazolam (oral)',
    zhName: '咪达唑仑 (口服)',
    mgPer10mgDiazepam: 7.5,
    halfLifeRange: '1.5–3 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'triazolam',
    enName: 'Triazolam',
    zhName: '三唑仑',
    mgPer10mgDiazepam: 0.5,
    halfLifeRange: '2 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'chlordiazepoxide',
    enName: 'Chlordiazepoxide',
    zhName: '氯氮卓',
    mgPer10mgDiazepam: 25.0,
    halfLifeRange: '5–30 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'flunitrazepam',
    enName: 'Flunitrazepam',
    zhName: '氟硝西泮',
    mgPer10mgDiazepam: 1.0,
    halfLifeRange: '18–26 h',
    isZDrug: false,
  ),
  BenzodiazepineEquivEntry(
    id: 'zolpidem',
    enName: 'Zolpidem',
    zhName: '唑吡坦 (思诺思)',
    mgPer10mgDiazepam: 20.0,
    halfLifeRange: '2 h',
    isZDrug: true,
  ),
  BenzodiazepineEquivEntry(
    id: 'zopiclone',
    enName: 'Zopiclone',
    zhName: '佐匹克隆',
    mgPer10mgDiazepam: 15.0,
    halfLifeRange: '5–6 h',
    isZDrug: true,
  ),
  BenzodiazepineEquivEntry(
    id: 'eszopiclone',
    enName: 'Eszopiclone',
    zhName: '右佐匹克隆',
    mgPer10mgDiazepam: 3.0,
    halfLifeRange: '6 h',
    isZDrug: true,
  ),
];

double convertToDiazepamMg(BenzodiazepineEquivEntry source, double doseMg) {
  if (doseMg <= 0 || source.mgPer10mgDiazepam <= 0) return 0.0;
  return (doseMg / source.mgPer10mgDiazepam) * 10.0;
}

double convertFromDiazepamMg(
  BenzodiazepineEquivEntry target,
  double diazepamMg,
) {
  if (diazepamMg <= 0) return 0.0;
  return (diazepamMg / 10.0) * target.mgPer10mgDiazepam;
}

// ---------------------------------------------------------------------------
// 5. Published CDC 2022 Oral Morphine Milligram Equivalents (MME)
// ---------------------------------------------------------------------------

class OpioidMmeEntry {
  const OpioidMmeEntry({
    required this.id,
    required this.enName,
    required this.zhName,
    required this.factor,
    required this.unit,
    this.isTieredMethadone = false,
  });

  final String id;
  final String enName;
  final String zhName;
  final double factor;
  final String unit;
  final bool isTieredMethadone;
}

const List<OpioidMmeEntry> kOpioidMmeEntries = [
  OpioidMmeEntry(
    id: 'morphine',
    enName: 'Morphine (oral)',
    zhName: '吗啡 (口服)',
    factor: 1.0,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'codeine',
    enName: 'Codeine',
    zhName: '可待因',
    factor: 0.15,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'tramadol',
    enName: 'Tramadol',
    zhName: '曲马多',
    factor: 0.2,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'dihydrocodeine',
    enName: 'Dihydrocodeine',
    zhName: '双氢可待因',
    factor: 0.25,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'tapentadol',
    enName: 'Tapentadol',
    zhName: '他喷他多',
    factor: 0.4,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'hydrocodone',
    enName: 'Hydrocodone',
    zhName: '氢可酮',
    factor: 1.0,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'oxycodone',
    enName: 'Oxycodone',
    zhName: '羟考酮',
    factor: 1.5,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'oxymorphone',
    enName: 'Oxymorphone',
    zhName: '羟吗啡酮',
    factor: 3.0,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'hydromorphone',
    enName: 'Hydromorphone',
    zhName: '氢吗啡酮',
    factor: 5.0,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'meperidine',
    enName: 'Meperidine / Pethidine',
    zhName: '哌替啶 (杜冷丁)',
    factor: 0.1,
    unit: 'mg/day',
  ),
  OpioidMmeEntry(
    id: 'fentanyl_patch',
    enName: 'Fentanyl Transdermal Patch',
    zhName: '芬太尼透皮贴剂',
    factor: 2.4,
    unit: 'mcg/h',
  ),
  OpioidMmeEntry(
    id: 'methadone',
    enName: 'Methadone (tiered)',
    zhName: '美沙酮 (分段非线形)',
    factor: 4.0,
    unit: 'mg/day',
    isTieredMethadone: true,
  ),
];

double computeOpioidDailyMme(OpioidMmeEntry entry, double dailyDose) {
  if (dailyDose <= 0) return 0.0;
  if (entry.isTieredMethadone) {
    // CDC 2022 tiered factors for daily methadone dose
    if (dailyDose <= 20.0) return dailyDose * 4.0;
    if (dailyDose <= 40.0) return dailyDose * 8.0;
    if (dailyDose <= 60.0) return dailyDose * 10.0;
    return dailyDose * 12.0;
  }
  return dailyDose * entry.factor;
}

// ---------------------------------------------------------------------------
// 6. Solution / Volumetric Calculator math
// ---------------------------------------------------------------------------

double computeConcentrationMgPerMl({
  required double massMg,
  required double volumeMl,
}) => (massMg > 0 && volumeMl > 0) ? (massMg / volumeMl) : 0.0;

double computeDoseVolumeMl({
  required double targetDoseMg,
  required double concentrationMgPerMl,
}) => (targetDoseMg > 0 && concentrationMgPerMl > 0)
    ? (targetDoseMg / concentrationMgPerMl)
    : 0.0;

({double stockMl, double diluentMl}) computeDilutionVolumes({
  required double stockConcMgPerMl,
  required double targetConcMgPerMl,
  required double finalVolumeMl,
}) {
  if (stockConcMgPerMl <= 0 ||
      targetConcMgPerMl <= 0 ||
      finalVolumeMl <= 0 ||
      targetConcMgPerMl > stockConcMgPerMl) {
    return (stockMl: 0.0, diluentMl: 0.0);
  }
  final v1 = (targetConcMgPerMl * finalVolumeMl) / stockConcMgPerMl;
  return (stockMl: v1, diluentMl: math.max(0.0, finalVolumeMl - v1));
}

// ---------------------------------------------------------------------------
// 7. Receptor system classification across all DrugRecords
// ---------------------------------------------------------------------------

class DrugReceptorProfile {
  const DrugReceptorProfile({
    required this.drug,
    required this.systemIds,
    required this.primaryLabel,
    this.primaryIc50,
    this.secondaryIc50,
    this.ic50Unit,
  });

  final DrugRecord drug;
  final List<String> systemIds;
  final String primaryLabel;
  final double? primaryIc50;
  final double? secondaryIc50;
  final String? ic50Unit;
}

const List<({String id, String zh, String en})> kReceptorSystems = [
  (id: 'sert', zh: '5-HT / SERT', en: '5-HT / SERT'),
  (id: 'net', zh: 'NET (去甲肾上腺素)', en: 'NET (Norepinephrine)'),
  (id: 'd2', zh: 'D2 多巴胺受体', en: 'D2 Dopamine'),
  (id: 'gaba_bzd', zh: 'GABA-A / BZD', en: 'GABA-A / BZD'),
  (id: 'nmda', zh: 'NMDA / 解离', en: 'NMDA / Dissociative'),
  (id: 'ht2a', zh: '5-HT2A', en: '5-HT2A'),
  (id: 'opioid', zh: 'μ-阿片受体', en: 'μ-Opioid'),
  (id: 'stimulant', zh: 'DAT / NET 兴奋', en: 'DAT / NET Stimulant'),
  (id: 'endocrine', zh: '内分泌受体 (ER / AR / PR)', en: 'Endocrine (ER / AR / PR)'),
  (id: 'mood_stabilizer', zh: '离子通道 / 心境稳定', en: 'Ion Channel / Mood'),
];

DrugReceptorProfile classifyDrugReceptorProfile(DrugRecord drug) {
  final systems = <String>[];
  final pdMode = resolvePdMode(drug);
  final grp = resolvePdTargetGroup(drug);
  final occ = resolveOccupancyProfile(drug);

  if (pdMode == PdMode.pkOnly ||
      drug.source == DrugSource.hrt ||
      (drug.category ?? '').toLowerCase() == 'endocrine') {
    systems.add('endocrine');
  } else if (grp != PdTargetGroup.individual) {
    systems.add(grp.id);
    if (occ?.secondaryIc50 != null) {
      systems.add('net');
    }
  } else {
    final text =
        '${drug.category ?? ''} ${drug.ddiClass ?? ''} ${drug.tags.join(' ')}'
            .toLowerCase();
    if (text.contains('ssri') || text.contains('snri') || text.contains('sert')) {
      systems.add('sert');
    }
    if (text.contains('snri') || text.contains('ndri')) {
      systems.add('net');
    }
    if (text.contains('benzodiazep') ||
        text.contains('gaba') ||
        text.contains('sedative') ||
        text.contains('hypnotic')) {
      systems.add('gaba_bzd');
    }
    if (text.contains('opioid')) systems.add('opioid');
    if (text.contains('dissociative') || text.contains('nmda')) {
      systems.add('nmda');
    }
    if (text.contains('psychedelic') || text.contains('tryptamine')) {
      systems.add('ht2a');
    }
    if (text.contains('stimulant') || text.contains('amphetamine')) {
      systems.add('stimulant');
    }
    if (text.contains('antipsychotic')) systems.add('d2');
  }

  final primaryLabel = systems.isNotEmpty
      ? systems.first
      : (drug.category ?? 'general');
  return DrugReceptorProfile(
    drug: drug,
    systemIds: systems,
    primaryLabel: primaryLabel,
    primaryIc50: occ?.primaryIc50,
    secondaryIc50: occ?.secondaryIc50,
    ic50Unit: occ?.unit,
  );
}
