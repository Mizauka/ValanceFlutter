import '../../../engine/index.dart';
import 'feeling_models.dart';

/// Phase classification bucket used for grouping subjective feeling deltas
/// across pharmacological time-courses.
enum FeelingPhaseKind {
  baseline,
  onset,
  peak,
  comedown,
  steadyState,
}

/// Aggregated subjective shift statistics for one substance & pharmacological
/// phase compared against the user's baseline.
class FeelingPhaseBucket {
  const FeelingPhaseBucket({
    required this.drugId,
    required this.drugName,
    required this.groupId,
    required this.phase,
    required this.sampleCount,
    required this.meanValence,
    required this.meanArousal,
    required this.meanSpread,
    required this.deltaValence,
    required this.deltaArousal,
    this.hasBaselineDelta = true,
  });

  final String drugId;
  final String drugName;
  final String groupId;
  final FeelingPhaseKind phase;
  final int sampleCount;
  final double meanValence;
  final double meanArousal;
  final double meanSpread;
  final double deltaValence;
  final double deltaArousal;

  /// `true` when [deltaValence]/[deltaArousal] compare against genuine
  /// drug-free baseline entries; `false` when every entry had active drugs.
  final bool hasBaselineDelta;
}

/// One chronological waypoint along a substance's 4-quadrant affect trajectory.
class FeelingTrajectoryWaypoint {
  const FeelingTrajectoryWaypoint({
    required this.entryId,
    required this.timeH,
    required this.offsetHoursFromDose,
    required this.phase,
    required this.valence,
    required this.arousal,
    required this.spread,
  });

  final String entryId;
  final double timeH;
  final double offsetHoursFromDose;
  final FeelingPhaseKind phase;
  final double valence;
  final double arousal;
  final double spread;
}

/// Dose-anchored sequence of feeling coordinates showing how affect moved
/// across baseline -> onset -> peak -> comedown for a specific dose.
class FeelingDoseTrajectory {
  const FeelingDoseTrajectory({
    required this.doseId,
    required this.drugId,
    required this.drugName,
    required this.doseTimeH,
    required this.doseAmountMg,
    required this.route,
    required this.waypoints,
  });

  final String doseId;
  final String drugId;
  final String drugName;
  final double doseTimeH;
  final double doseAmountMg;
  final String route;
  final List<FeelingTrajectoryWaypoint> waypoints;
}

/// Aggregate baseline affect statistics (medication-free or inactive PD periods).
class FeelingBaselineStats {
  const FeelingBaselineStats({
    required this.sampleCount,
    required this.meanValence,
    required this.meanArousal,
    required this.meanSpread,
    this.hasDrugFreeBaseline = false,
  });

  static const FeelingBaselineStats empty = FeelingBaselineStats(
    sampleCount: 0,
    meanValence: 0.0,
    meanArousal: 0.0,
    meanSpread: 0.0,
    hasDrugFreeBaseline: false,
  );

  final int sampleCount;
  final double meanValence;
  final double meanArousal;
  final double meanSpread;
  final bool hasDrugFreeBaseline;
}

/// Calendar-day sequence of feeling entries for drug-free or daily mood
/// trajectory visualization on the 4-quadrant canvas.
class FeelingDayTrajectory {
  const FeelingDayTrajectory({
    required this.dayKey,
    required this.dayDate,
    required this.entries,
  });

  final String dayKey;
  final DateTime dayDate;
  final List<FeelingEntry> entries;
}

/// Complete computed analytics bundle for the Feelings module.
class FeelingAnalyticsSummary {
  const FeelingAnalyticsSummary({
    required this.contexts,
    required this.baseline,
    required this.phaseBuckets,
    required this.trajectories,
    this.dayTrajectories = const [],
    required this.tagFrequencies,
  });

  static const FeelingAnalyticsSummary empty = FeelingAnalyticsSummary(
    contexts: [],
    baseline: FeelingBaselineStats.empty,
    phaseBuckets: [],
    trajectories: [],
    dayTrajectories: [],
    tagFrequencies: {},
  );

  final List<ResolvedFeelingContext> contexts;
  final FeelingBaselineStats baseline;
  final List<FeelingPhaseBucket> phaseBuckets;
  final List<FeelingDoseTrajectory> trajectories;
  final List<FeelingDayTrajectory> dayTrajectories;
  final Map<String, int> tagFrequencies;
}

FeelingPhaseKind _mapEffectPhase(EffectPhase? phase, PdMode? mode) {
  if (mode == PdMode.occupancy &&
      phase != null &&
      phase != EffectPhase.over &&
      phase != EffectPhase.upcoming) {
    return FeelingPhaseKind.steadyState;
  }
  return switch (phase) {
    EffectPhase.onset || EffectPhase.comeup => FeelingPhaseKind.onset,
    EffectPhase.peak => FeelingPhaseKind.peak,
    EffectPhase.offset || EffectPhase.after => FeelingPhaseKind.comedown,
    _ => FeelingPhaseKind.steadyState,
  };
}

/// Pure, deterministic correlation engine joining subjective [FeelingEntry]
/// records against the live [PharmacologicalSnapshot] port (falling back to
/// frozen snapshots when no live doses exist).
FeelingAnalyticsSummary analyzeFeelings({
  required List<FeelingEntry> entries,
  required PharmacologicalSnapshot Function(double epochH) liveSnapshotAt,
  required List<DoseRecord> allDoses,
  required DrugRecord? Function(String id) getDrug,
}) {
  if (entries.isEmpty) return FeelingAnalyticsSummary.empty;

  final sorted = List<FeelingEntry>.of(entries)
    ..sort((a, b) => a.timeH.compareTo(b.timeH));
  final hasLiveDoses = allDoses.isNotEmpty;

  // 1. Resolve hybrid context for each entry
  final contexts = <ResolvedFeelingContext>[];
  for (final entry in sorted) {
    final live = liveSnapshotAt(entry.timeH);
    final liveHasSignal =
        live.concentrations.any((c) => c.effective > 1e-4) ||
        live.activeEffects.isNotEmpty ||
        live.recentDosesWithin24h.isNotEmpty;
    final usedLive = hasLiveDoses && (liveHasSignal || entry.frozenSnapshot == null);
    contexts.add(
      ResolvedFeelingContext(
        entry: entry,
        liveSnapshot: live,
        usedLiveEngine: usedLive,
      ),
    );
  }

  // 2. Tag frequencies
  final tagFreq = <String, int>{};
  for (final entry in sorted) {
    for (final tag in entry.tags) {
      tagFreq[tag] = (tagFreq[tag] ?? 0) + 1;
    }
  }

  // 3. Baseline stats (entries with zero active substances; fallback to global mean)
  final baselineEntries = <FeelingEntry>[];
  for (final ctx in contexts) {
    final active = ctx.effectiveSubstances.where((s) => s.isActive).toList();
    if (active.isEmpty) {
      baselineEntries.add(ctx.entry);
    }
  }
  final hasDrugFreeBaseline = baselineEntries.isNotEmpty;
  final basePool = hasDrugFreeBaseline ? baselineEntries : sorted;
  final baseline = _averageStats(
    basePool,
    hasDrugFreeBaseline: hasDrugFreeBaseline,
  );

  // 4. Phase-bucketed offsets per (drugId, phase)
  final bucketAccum = <String, _BucketAccumulator>{};
  for (final ctx in contexts) {
    final active = ctx.effectiveSubstances.where((s) => s.isActive);
    for (final sub in active) {
      final phaseKind = _mapEffectPhase(sub.phase, sub.pdMode);
      final key = '${sub.drugId}|${phaseKind.name}';
      final acc = bucketAccum.putIfAbsent(
        key,
        () => _BucketAccumulator(
          drugId: sub.drugId,
          drugName: sub.drugName,
          groupId: sub.groupId,
          phase: phaseKind,
        ),
      );
      acc.add(ctx.entry);
    }
  }

  final phaseBuckets = <FeelingPhaseBucket>[
    for (final acc in bucketAccum.values)
      FeelingPhaseBucket(
        drugId: acc.drugId,
        drugName: acc.drugName,
        groupId: acc.groupId,
        phase: acc.phase,
        sampleCount: acc.count,
        meanValence: acc.meanValence,
        meanArousal: acc.meanArousal,
        meanSpread: acc.meanSpread,
        deltaValence: acc.meanValence - baseline.meanValence,
        deltaArousal: acc.meanArousal - baseline.meanArousal,
        hasBaselineDelta: hasDrugFreeBaseline,
      ),
  ]..sort((a, b) {
      final countCmp = b.sampleCount.compareTo(a.sampleCount);
      if (countCmp != 0) return countCmp;
      return a.drugName.compareTo(b.drugName);
    });

  // 5. Dose-anchored trajectories (most recent doses first, requiring >= 2 nearby feelings)
  final sortedDoses = List<DoseRecord>.of(allDoses)
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  final trajectories = <FeelingDoseTrajectory>[];

  for (final dose in sortedDoses) {
    final drug = getDrug(dose.drugId);
    final halfLife = drug?.parameters['half_life'] ?? 6.0;
    final forwardWindowH = (halfLife * 3.0).clamp(12.0, 72.0);
    const preWindowH = 4.0;

    final waypoints = <FeelingTrajectoryWaypoint>[];
    for (final ctx in contexts) {
      final dt = ctx.entry.timeH - dose.timestamp;
      if (dt < -preWindowH || dt > forwardWindowH) continue;

      FeelingPhaseKind wpPhase;
      if (dt < 0) {
        wpPhase = FeelingPhaseKind.baseline;
      } else {
        FrozenSubstanceState? matchedSub;
        for (final s in ctx.effectiveSubstances) {
          if (s.drugId == dose.drugId ||
              (drug != null && s.groupId == drug.groupId)) {
            matchedSub = s;
            break;
          }
        }
        if (matchedSub != null && matchedSub.phase != null) {
          wpPhase = _mapEffectPhase(matchedSub.phase, matchedSub.pdMode);
        } else if (dt < 1.5) {
          wpPhase = FeelingPhaseKind.onset;
        } else if (dt < halfLife * 0.9) {
          wpPhase = FeelingPhaseKind.peak;
        } else {
          wpPhase = FeelingPhaseKind.comedown;
        }
      }

      waypoints.add(
        FeelingTrajectoryWaypoint(
          entryId: ctx.entry.id,
          timeH: ctx.entry.timeH,
          offsetHoursFromDose: dt,
          phase: wpPhase,
          valence: ctx.entry.valence,
          arousal: ctx.entry.arousal,
          spread: ctx.entry.spread,
        ),
      );
    }

    if (waypoints.length >= 2) {
      trajectories.add(
        FeelingDoseTrajectory(
          doseId: dose.doseId,
          drugId: dose.drugId,
          drugName: drug?.name ?? dose.drugId,
          doseTimeH: dose.timestamp,
          doseAmountMg: dose.doseAmount,
          route: dose.route,
          waypoints: waypoints,
        ),
      );
    }
    if (trajectories.length >= 16) break;
  }

  // 6. Calendar-day feeling trajectories (most recent days first, >= 1 entry)
  final dayMap = <String, List<FeelingEntry>>{};
  final dayDates = <String, DateTime>{};
  for (final entry in sorted) {
    final dt = entry.timestamp;
    final day = DateTime(dt.year, dt.month, dt.day);
    final key =
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';
    dayDates[key] = day;
    dayMap.putIfAbsent(key, () => <FeelingEntry>[]).add(entry);
  }
  final dayKeys = dayMap.keys.toList()..sort((a, b) => b.compareTo(a));
  final dayTrajectories = <FeelingDayTrajectory>[
    for (final key in dayKeys.take(30))
      FeelingDayTrajectory(
        dayKey: key,
        dayDate: dayDates[key]!,
        entries: dayMap[key]!,
      ),
  ];

  return FeelingAnalyticsSummary(
    contexts: contexts,
    baseline: baseline,
    phaseBuckets: phaseBuckets,
    trajectories: trajectories,
    dayTrajectories: dayTrajectories,
    tagFrequencies: tagFreq,
  );
}

FeelingBaselineStats _averageStats(
  List<FeelingEntry> list, {
  bool hasDrugFreeBaseline = false,
}) {
  if (list.isEmpty) return FeelingBaselineStats.empty;
  var sumV = 0.0;
  var sumA = 0.0;
  var sumS = 0.0;
  for (final e in list) {
    sumV += e.valence;
    sumA += e.arousal;
    sumS += e.spread;
  }
  final n = list.length.toDouble();
  return FeelingBaselineStats(
    sampleCount: list.length,
    meanValence: sumV / n,
    meanArousal: sumA / n,
    meanSpread: sumS / n,
    hasDrugFreeBaseline: hasDrugFreeBaseline,
  );
}

class _BucketAccumulator {
  _BucketAccumulator({
    required this.drugId,
    required this.drugName,
    required this.groupId,
    required this.phase,
  });

  final String drugId;
  final String drugName;
  final String groupId;
  final FeelingPhaseKind phase;

  int count = 0;
  double _sumV = 0.0;
  double _sumA = 0.0;
  double _sumS = 0.0;

  void add(FeelingEntry e) {
    count++;
    _sumV += e.valence;
    _sumA += e.arousal;
    _sumS += e.spread;
  }

  double get meanValence => count == 0 ? 0.0 : _sumV / count;
  double get meanArousal => count == 0 ? 0.0 : _sumA / count;
  double get meanSpread => count == 0 ? 0.0 : _sumS / count;
}
