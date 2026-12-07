import 'dart:math' as math;

import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/engine_store.dart';

class PlanAdherenceRow {
  const PlanAdherenceRow({
    required this.plan,
    required this.completedCount,
    required this.scheduledCount,
  });

  final Plan plan;
  final int completedCount;
  final int scheduledCount;

  double get ratio =>
      scheduledCount > 0 ? (completedCount / scheduledCount).clamp(0.0, 1.0) : 0.0;
}

class AdherenceDayCell {
  const AdherenceDayCell({
    required this.day,
    required this.completed,
    required this.scheduled,
  });

  final DateTime day;
  final int completed;
  final int scheduled;

  double get ratio =>
      scheduled > 0 ? (completed / scheduled).clamp(0.0, 1.0) : -1.0;
}

class AdherenceReport {
  const AdherenceReport({
    required this.completedCount,
    required this.scheduledCount,
    required this.streakDays,
    required this.perPlan,
    required this.dailyCells,
  });

  final int completedCount;
  final int scheduledCount;
  final int streakDays;
  final List<PlanAdherenceRow> perPlan;
  final List<AdherenceDayCell> dailyCells;

  bool get hasPlans => perPlan.isNotEmpty;
  int get overallPct => scheduledCount > 0
      ? ((completedCount / scheduledCount).clamp(0.0, 1.0) * 100).round()
      : 0;
}

AdherenceReport computeAdherenceReport({
  required List<Plan> plans,
  required List<DisplayDose> doses,
  DateTime? now,
  int windowDays = 14,
}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final configuredPlans = plans.where((p) => p.isConfigured).toList();
  if (configuredPlans.isEmpty) {
    return const AdherenceReport(
      completedCount: 0,
      scheduledCount: 0,
      streakDays: 0,
      perPlan: [],
      dailyCells: [],
    );
  }

  // Group doses by (dayKey, drugId) -> count
  final doseCounts = <String, int>{};
  final minDay = today.subtract(Duration(days: windowDays - 1));
  final minS = minDay.millisecondsSinceEpoch / 1000.0;
  for (final d in doses) {
    if (d.timestamp < minS) continue;
    final dt = DateTime.fromMillisecondsSinceEpoch((d.timestamp * 1000).round());
    final key = '${formatDayKey(dt)}::${d.drugId}';
    doseCounts[key] = (doseCounts[key] ?? 0) + 1;
  }

  final planCompleted = <String, int>{for (final p in configuredPlans) p.id: 0};
  final planScheduled = <String, int>{for (final p in configuredPlans) p.id: 0};
  final cells = <AdherenceDayCell>[];

  var totalCompleted = 0;
  var totalScheduled = 0;

  for (var offset = windowDays - 1; offset >= 0; offset--) {
    final day = today.subtract(Duration(days: offset));
    final dayKey = formatDayKey(day);
    final weekday = day.weekday;
    var dayDone = 0;
    var daySched = 0;

    // Distribute doses per drug across plans scheduled on this weekday
    final usedByDrug = <String, int>{};
    for (final plan in configuredPlans) {
      final slots = plan.slotsForWeekday(weekday);
      final need = slots.length;
      if (need <= 0) continue;
      final available =
          (doseCounts['$dayKey::${plan.drugId}'] ?? 0) -
          (usedByDrug[plan.drugId] ?? 0);
      final done = math.min(need, math.max(0, available));
      usedByDrug[plan.drugId] = (usedByDrug[plan.drugId] ?? 0) + done;
      planCompleted[plan.id] = (planCompleted[plan.id] ?? 0) + done;
      planScheduled[plan.id] = (planScheduled[plan.id] ?? 0) + need;
      dayDone += done;
      daySched += need;
    }

    totalCompleted += dayDone;
    totalScheduled += daySched;
    cells.add(
      AdherenceDayCell(day: day, completed: dayDone, scheduled: daySched),
    );
  }

  // Compute consecutive streak ending today (or yesterday if today is not yet over)
  var streak = 0;
  for (var i = cells.length - 1; i >= 0; i--) {
    final c = cells[i];
    if (c.scheduled == 0) continue;
    if (c.completed >= c.scheduled) {
      streak++;
    } else if (i == cells.length - 1 && c.completed == 0) {
      // Allow today still in progress without breaking yesterday's streak
      continue;
    } else {
      break;
    }
  }

  final rows = [
    for (final p in configuredPlans)
      PlanAdherenceRow(
        plan: p,
        completedCount: planCompleted[p.id] ?? 0,
        scheduledCount: planScheduled[p.id] ?? 0,
      ),
  ];

  return AdherenceReport(
    completedCount: totalCompleted,
    scheduledCount: totalScheduled,
    streakDays: streak,
    perPlan: rows,
    dailyCells: cells,
  );
}

class InBodyPkItem {
  const InBodyPkItem({
    required this.drugId,
    required this.name,
    required this.groupId,
    required this.currentValue,
    required this.peakValue,
    required this.unit,
    required this.calibrated,
    this.halfLifeH,
    this.clearanceEtaH,
  });

  final String drugId;
  final String name;
  final String groupId;
  final double currentValue;
  final double peakValue;
  final String unit;
  final bool calibrated;
  final double? halfLifeH;
  final double? clearanceEtaH;

  double get ratioOfPeak =>
      peakValue > 1e-9 ? (currentValue / peakValue).clamp(0.0, 1.0) : 0.0;
}

class InBodyPdItem {
  const InBodyPdItem({
    required this.drugId,
    required this.name,
    required this.intensity,
    required this.phase,
    required this.targetGroup,
    required this.receptorR,
    required this.isMaintenance,
    required this.remainingH,
  });

  final String drugId;
  final String name;
  final double intensity;
  final EffectPhase phase;
  final PdTargetGroup targetGroup;
  final double receptorR;
  final bool isMaintenance;
  final double remainingH;
}

class InBodySnapshotReport {
  const InBodySnapshotReport({required this.pkItems, required this.pdItems});

  final List<InBodyPkItem> pkItems;
  final List<InBodyPdItem> pdItems;

  int get totalActive => pkItems.length + pdItems.length;
  bool get isEmpty => pkItems.isEmpty && pdItems.isEmpty;
}

InBodySnapshotReport computeInBodySnapshot({
  required ValenceAppController ctrl,
  required double nowH,
  required VlLocale loc,
}) {
  final pkItems = <InBodyPkItem>[];
  for (final s in ctrl.engine.summaries) {
    final val = s.calibratedCurrent ?? s.current;
    final peak = s.calibratedPeak ?? s.peak;
    if (val <= 1e-4 || (peak > 1e-6 && val / peak < 0.015)) continue;
    DrugRecord? matched;
    for (final d in ctrl.engine.allDrugs) {
      if (d.groupId == s.groupId || d.name == s.name) {
        matched = d;
        break;
      }
    }
    final displayName = getDrugPrimaryNameFromParts(
      drugId: matched?.drugId,
      name: s.name,
      zhName: s.zhName,
      locale: loc,
    );
    final hl = extractDrugHalfLifeH(matched);
    double? etaH;
    if (hl != null && hl > 0 && peak > 1e-6 && val > peak * 0.02) {
      final ke = math.ln2 / hl;
      etaH = math.log(val / (peak * 0.02)) / ke;
    }
    pkItems.add(
      InBodyPkItem(
        drugId: matched?.drugId ?? '',
        name: displayName,
        groupId: s.groupId,
        currentValue: val,
        peakValue: peak,
        unit: s.unit,
        calibrated: s.hasCalibration && s.calibratedCurrent != null,
        halfLifeH: hl,
        clearanceEtaH: etaH,
      ),
    );
  }
  pkItems.sort((a, b) => b.ratioOfPeak.compareTo(a.ratioOfPeak));

  final pdItems = <InBodyPdItem>[];
  for (final es in ctrl.engine.effectSummaries) {
    if (es.phase == EffectPhase.over ||
        es.phase == EffectPhase.upcoming ||
        es.currentIntensity <= 0.01) {
      continue;
    }
    final displayName = getDrugPrimaryNameFromParts(
      drugId: es.drugId,
      name: es.name,
      zhName: es.zhName,
      locale: loc,
    );
    pdItems.add(
      InBodyPdItem(
        drugId: es.drugId,
        name: displayName,
        intensity: es.currentIntensity,
        phase: es.phase,
        targetGroup: es.targetGroup,
        receptorR: es.currentReceptorR,
        isMaintenance: es.isMaintenance,
        remainingH: math.max(0.0, es.overTimeH - nowH),
      ),
    );
  }
  pdItems.sort((a, b) => b.intensity.compareTo(a.intensity));

  return InBodySnapshotReport(pkItems: pkItems, pdItems: pdItems);
}

double? extractDrugHalfLifeH(DrugRecord? drug) {
  if (drug == null) return null;
  final hl = drug.parameters['half_life'];
  if (hl != null && hl.isFinite && hl > 0) return hl;
  final ke =
      drug.parameters['ke'] ??
      drug.parameters['k_clear'] ??
      drug.parameters['oral_ke'];
  if (ke != null && ke.isFinite && ke > 0) return math.ln2 / ke;
  final k1Slow = drug.parameters['k1_slow'];
  if (k1Slow != null && k1Slow.isFinite && k1Slow > 0) {
    return math.ln2 / k1Slow;
  }
  return null;
}

class ReceptorLoadSystem {
  const ReceptorLoadSystem({
    required this.id,
    required this.label,
    required this.values,
    required this.currentLoad,
    required this.peakLoad,
    required this.avgLoad,
    required this.contributors,
    this.avgReceptorR = 1.0,
  });

  final String id;
  final String label;
  final List<double> values;
  final double currentLoad;
  final double peakLoad;
  final double avgLoad;
  final List<String> contributors;
  final double avgReceptorR;
}

class ReceptorLoadReport {
  const ReceptorLoadReport({
    required this.timeGridH,
    required this.systems,
  });

  final List<double> timeGridH;
  final List<ReceptorLoadSystem> systems;

  bool get isEmpty => systems.isEmpty;
}

ReceptorLoadReport computeReceptorLoadReport({
  required ValenceAppController ctrl,
  required double nowH,
  required double windowHours,
  required VlLocale loc,
  int sampleCount = 72,
}) {
  final startH = nowH - windowHours;
  final stepH = windowHours / math.max(1, sampleCount - 1);
  final grid = List<double>.generate(
    sampleCount,
    (i) => startH + i * stepH,
    growable: false,
  );
  final it = getInsightsToolsMessages(loc);
  final isZh = it.isZh;
  final applyTol = ctrl.prefs.toleranceAttenuationEnabled;

  // Group effectSeries by PdTargetGroup (or drugId for individual)
  final grouped = <String, List<EffectSeries>>{};
  final labels = <String, String>{};

  for (final s in ctrl.engine.effectSeries) {
    final grp = s.targetGroup;
    final key = grp == PdTargetGroup.individual ? 'ind:${s.drugId}' : grp.id;
    grouped.putIfAbsent(key, () => []).add(s);
    labels[key] = grp == PdTargetGroup.individual
        ? getDrugPrimaryNameFromParts(
            drugId: s.drugId,
            name: s.name,
            zhName: s.zhName,
            locale: loc,
          )
        : targetGroupDisplayName(grp, isZh: isZh);
  }

  final systems = <ReceptorLoadSystem>[];
  for (final entry in grouped.entries) {
    final seriesList = entry.value;
    final values = List<double>.filled(sampleCount, 0.0);
    var peak = 0.0;
    var sum = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final t = grid[i];
      // Probabilistic / competitive saturation across multiple series on the same receptor
      var residual = 1.0;
      for (final s in seriesList) {
        final v = s
            .interpolateIntensity(t, applyTolerance: applyTol)
            .clamp(0.0, 1.0);
        residual *= (1.0 - v);
      }
      final combined = (1.0 - residual).clamp(0.0, 1.0);
      values[i] = combined;
      if (combined > peak) peak = combined;
      sum += combined;
    }
    if (peak <= 0.01) continue;
    final current = values.last;
    final avg = sum / sampleCount;
    final contributors = <String>{
      for (final s in seriesList)
        getDrugPrimaryNameFromParts(
          drugId: s.drugId,
          name: s.name,
          zhName: s.zhName,
          locale: loc,
        ),
    }.toList();
    var rSum = 0.0;
    for (final s in seriesList) {
      rSum += s.interpolateReceptorR(nowH);
    }
    systems.add(
      ReceptorLoadSystem(
        id: entry.key,
        label: labels[entry.key] ?? entry.key,
        values: values,
        currentLoad: current,
        peakLoad: peak,
        avgLoad: avg,
        contributors: contributors,
        avgReceptorR: (rSum / seriesList.length).clamp(0.05, 1.0),
      ),
    );
  }

  // Also include active Endocrine (PK-only) systems normalized against their peak
  for (final pk in ctrl.engine.rawResults) {
    if (pk.timeH.isEmpty || pk.concentrations.isEmpty) continue;
    final maxConc = pk.concentrations.reduce(math.max);
    if (maxConc <= 1e-6) continue;
    final values = List<double>.filled(sampleCount, 0.0);
    var peak = 0.0;
    var sum = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final c =
          interpolateConcentration(pk.timeH, pk.concentrations, grid[i]) ?? 0.0;
      final norm = (c / maxConc).clamp(0.0, 1.0);
      values[i] = norm;
      if (norm > peak) peak = norm;
      sum += norm;
    }
    if (peak <= 0.02) continue;
    final gid = pk.groupId.isNotEmpty ? pk.groupId : pk.drugName;
    final key = 'endo:$gid';
    final name = getDrugPrimaryNameFromParts(
      name: pk.drugName,
      zhName: pk.zhName,
      locale: loc,
    );
    systems.add(
      ReceptorLoadSystem(
        id: key,
        label: it.endocrineAxisLabel(name, gid),
        values: values,
        currentLoad: values.last,
        peakLoad: peak,
        avgLoad: sum / sampleCount,
        contributors: [name],
      ),
    );
  }

  systems.sort((a, b) {
    final c = b.currentLoad.compareTo(a.currentLoad);
    if (c != 0) return c;
    return b.peakLoad.compareTo(a.peakLoad);
  });

  return ReceptorLoadReport(timeGridH: grid, systems: systems);
}

class SubstanceIntervalStat {
  const SubstanceIntervalStat({
    required this.drugId,
    required this.name,
    required this.doseCount,
    required this.avgIntervalH,
  });

  final String drugId;
  final String name;
  final int doseCount;
  final double? avgIntervalH;
}

class DosingPatternsReport {
  const DosingPatternsReport({
    required this.totalDoses,
    required this.timeOfDayBuckets,
    required this.weekdayBuckets,
    required this.intervals,
  });

  final int totalDoses;
  final List<int> timeOfDayBuckets; // length 4: 0-6, 6-12, 12-18, 18-24
  final List<int> weekdayBuckets; // length 7: Mon..Sun
  final List<SubstanceIntervalStat> intervals;

  bool get isEmpty => totalDoses == 0;
}

DosingPatternsReport computeDosingPatterns({
  required List<DisplayDose> doses,
  required List<DrugRecord> allDrugs,
  required VlLocale loc,
}) {
  if (doses.isEmpty) {
    return const DosingPatternsReport(
      totalDoses: 0,
      timeOfDayBuckets: [0, 0, 0, 0],
      weekdayBuckets: [0, 0, 0, 0, 0, 0, 0],
      intervals: [],
    );
  }

  final tod = List<int>.filled(4, 0);
  final wd = List<int>.filled(7, 0);
  final timesByDrug = <String, List<double>>{};
  final fallbackName = <String, String>{};

  for (final d in doses) {
    final dt = DateTime.fromMillisecondsSinceEpoch((d.timestamp * 1000).round());
    tod[(dt.hour ~/ 6).clamp(0, 3)] += 1;
    wd[(dt.weekday - 1).clamp(0, 6)] += 1;
    timesByDrug.putIfAbsent(d.drugId, () => []).add(d.timeH);
    fallbackName[d.drugId] = d.drugName;
  }

  final intervals = <SubstanceIntervalStat>[];
  for (final entry in timesByDrug.entries) {
    final ts = entry.value..sort();
    double? avgH;
    if (ts.length >= 2) {
      var sum = 0.0;
      var count = 0;
      for (var i = 1; i < ts.length; i++) {
        final diff = ts[i] - ts[i - 1];
        if (diff > 0.05) {
          sum += diff;
          count++;
        }
      }
      if (count > 0) avgH = sum / count;
    }
    intervals.add(
      SubstanceIntervalStat(
        drugId: entry.key,
        name: resolveDisplayDrugName(
          entry.key,
          fallbackName[entry.key] ?? entry.key,
          allDrugs,
          loc,
        ),
        doseCount: ts.length,
        avgIntervalH: avgH,
      ),
    );
  }
  intervals.sort((a, b) => b.doseCount.compareTo(a.doseCount));

  return DosingPatternsReport(
    totalDoses: doses.length,
    timeOfDayBuckets: tod,
    weekdayBuckets: wd,
    intervals: intervals,
  );
}

String formatCompactDurationH(double hours, VlLocale loc) {
  if (!hours.isFinite || hours <= 0) return '0h';
  final it = getInsightsToolsMessages(loc);
  if (hours < 1.0) {
    final m = math.max(1, (hours * 60).round());
    return it.formatDurationMin(m);
  }
  if (hours < 48.0) {
    final hStr = hours >= 10
        ? hours.toStringAsFixed(0)
        : hours.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return it.formatDurationHour(hStr);
  }
  final dStr = (hours / 24.0).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  return it.formatDurationDay(dStr);
}

class MoodTimeBucket {
  const MoodTimeBucket({
    required this.bucketIndex,
    required this.count,
    required this.meanValence,
    required this.meanArousal,
  });

  /// 0 = morning (05–11), 1 = afternoon (11–17), 2 = evening (17–22),
  /// 3 = late night (22–05).
  final int bucketIndex;
  final int count;
  final double meanValence;
  final double meanArousal;
}

class MoodTagImpact {
  const MoodTagImpact({
    required this.tagId,
    required this.isContextOrCustom,
    required this.count,
    required this.meanValence,
    required this.meanArousal,
    required this.deltaValence,
  });

  final String tagId;
  final bool isContextOrCustom;
  final int count;
  final double meanValence;
  final double meanArousal;
  final double deltaValence;
}

class MoodPatternsReport {
  const MoodPatternsReport({
    required this.totalEntries,
    required this.meanValence,
    required this.meanArousal,
    required this.meanSpread,
    required this.timeOfDayBuckets,
    required this.quadrantCounts,
    required this.tagImpacts,
  });

  final int totalEntries;
  final double meanValence;
  final double meanArousal;
  final double meanSpread;
  final List<MoodTimeBucket> timeOfDayBuckets;
  final Map<VlQuadrantZone, int> quadrantCounts;
  final List<MoodTagImpact> tagImpacts;

  bool get isEmpty => totalEntries == 0;
}

MoodPatternsReport computeMoodPatternsReport({
  required List<FeelingEntry> entries,
  DateTime? now,
  int? windowDays,
}) {
  final ref = now ?? DateTime.now();
  final minH = windowDays != null
      ? dateTimeToEpochHours(ref.subtract(Duration(days: windowDays)))
      : double.negativeInfinity;
  final filtered = [
    for (final e in entries)
      if (e.timeH >= minH) e,
  ];
  if (filtered.isEmpty) {
    return const MoodPatternsReport(
      totalEntries: 0,
      meanValence: 0,
      meanArousal: 0,
      meanSpread: 0,
      timeOfDayBuckets: [
        MoodTimeBucket(bucketIndex: 0, count: 0, meanValence: 0, meanArousal: 0),
        MoodTimeBucket(bucketIndex: 1, count: 0, meanValence: 0, meanArousal: 0),
        MoodTimeBucket(bucketIndex: 2, count: 0, meanValence: 0, meanArousal: 0),
        MoodTimeBucket(bucketIndex: 3, count: 0, meanValence: 0, meanArousal: 0),
      ],
      quadrantCounts: {},
      tagImpacts: [],
    );
  }

  var sumV = 0.0;
  var sumA = 0.0;
  var sumS = 0.0;
  final bucketCounts = [0, 0, 0, 0];
  final bucketV = [0.0, 0.0, 0.0, 0.0];
  final bucketA = [0.0, 0.0, 0.0, 0.0];
  final quadCounts = <VlQuadrantZone, int>{
    VlQuadrantZone.highPositive: 0,
    VlQuadrantZone.lowPositive: 0,
    VlQuadrantZone.highNegative: 0,
    VlQuadrantZone.lowNegative: 0,
    VlQuadrantZone.neutral: 0,
  };
  final tagV = <String, double>{};
  final tagA = <String, double>{};
  final tagN = <String, int>{};

  for (final e in filtered) {
    sumV += e.valence;
    sumA += e.arousal;
    sumS += e.spread;
    final hr = e.timestamp.hour;
    final bi = (hr >= 5 && hr < 11)
        ? 0
        : (hr >= 11 && hr < 17)
        ? 1
        : (hr >= 17 && hr < 22)
        ? 2
        : 3;
    bucketCounts[bi]++;
    bucketV[bi] += e.valence;
    bucketA[bi] += e.arousal;
    quadCounts[e.zone] = (quadCounts[e.zone] ?? 0) + 1;
    for (final tag in e.tags.toSet()) {
      tagV[tag] = (tagV[tag] ?? 0.0) + e.valence;
      tagA[tag] = (tagA[tag] ?? 0.0) + e.arousal;
      tagN[tag] = (tagN[tag] ?? 0) + 1;
    }
  }

  final n = filtered.length;
  final meanV = sumV / n;
  final meanA = sumA / n;
  final meanS = sumS / n;

  final buckets = [
    for (var i = 0; i < 4; i++)
      MoodTimeBucket(
        bucketIndex: i,
        count: bucketCounts[i],
        meanValence: bucketCounts[i] > 0 ? bucketV[i] / bucketCounts[i] : 0.0,
        meanArousal: bucketCounts[i] > 0 ? bucketA[i] / bucketCounts[i] : 0.0,
      ),
  ];

  final impacts = <MoodTagImpact>[
    for (final kv in tagN.entries)
      if (kv.value >= 2)
        MoodTagImpact(
          tagId: kv.key,
          isContextOrCustom: FeelingTagCatalog.isContextOrCustomTag(kv.key),
          count: kv.value,
          meanValence: tagV[kv.key]! / kv.value,
          meanArousal: tagA[kv.key]! / kv.value,
          deltaValence: (tagV[kv.key]! / kv.value) - meanV,
        ),
  ]..sort((a, b) {
    final absCmp = b.deltaValence.abs().compareTo(a.deltaValence.abs());
    if (absCmp != 0) return absCmp;
    return b.count.compareTo(a.count);
  });

  return MoodPatternsReport(
    totalEntries: n,
    meanValence: meanV,
    meanArousal: meanA,
    meanSpread: meanS,
    timeOfDayBuckets: buckets,
    quadrantCounts: quadCounts,
    tagImpacts: impacts,
  );
}

String buildClinicalSummaryMarkdown({
  required ValenceAppController ctrl,
  required int? windowDays,
  required Set<String> sections,
  DateTime? now,
  bool? moodOnly,
}) {
  final ref = now ?? DateTime.now();
  final loc = ctrl.locale.locale;
  final it = ctrl.messages.insightsTools;
  final fMsg = ctrl.messages.feelings;
  final isMoodOnly =
      moodOnly ??
      (ctrl.prefs.isFeelingsOnlyMode &&
          sections.length == 1 &&
          sections.contains('feelings'));
  final nowH = dateTimeToEpochHours(ref);
  final minS = windowDays != null
      ? ref.subtract(Duration(days: windowDays)).millisecondsSinceEpoch / 1000.0
      : 0.0;
  final periodDoses = [
    for (final d in ctrl.engine.doses)
      if (d.timestamp >= minS) d,
  ];

  final buf = StringBuffer();
  buf.writeln(
    '# The Valence Project — ${isMoodOnly ? fMsg.moodReportTitle : it.reportsTitle}',
  );
  buf.writeln(
    '- Generated: ${ref.year}-${ref.month.toString().padLeft(2, '0')}-${ref.day.toString().padLeft(2, '0')} '
    '${ref.hour.toString().padLeft(2, '0')}:${ref.minute.toString().padLeft(2, '0')}',
  );
  buf.writeln(
    '- Window: ${windowDays == null ? it.reportRangeAll : '${windowDays}d'}',
  );
  if (!isMoodOnly) {
    buf.writeln('- Body Weight: ${ctrl.engine.weight.toStringAsFixed(1)} kg');
  }
  buf.writeln();

  if (!isMoodOnly && sections.contains('usage')) {
    buf.writeln('## ${it.reportIncludeUsage}');
    if (periodDoses.isEmpty) {
      buf.writeln('- ${it.usageEmptySub}');
    } else {
      final counts = <String, int>{};
      final sumMg = <String, double>{};
      final names = <String, String>{};
      for (final d in periodDoses) {
        counts[d.drugId] = (counts[d.drugId] ?? 0) + 1;
        sumMg[d.drugId] = (sumMg[d.drugId] ?? 0.0) + d.doseAmount;
        names[d.drugId] = resolveDisplayDrugName(
          d.drugId,
          d.drugName,
          ctrl.engine.allDrugs,
          loc,
        );
      }
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final e in sorted) {
        buf.writeln(
          '- ${names[e.key]}: ${e.value}x (${formatDoseAmount(sumMg[e.key] ?? 0)} mg total)',
        );
      }
    }
    buf.writeln();
  }

  if (!isMoodOnly && sections.contains('adherence')) {
    buf.writeln('## ${it.reportIncludeAdherence}');
    final adh = computeAdherenceReport(
      plans: ctrl.engine.plans,
      doses: ctrl.engine.doses,
      now: ref,
      windowDays: math.min(windowDays ?? 30, 30),
    );
    if (!adh.hasPlans) {
      buf.writeln('- ${it.adherenceNoPlansTitle}');
    } else {
      buf.writeln(
        '- ${it.adherenceOverallRate}: ${adh.overallPct}% '
        '(${adh.completedCount}/${adh.scheduledCount}), '
        '${it.adherenceStreakDays(adh.streakDays)}',
      );
      for (final row in adh.perPlan) {
        final pct = (row.ratio * 100).round();
        buf.writeln(
          '  - ${row.plan.name.isNotEmpty ? row.plan.name : row.plan.drugName}: '
          '$pct% (${row.completedCount}/${row.scheduledCount})',
        );
      }
    }
    buf.writeln();
  }

  if (!isMoodOnly && sections.contains('inBody')) {
    buf.writeln('## ${it.reportIncludeInBody}');
    final snap = computeInBodySnapshot(ctrl: ctrl, nowH: nowH, loc: loc);
    if (snap.isEmpty) {
      buf.writeln('- ${it.inBodyEmptySub}');
    } else {
      for (final pk in snap.pkItems) {
        buf.writeln(
          '- [PK] ${pk.name}: ${formatConcentration(pk.currentValue, pk.unit)}'
          '${pk.calibrated ? ' (cal)' : ''}',
        );
      }
      for (final pd in snap.pdItems) {
        buf.writeln(
          '- [PD] ${pd.name}: ${(pd.intensity * 100).round()}% '
          '(R=${(pd.receptorR * 100).round()}%)',
        );
      }
    }
    buf.writeln();
  }

  if (!isMoodOnly && sections.contains('labs')) {
    buf.writeln('## ${it.reportIncludeLabs}');
    final labs = ctrl.engine.labResults;
    if (labs.isEmpty) {
      buf.writeln('- None');
    } else {
      for (final l in labs.take(15)) {
        final dt = epochHoursToDateTime(l.timeH);
        buf.writeln(
          '- ${formatDayDisplay(dt)}: ${l.groupId.isNotEmpty ? l.groupId : 'Lab'} '
          '${formatDoseAmount(l.concValue)} ${l.unit}',
        );
      }
    }
    buf.writeln();
  }

  if (sections.contains('feelings')) {
    buf.writeln('## ${it.reportIncludeFeelings}');
    final moodReport = computeMoodPatternsReport(
      entries: ctrl.feelings.entries,
      now: ref,
      windowDays: windowDays,
    );
    final minH = windowDays != null
        ? dateTimeToEpochHours(ref.subtract(Duration(days: windowDays)))
        : double.negativeInfinity;
    final entries = ctrl.feelings.entries
        .where((e) => e.timeH >= minH)
        .toList();
    if (moodReport.isEmpty) {
      buf.writeln('- None');
    } else {
      String signed(double v) =>
          v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);
      buf.writeln(
        '- Count: ${moodReport.totalEntries} · '
        '${fMsg.moodTriggersMeanValenceLabel} ${signed(moodReport.meanValence)} · '
        '${fMsg.moodTriggersMeanArousalLabel} ${signed(moodReport.meanArousal)} · '
        '${fMsg.moodTriggersMeanSpreadLabel} ${(moodReport.meanSpread * 100).round()}%',
      );

      // Quadrant distribution
      final quadParts = <String>[];
      for (final z in [
        VlQuadrantZone.highPositive,
        VlQuadrantZone.lowPositive,
        VlQuadrantZone.highNegative,
        VlQuadrantZone.lowNegative,
        VlQuadrantZone.neutral,
      ]) {
        final c = moodReport.quadrantCounts[z] ?? 0;
        if (c > 0) {
          final pct = ((c / moodReport.totalEntries) * 100).round();
          quadParts.add('${fMsg.zoneLabel(z)} $pct% ($c)');
        }
      }
      if (quadParts.isNotEmpty) {
        buf.writeln('- ${fMsg.moodTriggersQuadrantHeader}: ${quadParts.join(' · ')}');
      }

      // Circadian rhythm summary
      final activeBuckets = [
        for (final b in moodReport.timeOfDayBuckets)
          if (b.count > 0)
            '${fMsg.moodTriggersTimeBuckets[b.bucketIndex]}: '
            'V ${signed(b.meanValence)} / A ${signed(b.meanArousal)} (n=${b.count})',
      ];
      if (activeBuckets.isNotEmpty) {
        buf.writeln(
          '- ${fMsg.moodTriggersCircadianHeader}: ${activeBuckets.join('; ')}',
        );
      }

      // Tag & trigger co-occurrence impacts
      if (moodReport.tagImpacts.isNotEmpty) {
        buf.writeln();
        buf.writeln('### ${fMsg.moodTriggersTagsHeader}');
        for (final imp in moodReport.tagImpacts.take(8)) {
          buf.writeln(
            '- ${fMsg.tagLabel(imp.tagId)} (n=${imp.count}): '
            'V ${signed(imp.meanValence)} (ΔV ${signed(imp.deltaValence)})',
          );
        }
      }

      // Recent context notes
      final noted = entries
          .where((e) => e.note.trim().isNotEmpty)
          .toList()
        ..sort((a, b) => b.timeH.compareTo(a.timeH));
      if (noted.isNotEmpty) {
        buf.writeln();
        buf.writeln('### ${fMsg.noteLabel}');
        for (final e in noted.take(8)) {
          final dt = e.timestamp;
          final excerpt = e.note.trim().replaceAll(RegExp(r'\s+'), ' ');
          final clipped =
              excerpt.length > 120 ? '${excerpt.substring(0, 120)}…' : excerpt;
          buf.writeln(
            '- ${formatDayDisplay(dt)} '
            '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} '
            '[${fMsg.zoneLabel(e.zone)}]: $clipped',
          );
        }
      }
    }
    buf.writeln();
  }

  if (!isMoodOnly && sections.contains('inventory')) {
    buf.writeln('## ${it.reportIncludeInventory}');
    final inv = ctrl.inventory.items;
    if (inv.isEmpty) {
      buf.writeln('- None');
    } else {
      for (final item in inv) {
        final name = resolveDisplayDrugName(
          item.drugId,
          item.drugName,
          ctrl.engine.allDrugs,
          loc,
        );
        buf.writeln(
          '- $name: ${formatDoseAmount(item.quantity)} ${item.unit}'
          '${item.isLowStock ? ' [LOW]' : ''}'
          '${item.expiryDateIso != null ? ' (exp ${item.expiryDateIso})' : ''}',
        );
      }
    }
    buf.writeln();
  }

  return buf.toString().trimRight();
}
