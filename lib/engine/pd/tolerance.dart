import 'dart:math' as math;

import '../types.dart';
import '../units.dart';
import 'ddi.dart';
import 'effect_curve.dart';

enum ToleranceBuildSpeed {
  immediate,
  fewDays,
  oneWeek,
  prolonged,
  rapidRepeated,
}

enum ToleranceBarLevel { full, half }

/// Pharmacodynamic tolerance profile for a psychoactive substance, combining
/// PsychonautWiki reference intervals with the two-parameter PK/PD receptor
/// downregulation ODE (`kDown`, `kRec`):
///
///   dR/dt = kRec * (1 - R(t)) - kDown * S(t) * R(t)
///
/// where `R(t) in (0, 1]` is available receptor sensitivity and
/// `1 - R(t) in [0, 1)` is current tolerance (0%–100%).
class ToleranceProfile {
  const ToleranceProfile({
    required this.halfDays,
    required this.zeroDays,
    required this.halfRangeDays,
    required this.zeroRangeDays,
    required this.buildSpeed,
    required this.kDown,
    this.hillN = 1.2,
    this.crossToleranceGroup,
  });

  final double halfDays;
  final double zeroDays;
  final (double, double) halfRangeDays;
  final (double, double) zeroRangeDays;
  final ToleranceBuildSpeed buildSpeed;

  /// Receptor downregulation rate constant (h^-1).
  final double kDown;

  /// Hill coefficient used for PK concentration -> receptor occupancy S(t).
  final double hillN;

  final String? crossToleranceGroup;

  double get halfHours => halfDays * 24.0;
  double get zeroHours => zeroDays * 24.0;

  /// Receptor recovery rate constant (h^-1), calibrated so washout halves
  /// tolerance in [halfDays].
  double get kRec => math.ln2 / math.max(1.0, halfHours);
}

class ToleranceBarSegment {
  const ToleranceBarSegment({
    required this.startH,
    required this.endH,
    required this.level,
  });

  final double startH;
  final double endH;
  final ToleranceBarLevel level;
}

class SubstanceToleranceState {
  const SubstanceToleranceState({
    required this.drugId,
    required this.name,
    this.zhName,
    required this.groupId,
    required this.profile,
    required this.segments,
    required this.curveTimeH,
    required this.receptorR,
    required this.toleranceCurve,
    required this.currentTolerance,
    required this.peakTolerance,
    required this.lastDoseTimeH,
    this.estimatedHalfTimeH,
    this.estimatedZeroTimeH,
    required this.crossTolerantDrugNames,
  });

  final String drugId;
  final String name;
  final String? zhName;
  final String groupId;
  final ToleranceProfile profile;

  /// Journal-style horizontal full/half tolerance bar segments.
  final List<ToleranceBarSegment> segments;

  /// Continuous PK/PD receptor downregulation ODE time grid (epoch hours).
  final List<double> curveTimeH;

  /// Available receptor sensitivity R(t) in (0, 1].
  final List<double> receptorR;

  /// Continuous tolerance curve 1 - R(t) in [0, 1].
  final List<double> toleranceCurve;

  /// Current tolerance 1 - R(t_ref) at referenceTimeH (0.0 .. 1.0).
  final double currentTolerance;

  /// Maximum 1 - R(t) across the simulated window.
  final double peakTolerance;

  final double lastDoseTimeH;
  final double? estimatedHalfTimeH;
  final double? estimatedZeroTimeH;
  final List<String> crossTolerantDrugNames;

  /// Available receptor sensitivity R(t_ref) in (0, 1].
  double get currentReceptorR => (1.0 - currentTolerance).clamp(0.0, 1.0);

  /// Dynamic EC50 magnification factor: EC50_eff = EC50 / R(t).
  double get ec50Multiplier => 1.0 / math.max(0.05, currentReceptorR);

  bool get isActive => currentTolerance > 0.02;

  /// Interpolates available receptor sensitivity R(t) at any epoch hour [timeH].
  double interpolateReceptorR(double timeH) {
    if (curveTimeH.isEmpty || receptorR.isEmpty) return 1.0;
    if (timeH <= curveTimeH.first) return 1.0;
    if (timeH >= curveTimeH.last) {
      final dt = timeH - curveTimeH.last;
      final tLast = (1.0 - receptorR.last).clamp(0.0, 1.0);
      final tDecayed = tLast * math.exp(-profile.kRec * dt);
      return (1.0 - tDecayed).clamp(0.0, 1.0);
    }
    var lo = 0;
    var hi = curveTimeH.length - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (curveTimeH[mid] <= timeH) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final t0 = curveTimeH[lo];
    final t1 = curveTimeH[hi];
    final span = t1 - t0;
    if (span <= 1e-9) return receptorR[lo].clamp(0.0, 1.0);
    final frac = ((timeH - t0) / span).clamp(0.0, 1.0);
    return (receptorR[lo] + (receptorR[hi] - receptorR[lo]) * frac).clamp(
      0.0,
      1.0,
    );
  }

  /// Interpolates continuous tolerance `1 - R(t)` in [0, 1] at [timeH].
  double interpolateTolerance(double timeH) =>
      (1.0 - interpolateReceptorR(timeH)).clamp(0.0, 1.0);
}

const Map<String, ToleranceProfile> _kCuratedProfiles = {
  'journal_dxm': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.052,
    crossToleranceGroup: 'dissociatives',
  ),
  'journal_ketamine': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.055,
    crossToleranceGroup: 'dissociatives',
  ),
  'journal_quetiapine': ToleranceProfile(
    halfDays: 4.5,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.oneWeek,
    kDown: 0.042,
    crossToleranceGroup: 'antipsychotics',
  ),
  'journal_alprazolam': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.068,
    crossToleranceGroup: 'benzodiazepines',
  ),
  'journal_lorazepam': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.068,
    crossToleranceGroup: 'benzodiazepines',
  ),
  'journal_diazepam': ToleranceProfile(
    halfDays: 6.0,
    zeroDays: 14.0,
    halfRangeDays: (4, 7),
    zeroRangeDays: (10, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.062,
    crossToleranceGroup: 'benzodiazepines',
  ),
  'journal_clonazepam': ToleranceProfile(
    halfDays: 5.5,
    zeroDays: 14.0,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.065,
    crossToleranceGroup: 'benzodiazepines',
  ),
  'journal_zolpidem': ToleranceProfile(
    halfDays: 4.0,
    zeroDays: 10.0,
    halfRangeDays: (3, 5),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.072,
    crossToleranceGroup: 'benzodiazepines',
  ),
  'journal_pregabalin': ToleranceProfile(
    halfDays: 4.0,
    zeroDays: 10.0,
    halfRangeDays: (3, 5),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.075,
    crossToleranceGroup: 'gabapentinoids',
  ),
  'journal_gabapentin': ToleranceProfile(
    halfDays: 3.5,
    zeroDays: 7.0,
    halfRangeDays: (2, 4),
    zeroRangeDays: (5, 10),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.072,
    crossToleranceGroup: 'gabapentinoids',
  ),
  'journal_tianeptine': ToleranceProfile(
    halfDays: 4.0,
    zeroDays: 10.0,
    halfRangeDays: (3, 5),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.080,
    crossToleranceGroup: 'opioids',
  ),
  'journal_lsd': ToleranceProfile(
    halfDays: 6.0,
    zeroDays: 14.0,
    halfRangeDays: (5, 7),
    zeroRangeDays: (12, 14),
    buildSpeed: ToleranceBuildSpeed.immediate,
    kDown: 0.36,
    crossToleranceGroup: 'psychedelics',
  ),
  'journal_psilocybin': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 12.0,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.immediate,
    kDown: 0.34,
    crossToleranceGroup: 'psychedelics',
  ),
  'journal_mdma': ToleranceProfile(
    halfDays: 10.5,
    zeroDays: 28.0,
    halfRangeDays: (7, 14),
    zeroRangeDays: (21, 28),
    buildSpeed: ToleranceBuildSpeed.rapidRepeated,
    kDown: 0.24,
    crossToleranceGroup: 'empathogens',
  ),
  'journal_mda': ToleranceProfile(
    halfDays: 10.5,
    zeroDays: 28.0,
    halfRangeDays: (7, 14),
    zeroRangeDays: (21, 28),
    buildSpeed: ToleranceBuildSpeed.rapidRepeated,
    kDown: 0.24,
    crossToleranceGroup: 'empathogens',
  ),
  'journal_caffeine': ToleranceProfile(
    halfDays: 4.0,
    zeroDays: 10.0,
    halfRangeDays: (3, 5),
    zeroRangeDays: (7, 12),
    buildSpeed: ToleranceBuildSpeed.oneWeek,
    kDown: 0.044,
    crossToleranceGroup: 'xanthines',
  ),
  'journal_nicotine': ToleranceProfile(
    halfDays: 3.0,
    zeroDays: 10.0,
    halfRangeDays: (2, 4),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.fewDays,
    kDown: 0.070,
    crossToleranceGroup: 'nicotinics',
  ),
  'journal_alcohol': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.046,
    crossToleranceGroup: 'gabaergics',
  ),
  'journal_cannabis': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 14.0,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.048,
    crossToleranceGroup: 'cannabinoids',
  ),
  'journal_amphetamine': ToleranceProfile(
    halfDays: 5.0,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.052,
    crossToleranceGroup: 'stimulants',
  ),
  'journal_methylphenidate': ToleranceProfile(
    halfDays: 4.5,
    zeroDays: 10.5,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.050,
    crossToleranceGroup: 'stimulants',
  ),
  'journal_modafinil': ToleranceProfile(
    halfDays: 3.5,
    zeroDays: 7.0,
    halfRangeDays: (2, 5),
    zeroRangeDays: (7, 10),
    buildSpeed: ToleranceBuildSpeed.oneWeek,
    kDown: 0.040,
    crossToleranceGroup: 'stimulants',
  ),
};

/// Returns whether [drug] participates in psychoactive tolerance prediction.
/// Endocrine HRT medications are excluded.
bool isToleranceTrackedDrug(DrugRecord? drug) {
  if (drug == null) return false;
  if (drug.source == DrugSource.hrt) return false;
  if (isEffectJournalDrug(drug)) return true;
  if (_kCuratedProfiles.containsKey(drug.drugId)) return true;
  final ddi = (drug.ddiClass ?? '').toLowerCase();
  if (ddi.isNotEmpty && ddi != 'hrt_endocrine') return true;
  final cat = (drug.category ?? '').toLowerCase();
  return const {
    'dissociative',
    'psychedelic',
    'stimulant',
    'opioid',
    'depressant',
    'empathogen',
    'cannabinoid',
    'antipsychotic',
    'deliriant',
  }.contains(cat);
}

/// Resolves the PsychonautWiki + PK/PD receptor downregulation profile for [drug].
ToleranceProfile? resolveToleranceProfile(DrugRecord? drug) {
  if (!isToleranceTrackedDrug(drug) || drug == null) return null;

  final curated = _kCuratedProfiles[drug.drugId];
  if (curated != null) return curated;

  final nameLow = drug.name.toLowerCase();
  if (nameLow.contains('dextromethorphan') || nameLow == 'dxm') {
    return _kCuratedProfiles['journal_dxm'];
  }
  if (nameLow.contains('quetiapine')) {
    return _kCuratedProfiles['journal_quetiapine'];
  }
  if (nameLow.contains('alprazolam')) {
    return _kCuratedProfiles['journal_alprazolam'];
  }
  if (nameLow.contains('pregabalin')) {
    return _kCuratedProfiles['journal_pregabalin'];
  }
  if (nameLow.contains('gabapentin')) {
    return _kCuratedProfiles['journal_gabapentin'];
  }
  if (nameLow.contains('tianeptine')) {
    return _kCuratedProfiles['journal_tianeptine'];
  }

  final ddi = (drug.ddiClass ?? '').toLowerCase();
  final cat = (drug.category ?? '').toLowerCase();

  if (ddi == 'dxm' || ddi == 'dissociative' || cat == 'dissociative') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.prolonged,
      kDown: 0.052,
      crossToleranceGroup: 'dissociatives',
    );
  }
  if (ddi == 'benzodiazepine') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.fewDays,
      kDown: 0.068,
      crossToleranceGroup: 'benzodiazepines',
    );
  }
  if (ddi == 'psychedelic' || cat == 'psychedelic') {
    return const ToleranceProfile(
      halfDays: 5.5,
      zeroDays: 14.0,
      halfRangeDays: (5, 7),
      zeroRangeDays: (10, 14),
      buildSpeed: ToleranceBuildSpeed.immediate,
      kDown: 0.35,
      crossToleranceGroup: 'psychedelics',
    );
  }
  if (ddi == 'mdma_empathogen' || cat == 'empathogen') {
    return const ToleranceProfile(
      halfDays: 10.5,
      zeroDays: 28.0,
      halfRangeDays: (7, 14),
      zeroRangeDays: (21, 28),
      buildSpeed: ToleranceBuildSpeed.rapidRepeated,
      kDown: 0.24,
      crossToleranceGroup: 'empathogens',
    );
  }
  if (ddi == 'opioid' || ddi == 'tramadol' || cat == 'opioid') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.fewDays,
      kDown: 0.072,
      crossToleranceGroup: 'opioids',
    );
  }
  if (ddi == 'caffeine') {
    return _kCuratedProfiles['journal_caffeine'];
  }
  if (ddi == 'stimulant' || cat == 'stimulant') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.prolonged,
      kDown: 0.052,
      crossToleranceGroup: 'stimulants',
    );
  }
  if (ddi == 'cannabis' || cat == 'cannabinoid') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 14.0,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.prolonged,
      kDown: 0.048,
      crossToleranceGroup: 'cannabinoids',
    );
  }
  if (cat == 'antipsychotic') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.oneWeek,
      kDown: 0.042,
      crossToleranceGroup: 'antipsychotics',
    );
  }
  if (ddi == 'alcohol_ghb' || cat == 'depressant') {
    return const ToleranceProfile(
      halfDays: 5.0,
      zeroDays: 10.5,
      halfRangeDays: (3, 7),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.fewDays,
      kDown: 0.060,
      crossToleranceGroup: 'gabaergics',
    );
  }
  if (cat == 'antidepressant') {
    return const ToleranceProfile(
      halfDays: 7.0,
      zeroDays: 14.0,
      halfRangeDays: (5, 7),
      zeroRangeDays: (14, 21),
      buildSpeed: ToleranceBuildSpeed.oneWeek,
      kDown: 0.038,
      crossToleranceGroup: 'antidepressants',
    );
  }
  if (cat == 'deliriant') {
    return const ToleranceProfile(
      halfDays: 4.0,
      zeroDays: 10.0,
      halfRangeDays: (3, 5),
      zeroRangeDays: (7, 14),
      buildSpeed: ToleranceBuildSpeed.fewDays,
      kDown: 0.070,
      crossToleranceGroup: 'deliriants',
    );
  }
  return const ToleranceProfile(
    halfDays: 4.0,
    zeroDays: 10.0,
    halfRangeDays: (3, 7),
    zeroRangeDays: (7, 14),
    buildSpeed: ToleranceBuildSpeed.prolonged,
    kDown: 0.048,
  );
}

List<(double, double)> _mergeIntervals(List<(double, double)> raw) {
  if (raw.isEmpty) return const [];
  final sorted = [...raw]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(double, double)>[sorted.first];
  for (var i = 1; i < sorted.length; i++) {
    final cur = sorted[i];
    final last = out.last;
    if (cur.$1 <= last.$2 + 1e-6) {
      out[out.length - 1] = (last.$1, math.max(last.$2, cur.$2));
    } else {
      out.add(cur);
    }
  }
  return out;
}

List<(double, double)> _subtractIntervals(
  List<(double, double)> base,
  List<(double, double)> cutouts,
) {
  if (base.isEmpty) return const [];
  if (cutouts.isEmpty) return base;
  final result = <(double, double)>[];
  for (final b in base) {
    var curStart = b.$1;
    final bEnd = b.$2;
    for (final c in cutouts) {
      if (c.$2 <= curStart) continue;
      if (c.$1 >= bEnd) break;
      if (c.$1 > curStart) {
        result.add((curStart, math.min(bEnd, c.$1)));
      }
      curStart = math.max(curStart, c.$2);
      if (curStart >= bEnd) break;
    }
    if (curStart < bEnd) {
      result.add((curStart, bEnd));
    }
  }
  return result;
}

SimulationOutput? _matchPkSeries(
  DrugRecord drug,
  List<SimulationOutput>? pkResults,
) {
  if (pkResults == null || pkResults.isEmpty) return null;
  final gid = drug.groupId.isNotEmpty ? drug.groupId : drug.drugId;
  for (final r in pkResults) {
    if (r.timeH.isEmpty || r.concentrations.isEmpty) continue;
    if (r.groupId == gid ||
        r.drugName.toLowerCase() == drug.name.toLowerCase()) {
      return r;
    }
  }
  return null;
}

EffectSeries? _matchEffectSeries(
  DrugRecord drug,
  List<EffectSeries>? effectSeries,
) {
  if (effectSeries == null || effectSeries.isEmpty) return null;
  for (final s in effectSeries) {
    if (s.drugId == drug.drugId && s.timeH.isNotEmpty) return s;
  }
  return null;
}

double _estimateEc50({
  required DrugRecord drug,
  required SimulationOutput pk,
  required double weightKg,
}) {
  var pkPeak = 0.0;
  for (final v in pk.concentrations) {
    if (v > pkPeak) pkPeak = v;
  }
  if (pkPeak <= 1e-9) return 1.0;

  final tiers = getDosageTiers(drug);
  final vd =
      drug.parameters['volume_of_distribution'] ??
      drug.parameters['vd_per_kg'] ??
      1.0;
  final f = drug.parameters['bioavailability'] ?? 0.85;
  if (tiers != null && tiers.common > 0 && vd > 0 && weightKg > 0) {
    final density = drug.parameters['density_g_per_ml'] ?? 1.0;
    final commonMg = doseToMg(
      tiers.common,
      tiers.unit,
      densityGPerMl: density,
      weightKg: weightKg,
    );
    final estMgL = (commonMg * f) / (vd * weightKg);
    final estDisplay = convertConcentration(
      estMgL,
      'mg/L',
      pk.displayUnit.isNotEmpty ? pk.displayUnit : 'mg/L',
      drug.molecularWeight,
    );
    if (estDisplay > 0 &&
        estDisplay >= pkPeak * 0.02 &&
        estDisplay <= pkPeak * 50.0) {
      return estDisplay * 0.65;
    }
  }
  return pkPeak * 0.5;
}

double _interpSeries(List<double> xs, List<double> ys, double x) {
  final n = math.min(xs.length, ys.length);
  if (n == 0 || x < xs.first || x > xs[n - 1]) return 0.0;
  if (n == 1) return ys.first;
  var lo = 0;
  var hi = n - 1;
  while (lo + 1 < hi) {
    final mid = (lo + hi) >> 1;
    if (xs[mid] <= x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final span = xs[hi] - xs[lo];
  if (span <= 1e-9) return ys[lo];
  final frac = ((x - xs[lo]) / span).clamp(0.0, 1.0);
  return ys[lo] + (ys[hi] - ys[lo]) * frac;
}

double _evalStimulusAt({
  required double timeH,
  required DrugRecord drug,
  required ToleranceProfile profile,
  required List<DoseRecord> drugDoses,
  SimulationOutput? pk,
  double? pkEc50,
  EffectSeries? effect,
}) {
  // 1. PK-coupled Hill receptor occupancy S(t) = C^n / (C^n + EC50^n)
  if (pk != null && pkEc50 != null && pkEc50 > 1e-9) {
    final c = _interpSeries(pk.timeH, pk.concentrations, timeH);
    if (c <= 1e-9) return 0.0;
    final n = profile.hillN;
    final cn = math.pow(c, n).toDouble();
    final en = math.pow(pkEc50, n).toDouble();
    return (cn / (cn + en)).clamp(0.0, 1.0);
  }

  // 2. Effect-curve fallback (tracks PD duration when PK model is unavailable)
  if (effect != null && effect.timeH.isNotEmpty) {
    final raw = effect.rawIntensity.isNotEmpty
        ? effect.rawIntensity
        : effect.intensity;
    return _interpSeries(effect.timeH, raw, timeH).clamp(0.0, 1.0);
  }

  // 3. Analytical dose-pulse fallback when called without precomputed PK/PD
  final halfLifeH = (drug.parameters['half_life'] ?? 6.0).clamp(1.0, 48.0);
  final tPeakH = math.min(3.0, math.max(0.5, halfLifeH * 0.4));
  var survival = 1.0;
  for (final d in drugDoses) {
    final dt = timeH - d.timestamp;
    if (dt < 0 || dt > halfLifeH * 8.0) continue;
    final pulse = (dt / tPeakH) * math.exp(1.0 - dt / tPeakH);
    final contrib = (0.78 * pulse).clamp(0.0, 0.95);
    survival *= 1.0 - contrib;
  }
  return (1.0 - survival).clamp(0.0, 1.0);
}

List<double> _buildOdeGrid({
  required double startH,
  required double endH,
  required List<double> anchorTimes,
}) {
  final span = math.max(12.0, endH - startH);
  // Keep steps <= 0.5h for short spans and bounded <= 720 points for multi-month spans
  final baseStep = math.max(0.5, span / 640.0);
  final points = <double>[];
  for (var t = startH; t < endH; t += baseStep) {
    points.add(t);
  }
  points.add(endH);

  // Inject dose anchor points + short post-dose peaks (+0.5h, +2h, +5h) so
  // acute peaks are captured accurately even on 6-month windows.
  for (final a in anchorTimes) {
    for (final off in const [0.0, 0.5, 2.0, 5.0]) {
      final t = a + off;
      if (t >= startH && t <= endH) points.add(t);
    }
  }
  points.sort();

  // Deduplicate close timestamps (< 1e-3 h)
  final clean = <double>[points.first];
  for (var i = 1; i < points.length; i++) {
    if (points[i] - clean.last > 1e-3) {
      clean.add(points[i]);
    }
  }
  return clean;
}

/// Computes both Journal-style tolerance bars and continuous PK/PD receptor
/// downregulation ODE curves `1 - R(t)` across all tolerance-tracked substances.
///
/// The ODE is integrated via exact piecewise-constant exponential Euler:
///   dR/dt = kRec * (1 - R(t)) - kDown * S(t) * R(t)
/// ensuring unconditional stability in `R(t) in (0, 1]` for single, repeated,
/// and chronic stacked dosing.
List<SubstanceToleranceState> computeToleranceStates({
  required List<DoseRecord> doses,
  required DrugRecord? Function(String drugId) resolveDrug,
  required double referenceTimeH,
  List<SimulationOutput>? pkResults,
  List<EffectSeries>? effectSeries,
  double weightKg = 60.0,
  double? upToTimeH,
  double? windowStartH,
  double? windowEndH,
}) {
  final buckets =
      <
        String,
        ({
          DrugRecord drug,
          ToleranceProfile profile,
          List<DoseRecord> doses,
          SimulationOutput? pk,
          double? pkEc50,
          EffectSeries? effect,
        })
      >{};

  var earliestH = double.infinity;
  var latestH = double.negativeInfinity;
  var maxZeroH = 168.0;

  for (final d in doses) {
    if (d.route.toLowerCase() == 'patchremove') continue;
    if (upToTimeH != null && d.timestamp > upToTimeH) continue;
    final drug = resolveDrug(d.drugId);
    final profile = resolveToleranceProfile(drug);
    if (drug == null || profile == null) continue;

    final bucket = buckets.putIfAbsent(drug.drugId, () {
      final pk = _matchPkSeries(drug, pkResults);
      final ec50 = pk != null
          ? _estimateEc50(drug: drug, pk: pk, weightKg: weightKg)
          : null;
      final eff = _matchEffectSeries(drug, effectSeries);
      return (
        drug: drug,
        profile: profile,
        doses: <DoseRecord>[],
        pk: pk,
        pkEc50: ec50,
        effect: eff,
      );
    });
    bucket.doses.add(d);
    if (d.timestamp < earliestH) earliestH = d.timestamp;
    if (d.timestamp > latestH) latestH = d.timestamp;
    if (profile.zeroHours > maxZeroH) maxZeroH = profile.zeroHours;
  }

  if (buckets.isEmpty) return const [];

  final simStartH = earliestH - 1.0;
  final simEndH = math.max(
    math.max(referenceTimeH + 24.0, latestH + maxZeroH),
    windowEndH ?? 0.0,
  );
  final anchorTimes = <double>[
    referenceTimeH,
    for (final b in buckets.values)
      for (final d in b.doses) d.timestamp,
  ];
  final grid = _buildOdeGrid(
    startH: simStartH,
    endH: simEndH,
    anchorTimes: anchorTimes,
  );

  // Pre-evaluate own stimulus S_j(t) on the shared grid for every drug so
  // cross-tolerance pooling is O(N) per drug.
  final ownStimulus = <String, List<double>>{};
  for (final entry in buckets.values) {
    final sVals = List<double>.generate(
      grid.length,
      (i) => _evalStimulusAt(
        timeH: grid[i],
        drug: entry.drug,
        profile: entry.profile,
        drugDoses: entry.doses,
        pk: entry.pk,
        pkEc50: entry.pkEc50,
        effect: entry.effect,
      ),
    );
    ownStimulus[entry.drug.drugId] = sVals;
  }

  // Group drug IDs by cross-tolerance class
  final byCrossGroup = <String, List<String>>{};
  for (final entry in buckets.values) {
    final g = entry.profile.crossToleranceGroup;
    if (g != null && g.isNotEmpty) {
      byCrossGroup.putIfAbsent(g, () => []).add(entry.drug.drugId);
    }
  }

  final out = <SubstanceToleranceState>[];

  for (final entry in buckets.values) {
    final drug = entry.drug;
    final profile = entry.profile;
    final sortedTimes = [for (final d in entry.doses) d.timestamp]..sort();

    // 1. Journal-style horizontal bar segments (merged disjoint full & half)
    final rawFull = <(double, double)>[
      for (final t in sortedTimes) (t, t + profile.halfHours),
    ];
    final rawTotal = <(double, double)>[
      for (final t in sortedTimes) (t, t + profile.zeroHours),
    ];
    final mergedFull = _mergeIntervals(rawFull);
    final mergedTotal = _mergeIntervals(rawTotal);
    final mergedHalf = _subtractIntervals(mergedTotal, mergedFull);

    final segments = <ToleranceBarSegment>[
      for (final f in mergedFull)
        ToleranceBarSegment(
          startH: f.$1,
          endH: f.$2,
          level: ToleranceBarLevel.full,
        ),
      for (final h in mergedHalf)
        ToleranceBarSegment(
          startH: h.$1,
          endH: h.$2,
          level: ToleranceBarLevel.half,
        ),
    ]..sort((a, b) => a.startH.compareTo(b.startH));

    // 2. Integrate PK/PD Receptor Downregulation ODE with cross-tolerance pooling
    final ownS = ownStimulus[drug.drugId]!;
    final crossPeers =
        profile.crossToleranceGroup != null &&
            byCrossGroup.containsKey(profile.crossToleranceGroup!)
        ? byCrossGroup[profile.crossToleranceGroup!]!
              .where((id) => id != drug.drugId)
              .toList()
        : const <String>[];

    final pooledS = List<double>.generate(grid.length, (i) {
      var surv = 1.0 - ownS[i];
      for (final peerId in crossPeers) {
        final peerS = ownStimulus[peerId]![i];
        if (peerS > 0) surv *= 1.0 - (0.7 * peerS).clamp(0.0, 0.95);
      }
      return (1.0 - surv).clamp(0.0, 1.0);
    });

    final kRec = profile.kRec;
    final kDown = profile.kDown;
    final rVals = List<double>.filled(grid.length, 1.0);
    final tVals = List<double>.filled(grid.length, 0.0);
    var curR = 1.0;
    var peakTol = 0.0;

    for (var i = 1; i < grid.length; i++) {
      final dt = grid[i] - grid[i - 1];
      if (dt > 0) {
        final sMid = 0.5 * (pooledS[i - 1] + pooledS[i]);
        final lambda = kRec + kDown * sMid;
        final rInf = lambda > 1e-12 ? (kRec / lambda) : 1.0;
        curR = (rInf + (curR - rInf) * math.exp(-lambda * dt)).clamp(0.02, 1.0);
      }
      rVals[i] = curR;
      final tol = (1.0 - curR).clamp(0.0, 1.0);
      tVals[i] = tol;
      if (tol > peakTol) peakTol = tol;
    }

    // Filter to display window if requested
    if (windowStartH != null && windowEndH != null) {
      final segIntersects = segments.any(
        (seg) => seg.endH >= windowStartH && seg.startH <= windowEndH,
      );
      var curveVisible = false;
      for (var i = 0; i < grid.length; i++) {
        if (grid[i] >= windowStartH &&
            grid[i] <= windowEndH &&
            tVals[i] > 0.02) {
          curveVisible = true;
          break;
        }
      }
      if (!segIntersects && !curveVisible) continue;
    }

    final tmpState = SubstanceToleranceState(
      drugId: drug.drugId,
      name: drug.name,
      zhName: drug.zhName,
      groupId: drug.groupId,
      profile: profile,
      segments: segments,
      curveTimeH: grid,
      receptorR: rVals,
      toleranceCurve: tVals,
      currentTolerance: 0.0,
      peakTolerance: peakTol,
      lastDoseTimeH: sortedTimes.last,
      crossTolerantDrugNames: const [],
    );

    final currentTol = tmpState.interpolateTolerance(referenceTimeH);

    // Exact washout ETA predictions under S = 0 exponential recovery
    double? estHalf;
    double? estZero;
    if (currentTol > 0.02) {
      estHalf = referenceTimeH + math.ln2 / kRec;
      if (currentTol > 0.05) {
        estZero = referenceTimeH + math.log(currentTol / 0.05) / kRec;
      } else {
        estZero = referenceTimeH + math.ln2 / kRec;
      }
    }

    final crossNames = <String>[];
    for (final peerId in crossPeers) {
      final peerBucket = buckets[peerId];
      if (peerBucket == null) continue;
      // Check if peer was dosed within its tolerance window before referenceTimeH
      final peerRecent = peerBucket.doses.any(
        (d) =>
            d.timestamp <= referenceTimeH &&
            referenceTimeH - d.timestamp <= peerBucket.profile.zeroHours,
      );
      if (peerRecent) {
        final pd = peerBucket.drug;
        crossNames.add(pd.zhName?.isNotEmpty == true ? pd.zhName! : pd.name);
      }
    }

    out.add(
      SubstanceToleranceState(
        drugId: drug.drugId,
        name: drug.name,
        zhName: drug.zhName,
        groupId: drug.groupId,
        profile: profile,
        segments: segments,
        curveTimeH: grid,
        receptorR: rVals,
        toleranceCurve: tVals,
        currentTolerance: currentTol,
        peakTolerance: peakTol,
        lastDoseTimeH: sortedTimes.last,
        estimatedHalfTimeH: estHalf,
        estimatedZeroTimeH: estZero,
        crossTolerantDrugNames: crossNames,
      ),
    );
  }

  out.sort((a, b) => b.lastDoseTimeH.compareTo(a.lastDoseTimeH));
  return out;
}

/// Applies receptor sensitivity `R(t)` directly into each [EffectSeries] via
/// Hill modulation (`E_adj(t) = E_raw(t) * R(t)`), preserving `rawIntensity`
/// so the subjective effect chart can plot both tolerance-attenuated intensity
/// and the dashed naive baseline.
List<EffectSeries> applyToleranceToEffectSeries(
  List<EffectSeries> rawSeries,
  List<SubstanceToleranceState> toleranceStates,
) {
  if (rawSeries.isEmpty || toleranceStates.isEmpty) return rawSeries;
  final byDrugId = <String, SubstanceToleranceState>{
    for (final s in toleranceStates) s.drugId: s,
  };
  return [
    for (final s in rawSeries)
      () {
        final tol = byDrugId[s.drugId];
        final base = s.rawIntensity.isNotEmpty ? s.rawIntensity : s.intensity;
        if (tol == null) {
          return EffectSeries(
            drugId: s.drugId,
            name: s.name,
            zhName: s.zhName,
            hasExactDuration: s.hasExactDuration,
            doses: s.doses,
            timeH: s.timeH,
            intensity: base,
            rawIntensity: base,
            receptorR: List<double>.filled(s.timeH.length, 1.0),
          );
        }
        final rList = List<double>.generate(
          s.timeH.length,
          (i) => tol.interpolateReceptorR(s.timeH[i]),
        );
        final adj = List<double>.generate(
          base.length,
          (i) => (base[i] * rList[i]).clamp(0.0, 1.0),
        );
        return EffectSeries(
          drugId: s.drugId,
          name: s.name,
          zhName: s.zhName,
          hasExactDuration: s.hasExactDuration,
          doses: s.doses,
          timeH: s.timeH,
          intensity: adj,
          rawIntensity: base,
          receptorR: rList,
        );
      }(),
  ];
}
