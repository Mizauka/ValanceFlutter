import 'dart:math' as math;
import 'dart:typed_data';

import '../pk/one_comp.dart';
import '../types.dart';

enum EffectPhase { upcoming, onset, comeup, peak, offset, after, over }

const Map<EffectPhase, String> kEffectPhaseLabels = {
  EffectPhase.upcoming: '尚未开始',
  EffectPhase.onset: '潜伏起效',
  EffectPhase.comeup: '药效上升',
  EffectPhase.peak: '药效峰值',
  EffectPhase.offset: '平稳回落',
  EffectPhase.after: '余效期',
  EffectPhase.over: '已消退',
};

class EffectCourse {
  const EffectCourse({
    required this.firstEffectsH,
    required this.peakStartH,
    required this.peakEndH,
    required this.overH,
    this.afterEndH,
    required this.ceiling,
    required this.hasExactDuration,
  });

  final double firstEffectsH;
  final double peakStartH;
  final double peakEndH;
  final double overH;
  final double? afterEndH;
  final double ceiling;
  final bool hasExactDuration;
}

class EffectDoseEvent {
  const EffectDoseEvent({
    required this.doseId,
    required this.drugId,
    required this.drugName,
    this.zhName,
    required this.route,
    required this.doseAmount,
    required this.displayUnit,
    required this.timeH,
    required this.course,
  });

  final String doseId;
  final String drugId;
  final String drugName;
  final String? zhName;
  final String route;
  final double doseAmount;
  final String displayUnit;
  final double timeH;
  final EffectCourse course;
}

class EffectSeries {
  const EffectSeries({
    required this.drugId,
    required this.name,
    this.zhName,
    required this.hasExactDuration,
    required this.doses,
    required this.timeH,
    required this.intensity,
    this.rawIntensity = const [],
    this.receptorR = const [],
  });

  final String drugId;
  final String name;
  final String? zhName;
  final bool hasExactDuration;
  final List<EffectDoseEvent> doses;
  final List<double> timeH;

  /// Effective subjective effect intensity (modulated by receptor sensitivity R(t)).
  final List<double> intensity;

  /// Baseline naive subjective effect intensity (R = 1.0, zero tolerance).
  final List<double> rawIntensity;

  /// Sampled receptor sensitivity R(t) aligned to [timeH].
  final List<double> receptorR;
}

bool hasJournalTag(DrugRecord? drug) {
  if (drug == null) return false;
  if (drug.tags.any((t) => t.trim().toLowerCase() == 'journal')) return true;
  if (drug.category?.trim().toLowerCase() == 'journal') return true;
  if (drug.groupId.trim().toLowerCase() == 'journal') return true;
  return false;
}

bool isEffectJournalDrug(DrugRecord? drug) {
  if (drug == null) return false;
  if (drug.source == DrugSource.journal) return true;
  return drug.source == DrugSource.custom && hasJournalTag(drug);
}

DurationPhase? _findMatchingPhase(DrugRecord drug, String route) {
  final map = drug.durationPhases;
  if (map == null || map.isEmpty) return null;
  final rLow = (route.isEmpty ? 'oral' : route).toLowerCase();
  for (final e in map.entries) {
    if (e.key.toLowerCase() == rLow) return e.value;
  }
  return map.values.first;
}

({double firstEffectsH, double peakStartH, double peakEndH, double overH})
_synthesizeCourseFromPk(DrugRecord drug, String route) {
  final rLow = (route.isEmpty ? 'oral' : route).toLowerCase();
  final rp = drug.routeParams?[rLow];
  final merged = rp != null ? {...drug.parameters, ...rp} : drug.parameters;
  final model = createOneCompartment(merged);
  final isIv = rLow == 'intravenous' || merged['iv_bolus'] == 1;

  final hl = merged['half_life'];
  final halfLife = (hl != null && hl > 0) ? hl : math.ln2 / model.ke;
  final spanH = math.min(24.0 * 7, math.max(2.0, halfLife * 6));
  const samples = 240;
  final dt = spanH / samples;

  final vals = List<double>.filled(samples + 1, 0.0);
  var peak = 0.0;
  var peakIdx = 0;

  if (isIv) {
    peak = 1.0;
    peakIdx = 0;
    for (var i = 0; i <= samples; i++) {
      vals[i] = math.exp(-model.ke * i * dt);
    }
  } else {
    for (var i = 0; i <= samples; i++) {
      final v = oneCompartmentAmount(i * dt, 1.0, model);
      vals[i] = v;
      if (v > peak) {
        peak = v;
        peakIdx = i;
      }
    }
  }

  if (peak <= 0) {
    return (firstEffectsH: 0.25, peakStartH: 0.75, peakEndH: 2.0, overH: 5.0);
  }

  var firstEffectsH = isIv ? 0.01 : 0.1;
  var peakStartH = isIv ? 0.05 : math.max(0.15, peakIdx * dt);
  var peakEndH = math.max(peakStartH + 0.15, peakIdx * dt);
  var overH = math.max(peakEndH + 0.25, halfLife * 2.5);

  for (var i = 1; i <= peakIdx; i++) {
    final frac = vals[i] / peak;
    if (frac >= 0.08) {
      firstEffectsH = i * dt;
      break;
    }
  }
  for (var i = 1; i <= peakIdx; i++) {
    final frac = vals[i] / peak;
    if (frac >= 0.82) {
      peakStartH = math.max(firstEffectsH + 0.03, i * dt);
      break;
    }
  }
  for (var i = peakIdx; i <= samples; i++) {
    final frac = vals[i] / peak;
    if (frac >= 0.82) {
      peakEndH = math.max(peakStartH + 0.05, i * dt);
    }
    if (frac >= 0.12) {
      overH = math.max(peakEndH + 0.1, i * dt);
    }
  }

  if (isIv) {
    firstEffectsH = 0.005;
    peakStartH = 0.025;
  }

  final outPeakStart = math.max(firstEffectsH + 0.02, peakStartH);
  final outPeakEnd = math.max(outPeakStart + 0.05, peakEndH);
  final outOver = math.max(outPeakEnd + 0.1, overH);
  return (
    firstEffectsH: firstEffectsH,
    peakStartH: outPeakStart,
    peakEndH: outPeakEnd,
    overH: outOver,
  );
}

EffectCourse resolveEffectCourse(
  DrugRecord drug,
  DoseRecord dose, {
  double? referenceDoseMg,
}) {
  final commonMg = drug.parameters['common_dose_mg'];
  final refMg = (commonMg != null && commonMg > 0) ? commonMg : referenceDoseMg;

  final strength = (refMg != null && refMg > 0 && dose.doseAmount > 0)
      ? (commonMg != null
            ? dose.doseAmount / refMg
            : 0.78 * (dose.doseAmount / refMg))
      : 0.78;

  final ceiling = math.min(1.15, math.max(0.35, strength)) / 1.15;

  final phase = _findMatchingPhase(drug, dose.route);
  if (phase != null) {
    final firstEffectsH = math.max(0.0, phase.onsetH ?? 0.0);
    final fallbackTotal = (phase.totalH != null && phase.totalH! > 0)
        ? phase.totalH!
        : 4.0;
    final comeupH = (phase.comeupH != null && phase.comeupH! > 0)
        ? phase.comeupH!
        : math.max(
            0.03,
            math.min(0.45, (phase.peakH ?? fallbackTotal * 0.35) * 0.25),
          );
    final peakStartH = firstEffectsH + comeupH;
    final peakH = (phase.peakH != null && phase.peakH! > 0)
        ? phase.peakH!
        : math.max(0.2, (fallbackTotal - peakStartH) * 0.45);
    final peakEndH = peakStartH + peakH;
    final offsetH = (phase.offsetH != null && phase.offsetH! > 0)
        ? phase.offsetH!
        : math.max(
            0.2,
            fallbackTotal > peakEndH ? fallbackTotal - peakEndH : peakH * 0.8,
          );
    final overH = peakEndH + offsetH;
    final afterEndH = (phase.afterH != null && phase.afterH! > 0)
        ? overH + phase.afterH!
        : null;

    return EffectCourse(
      firstEffectsH: firstEffectsH,
      peakStartH: peakStartH,
      peakEndH: peakEndH,
      overH: overH,
      afterEndH: afterEndH,
      ceiling: ceiling,
      hasExactDuration: true,
    );
  }

  final synth = _synthesizeCourseFromPk(drug, dose.route);
  return EffectCourse(
    firstEffectsH: synth.firstEffectsH,
    peakStartH: synth.peakStartH,
    peakEndH: synth.peakEndH,
    overH: synth.overH,
    ceiling: ceiling,
    hasExactDuration: false,
  );
}

double _sampleCubicBezierYAtX(
  double targetX,
  double x0,
  double y0,
  double x1,
  double y1,
  double x2,
  double y2,
  double x3,
  double y3,
) {
  final span = x3 - x0;
  if (span <= 1e-9) return y3;
  if (targetX <= x0) return y0;
  if (targetX >= x3) return y3;

  double evalX(double u) {
    final inv = 1.0 - u;
    return inv * inv * inv * x0 +
        3 * inv * inv * u * x1 +
        3 * inv * u * u * x2 +
        u * u * u * x3;
  }

  double evalXDeriv(double u) {
    final inv = 1.0 - u;
    return 3 * inv * inv * (x1 - x0) +
        6 * inv * u * (x2 - x1) +
        3 * u * u * (x3 - x2);
  }

  var lo = 0.0;
  var hi = 1.0;
  var u = (targetX - x0) / span;
  for (var iter = 0; iter < 12; iter++) {
    final err = evalX(u) - targetX;
    if (err.abs() < 1e-6 * span) break;
    if (err > 0) {
      hi = u;
    } else {
      lo = u;
    }
    final d = evalXDeriv(u);
    final next = d.abs() > 1e-9 ? u - err / d : 0.5 * (lo + hi);
    u = (next > lo && next < hi) ? next : 0.5 * (lo + hi);
  }

  final inv = 1.0 - u;
  return inv * inv * inv * y0 +
      3 * inv * inv * u * y1 +
      3 * inv * u * u * y2 +
      u * u * u * y3;
}

double evalEffectCourseAt(double tauH, EffectCourse course) {
  if (!tauH.isFinite || tauH < 0 || tauH > course.overH) return 0;

  final w = course.firstEffectsH;
  final re = course.peakStartH;
  final j = course.peakEndH;
  final end = course.overH;
  final u = course.ceiling;

  if (tauH <= w) {
    return w > 1e-6 ? 0.01 * (tauH / w) : 0.01;
  }
  if (tauH <= re) {
    return _sampleCubicBezierYAtX(
      tauH,
      w,
      0.01,
      w + (re - w) * 0.55,
      0.04 * u,
      w + (re - w) * 0.60,
      u,
      re,
      u,
    );
  }
  if (tauH <= j) {
    return u;
  }
  return _sampleCubicBezierYAtX(
    tauH,
    j,
    u,
    j + (end - j) * 0.45,
    u,
    j + (end - j) * 0.50,
    0.02,
    end,
    0.0,
  );
}

class EffectCurveSegments {
  const EffectCurveSegments({
    required this.t0,
    required this.tOnset,
    required this.tComeupC1,
    required this.tComeupC2,
    required this.tPeakStart,
    required this.tPeakEnd,
    required this.tOffsetC1,
    required this.tOffsetC2,
    required this.tOver,
    required this.ceiling,
  });

  final double t0;
  final double tOnset;
  final (double, double) tComeupC1;
  final (double, double) tComeupC2;
  final double tPeakStart;
  final double tPeakEnd;
  final (double, double) tOffsetC1;
  final (double, double) tOffsetC2;
  final double tOver;
  final double ceiling;
}

EffectCurveSegments getEffectCurveSegments(
  double doseTimeH,
  EffectCourse course,
) {
  final w = course.firstEffectsH;
  final re = course.peakStartH;
  final j = course.peakEndH;
  final end = course.overH;
  final u = course.ceiling;
  return EffectCurveSegments(
    t0: doseTimeH,
    tOnset: doseTimeH + w,
    tComeupC1: (doseTimeH + w + (re - w) * 0.55, 0.04 * u),
    tComeupC2: (doseTimeH + w + (re - w) * 0.60, u),
    tPeakStart: doseTimeH + re,
    tPeakEnd: doseTimeH + j,
    tOffsetC1: (doseTimeH + j + (end - j) * 0.45, u),
    tOffsetC2: (doseTimeH + j + (end - j) * 0.50, 0.02),
    tOver: doseTimeH + end,
    ceiling: u,
  );
}

EffectPhase getEffectPhase(double tauH, EffectCourse course) {
  if (tauH < 0) return EffectPhase.upcoming;
  if (tauH < course.firstEffectsH) return EffectPhase.onset;
  if (tauH < course.peakStartH) return EffectPhase.comeup;
  if (tauH < course.peakEndH) return EffectPhase.peak;
  if (tauH < course.overH) return EffectPhase.offset;
  if (course.afterEndH != null && tauH < course.afterEndH!) {
    return EffectPhase.after;
  }
  return EffectPhase.over;
}

List<EffectSeries> simulateEffectSeries(
  List<DoseRecord> doses,
  DrugRecord? Function(String drugId) resolveDrug,
) {
  final buckets = <String, ({DrugRecord drug, List<DoseRecord> doses})>{};

  for (final dose in doses) {
    if (dose.route.toLowerCase() == 'patchremove') continue;
    final drug = resolveDrug(dose.drugId);
    if (drug == null || !isEffectJournalDrug(drug)) continue;
    final bucket = buckets.putIfAbsent(
      drug.drugId,
      () => (drug: drug, doses: []),
    );
    bucket.doses.add(dose);
  }

  final series = <EffectSeries>[];

  for (final entry in buckets.values) {
    final drug = entry.drug;
    final sorted = [...entry.doses]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final positiveAmts =
        sorted.map((d) => d.doseAmount).where((v) => v > 0).toList()..sort();
    final medianMg = positiveAmts.isNotEmpty
        ? positiveAmts[positiveAmts.length ~/ 2]
        : null;

    final events = <EffectDoseEvent>[];
    var minT = double.infinity;
    var maxT = double.negativeInfinity;
    var anyExact = false;

    for (final d in sorted) {
      final course = resolveEffectCourse(drug, d, referenceDoseMg: medianMg);
      if (course.hasExactDuration) anyExact = true;
      final endT = d.timestamp + course.overH;
      if (d.timestamp < minT) minT = d.timestamp;
      if (endT > maxT) maxT = endT;

      final routeLower = (d.route.isEmpty ? 'oral' : d.route).toLowerCase();
      String? matchedUnit;
      for (final r in drug.routes) {
        if (r.route.toLowerCase() == routeLower) {
          matchedUnit = r.unit;
          break;
        }
      }
      final unit =
          d.inputUnit ??
          matchedUnit ??
          (drug.doseUnit.isNotEmpty ? drug.doseUnit : 'mg');

      events.add(
        EffectDoseEvent(
          doseId: d.doseId,
          drugId: drug.drugId,
          drugName: drug.name,
          zhName: drug.zhName,
          route: d.route.isEmpty ? 'oral' : d.route,
          doseAmount: d.doseAmount,
          displayUnit: unit,
          timeH: d.timestamp,
          course: course,
        ),
      );
    }

    final startTime = minT - 0.5;
    final endTime = maxT + 1.0;
    final span = math.max(1.0, endTime - startTime);
    final steps = math.min(1800, math.max(240, (span / 0.05).ceil()));
    final stepSize = span / (steps - 1);
    final invStep = 1.0 / stepSize;

    final survival = Float64List(steps)..fillRange(0, steps, 1.0);
    for (final ev in events) {
      final iStart = math.max(0, ((ev.timeH - startTime) * invStep).floor());
      final iEnd = math.min(
        steps - 1,
        ((ev.timeH + ev.course.overH - startTime) * invStep).ceil(),
      );
      for (var i = iStart; i <= iEnd; i++) {
        final tau = startTime + i * stepSize - ev.timeH;
        if (tau >= 0 && tau <= ev.course.overH) {
          final y = evalEffectCourseAt(tau, ev.course);
          if (y > 0) {
            survival[i] *= 1.0 - math.min(1.0, y);
          }
        }
      }
    }

    final timeH = List<double>.generate(steps, (i) => startTime + i * stepSize);
    final intensity = List<double>.generate(
      steps,
      (i) => math.min(1.0, math.max(0.0, 1.0 - survival[i])),
    );

    series.add(
      EffectSeries(
        drugId: drug.drugId,
        name: drug.name,
        zhName: drug.zhName,
        hasExactDuration: anyExact,
        doses: events,
        timeH: timeH,
        intensity: intensity,
        rawIntensity: intensity,
        receptorR: List<double>.filled(steps, 1.0),
      ),
    );
  }

  return series..sort((a, b) => a.name.compareTo(b.name));
}
