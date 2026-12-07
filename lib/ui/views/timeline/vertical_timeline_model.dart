import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';

/// Polymorphic display mode for the single left-hand vertical curve rail.
enum TimelineTrackMode { combined, concentration, occupancy, effect }

/// Display filter for mood-only vertical timeline waveforms (Valence / Arousal).
enum TimelineMoodTrackMode { both, valence, arousal }

/// Discrete zoom anchors that also track continuous pinch-to-zoom density.
enum TimelineZoomPreset {
  day(
    pxPerHour: 22.0,
    initialPastH: 120.0,
    initialFutureH: 36.0,
    pastChunkH: 120.0,
    futureChunkH: 48.0,
  ),
  threeDays(
    pxPerHour: 9.5,
    initialPastH: 168.0,
    initialFutureH: 72.0,
    pastChunkH: 168.0,
    futureChunkH: 72.0,
  ),
  week(
    pxPerHour: 4.5,
    initialPastH: 336.0,
    initialFutureH: 168.0,
    pastChunkH: 336.0,
    futureChunkH: 168.0,
  ),
  month(
    pxPerHour: 1.8,
    initialPastH: 720.0,
    initialFutureH: 336.0,
    pastChunkH: 720.0,
    futureChunkH: 336.0,
  );

  const TimelineZoomPreset({
    required this.pxPerHour,
    required this.initialPastH,
    required this.initialFutureH,
    required this.pastChunkH,
    required this.futureChunkH,
  });

  final double pxPerHour;
  final double initialPastH;
  final double initialFutureH;
  final double pastChunkH;
  final double futureChunkH;
}

const double kTimelineMinPxPerHour = 1.4;
const double kTimelineMaxPxPerHour = 72.0;

/// Below this pixel density, right-hand cards collapse from Piru-style
/// per-session detail cards into compact per-day summaries so multi-day HRT
/// and steady-state waves read clearly.
const double kTimelineCompactThresholdPxPerHour = 7.5;

bool isCompactTimelineScale(double pxPerHour) =>
    pxPerHour < kTimelineCompactThresholdPxPerHour;

/// Computes default `1D` pixels-per-hour so one unobstructed screen height fits
/// exactly 24 hours (`now - 12h` at top, `• Now` centered, `now + 12h` at bottom).
double dayPxPerHourForViewport(double unobstructedViewportH) =>
    (unobstructedViewportH / 24.0).clamp(16.0, 36.0);

/// Returns the viewport-adaptive pixels-per-hour for a discrete [preset].
double zoomPresetPxPerHour(
  TimelineZoomPreset preset,
  double unobstructedViewportH,
) {
  final dayPx = dayPxPerHourForViewport(unobstructedViewportH);
  return switch (preset) {
    TimelineZoomPreset.day => dayPx,
    TimelineZoomPreset.threeDays => (dayPx / 2.4).clamp(8.0, 14.0),
    TimelineZoomPreset.week => (dayPx / 5.0).clamp(3.6, 6.2),
    TimelineZoomPreset.month => (dayPx / 12.0).clamp(1.5, 2.8),
  };
}

TimelineZoomPreset nearestZoomPreset(
  double pxPerHour, {
  double? unobstructedViewportH,
}) {
  final dayPx = unobstructedViewportH != null
      ? dayPxPerHourForViewport(unobstructedViewportH)
      : TimelineZoomPreset.day.pxPerHour;
  if (pxPerHour >= dayPx * 0.65) return TimelineZoomPreset.day;
  if (pxPerHour >= kTimelineCompactThresholdPxPerHour) {
    return TimelineZoomPreset.threeDays;
  }
  if (pxPerHour >= 3.0) return TimelineZoomPreset.week;
  return TimelineZoomPreset.month;
}

/// One normalized curve rendered on the left vertical rail (`normValue in [0, 1]`).
class VerticalCurveTrack {
  const VerticalCurveTrack({
    required this.id,
    required this.label,
    required this.color,
    required this.points,
    this.rawPoints = const [],
    this.markerPoints = const [],
    required this.currentNorm,
    required this.currentReadout,
    this.scaleMaxLabel,
    this.bandMinNorm,
    this.bandMaxNorm,
    this.cautionLineNorm,
    this.neutralGuideNorm,
    this.isOccupancy = false,
  });

  final String id;
  final String label;
  final Color color;
  final List<({double epochH, double normValue})> points;

  /// Optional pre-tolerance naive baseline points rendered as a faint dashed
  /// reference curve whenever receptor tolerance attenuates [points].
  final List<({double epochH, double normValue})> rawPoints;

  /// Optional discrete observation markers painted directly on the curve (e.g.
  /// logged mood check-in points on Valence/Arousal waveforms).
  final List<({double epochH, double normValue})> markerPoints;
  final double currentNorm;
  final String currentReadout;
  final String? scaleMaxLabel;
  final double? bandMinNorm;
  final double? bandMaxNorm;
  final double? cautionLineNorm;
  final double? neutralGuideNorm;
  final bool isOccupancy;

  /// Linearly interpolates normalized `[0, 1]` rail coordinate at [epochH].
  double normAt(double epochH) {
    if (points.isEmpty) return 0.0;
    if (epochH < points.first.epochH || epochH > points.last.epochH) {
      return 0.0;
    }
    var lo = 0;
    var hi = points.length - 1;
    while (lo < hi - 1) {
      final mid = (lo + hi) >> 1;
      if (points[mid].epochH <= epochH) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final a = points[lo];
    final b = points[hi];
    final span = b.epochH - a.epochH;
    if (span <= 1e-9) return a.normValue;
    final frac = ((epochH - a.epochH) / span).clamp(0.0, 1.0);
    return (a.normValue + (b.normValue - a.normValue) * frac).clamp(0.0, 1.0);
  }
}

/// Mode-synchronized live readout rendered on each dose row inside a session card.
class TimelineDoseReadout {
  const TimelineDoseReadout({
    required this.statusLabel,
    required this.intensity01,
    required this.accentColor,
  });

  final String statusLabel;
  final double intensity01;
  final Color accentColor;
}

/// Co-administered doses clustered into a Piru-style "Session" card.
class TimelineSessionGroup {
  const TimelineSessionGroup({
    required this.id,
    required this.anchorEpochH,
    required this.dayDate,
    required this.doses,
  });

  final String id;
  final double anchorEpochH;
  final DateTime dayDate;
  final List<DisplayDose> doses;
}

/// Compact per-day summary rendered when zoomed out to Week / Month scale.
class TimelineDaySummary {
  const TimelineDaySummary({
    required this.dayKey,
    required this.dayDate,
    required this.anchorEpochH,
    required this.doses,
    required this.feelings,
    required this.colorKeys,
  });

  final String dayKey;
  final DateTime dayDate;
  final double anchorEpochH;
  final List<DisplayDose> doses;
  final List<FeelingEntry> feelings;
  final List<String> colorKeys;
}

/// Today's scheduled medication checklist row shown at the top of the timeline.
class TodayPlanSlotItem {
  const TodayPlanSlotItem({
    required this.plan,
    required this.slot,
    required this.scheduledAt,
    required this.taken,
  });

  final Plan plan;
  final PlanScheduleSlot slot;
  final DateTime scheduledAt;
  final bool taken;
}

/// Next upcoming scheduled dose used in the bottom countdown bar.
class NextScheduledDoseInfo {
  const NextScheduledDoseInfo({
    required this.plan,
    required this.slot,
    required this.scheduledAt,
    required this.remaining,
  });

  final Plan plan;
  final PlanScheduleSlot slot;
  final DateTime scheduledAt;
  final Duration remaining;
}

/// Right-hand timeline card with both true timestamp anchor and collision-free Y.
class TimelinePlacedCard<T> {
  const TimelinePlacedCard({
    required this.id,
    required this.anchorEpochH,
    required this.trueAnchorY,
    required this.cardTopY,
    required this.estimatedHeight,
    required this.anchorColors,
    required this.payload,
    this.attachOffsetY = 24.0,
  });

  final String id;
  final double anchorEpochH;
  final double trueAnchorY;
  final double cardTopY;
  final double estimatedHeight;
  final List<Color> anchorColors;
  final T payload;
  final double attachOffsetY;

  double get cardAttachY =>
      cardTopY + math.min(attachOffsetY, estimatedHeight * 0.48);
}

DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

String _dayKeyFor(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

/// Groups co-administered doses taken within [clusterGapHours] (default 30 min)
/// on the same calendar day into a single Piru-style session card.
List<TimelineSessionGroup> groupDosesIntoSessions(
  List<DisplayDose> doses, {
  double clusterGapHours = 0.5,
}) {
  if (doses.isEmpty) return const [];
  final sorted = List<DisplayDose>.from(doses)
    ..sort((a, b) => b.timeH.compareTo(a.timeH)); // newest first

  final groups = <TimelineSessionGroup>[];
  var current = <DisplayDose>[sorted.first];
  var currentDay = _dateOnly(
    DateTime.fromMillisecondsSinceEpoch((sorted.first.timeH * 3600000).round()),
  );

  void flush() {
    final anchorH = current.last.timeH;
    groups.add(
      TimelineSessionGroup(
        id: 'session-${current.first.doseId}',
        anchorEpochH: anchorH,
        dayDate: currentDay,
        doses: List<DisplayDose>.unmodifiable(current),
      ),
    );
  }

  for (var i = 1; i < sorted.length; i++) {
    final d = sorted[i];
    final day = _dateOnly(
      DateTime.fromMillisecondsSinceEpoch((d.timeH * 3600000).round()),
    );
    final gapH = (current.last.timeH - d.timeH).abs();
    if (day == currentDay && gapH <= clusterGapHours) {
      current.add(d);
    } else {
      flush();
      current = [d];
      currentDay = day;
    }
  }
  flush();
  return groups;
}

/// Builds per-day macro summaries (newest day first) for zoomed-out Week / Month scale.
List<TimelineDaySummary> buildTimelineDaySummaries({
  required List<DisplayDose> doses,
  required List<FeelingEntry> feelings,
  required DrugRecord? Function(String drugId) resolveDrug,
}) {
  final byDayDoses = <String, List<DisplayDose>>{};
  final byDayFeelings = <String, List<FeelingEntry>>{};
  final byDayDate = <String, DateTime>{};

  for (final d in doses) {
    final dt = DateTime.fromMillisecondsSinceEpoch((d.timeH * 3600000).round());
    final day = _dateOnly(dt);
    final key = _dayKeyFor(day);
    byDayDate[key] = day;
    (byDayDoses[key] ??= []).add(d);
  }
  for (final f in feelings) {
    final day = _dateOnly(f.timestamp);
    final key = _dayKeyFor(day);
    byDayDate[key] = day;
    (byDayFeelings[key] ??= []).add(f);
  }

  final keys = byDayDate.keys.toList()
    ..sort((a, b) => byDayDate[b]!.compareTo(byDayDate[a]!));

  final out = <TimelineDaySummary>[];
  for (final key in keys) {
    final day = byDayDate[key]!;
    final dayDoses = byDayDoses[key] ?? const [];
    final dayFeelings = byDayFeelings[key] ?? const [];
    // Anchor at average event time for natural Bézier placement on that day.
    final allH = <double>[
      for (final d in dayDoses) d.timeH,
      for (final f in dayFeelings) f.timeH,
    ];
    final anchorH = allH.isEmpty
        ? DateTime(day.year, day.month, day.day, 12).millisecondsSinceEpoch /
              3600000.0
        : allH.reduce((a, b) => a + b) / allH.length;

    final colorKeys = <String>[];
    final seenColors = <String>{};
    for (final d in dayDoses) {
      final rec = resolveDrug(d.drugId);
      final ck = resolveSubstanceColorKey(
        groupId: rec?.groupId,
        drugId: d.drugId,
        name: d.drugName,
      );
      if (seenColors.add(ck)) colorKeys.add(ck);
    }

    out.add(
      TimelineDaySummary(
        dayKey: key,
        dayDate: day,
        anchorEpochH: anchorH,
        doses: dayDoses,
        feelings: dayFeelings,
        colorKeys: colorKeys,
      ),
    );
  }
  return out;
}

/// Deterministic top-to-bottom anti-overlap layout solver for right-hand cards.
List<TimelinePlacedCard<T>> resolveTimelineCardLayout<T>({
  required List<
    ({
      String id,
      double anchorEpochH,
      double trueAnchorY,
      double estimatedHeight,
      List<Color> anchorColors,
      T payload,
    })
  >
  items,
  double minTopY = 8.0,
  double verticalGap = 10.0,
  double anchorTopOffset = 24.0,
  double attachOffsetY = 24.0,
}) {
  if (items.isEmpty) return const [];
  final sorted = List.of(items)
    ..sort((a, b) => a.trueAnchorY.compareTo(b.trueAnchorY));

  final placed = <TimelinePlacedCard<T>>[];
  var cursorY = minTopY;
  for (final item in sorted) {
    // Align card cleanly near its true anchor while preventing any overlap.
    final desiredTop = math.max(minTopY, item.trueAnchorY - anchorTopOffset);
    final top = math.max(desiredTop, cursorY);
    placed.add(
      TimelinePlacedCard<T>(
        id: item.id,
        anchorEpochH: item.anchorEpochH,
        trueAnchorY: item.trueAnchorY,
        cardTopY: top,
        estimatedHeight: item.estimatedHeight,
        anchorColors: item.anchorColors,
        payload: item.payload,
        attachOffsetY: attachOffsetY,
      ),
    );
    cursorY = top + item.estimatedHeight + verticalGap;
  }
  return placed;
}

/// Computes today's scheduled plan slots with greedy 1-to-1 completion matching.
List<TodayPlanSlotItem> buildTodayPlanItems(
  List<Plan> plans,
  List<DisplayDose> doses,
  DateTime now,
) {
  final dayStart = DateTime(now.year, now.month, now.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final todayStartH = dayStart.millisecondsSinceEpoch / 3600000.0;
  final todayEndH = dayEnd.millisecondsSinceEpoch / 3600000.0;

  final todayDosesByDrug = <String, List<double>>{};
  for (final d in doses) {
    if (d.timeH >= todayStartH - 2.0 && d.timeH < todayEndH + 2.0) {
      (todayDosesByDrug[d.drugId] ??= []).add(d.timeH);
    }
  }
  for (final list in todayDosesByDrug.values) {
    list.sort();
  }

  final items = <TodayPlanSlotItem>[];
  for (final plan in plans) {
    if (!plan.isConfigured) continue;
    final todaySlots = plan.slotsForWeekday(now.weekday);
    if (todaySlots.isEmpty) continue;
    final available = List<double>.from(todayDosesByDrug[plan.drugId] ?? const []);

    for (final slot in todaySlots) {
      final h = slot.minutesFromMidnight ~/ 60;
      final m = slot.minutesFromMidnight % 60;
      final schedDt = DateTime(now.year, now.month, now.day, h, m);
      final schedH = schedDt.millisecondsSinceEpoch / 3600000.0;

      // Match closest dose of this drug today (preferring within +-4h, or any
      // unused dose today so retroactive logging marks the slot complete).
      var matchIdx = -1;
      var bestDist = double.infinity;
      for (var i = 0; i < available.length; i++) {
        final dist = (available[i] - schedH).abs();
        if (dist < bestDist) {
          bestDist = dist;
          matchIdx = i;
        }
      }
      final taken = matchIdx >= 0;
      if (taken) {
        available.removeAt(matchIdx);
      }
      items.add(
        TodayPlanSlotItem(
          plan: plan,
          slot: slot,
          scheduledAt: schedDt,
          taken: taken,
        ),
      );
    }
  }

  items.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  return items;
}

/// Finds the soonest upcoming untaken scheduled dose in the next 7 days.
NextScheduledDoseInfo? findNextScheduledDose(
  List<Plan> plans,
  List<DisplayDose> doses,
  DateTime now,
) {
  final todayItems = buildTodayPlanItems(plans, doses, now);
  final takenTodayKeys = <String>{
    for (final item in todayItems)
      if (item.taken) '${item.plan.id}|${item.slot.id}',
  };

  NextScheduledDoseInfo? best;
  for (final plan in plans) {
    if (!plan.isConfigured) continue;
    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      final slots = plan.slotsForWeekday(day.weekday);
      for (final slot in slots) {
        if (dayOffset == 0 && takenTodayKeys.contains('${plan.id}|${slot.id}')) {
          continue;
        }
        final h = slot.minutesFromMidnight ~/ 60;
        final m = slot.minutesFromMidnight % 60;
        final schedDt = DateTime(day.year, day.month, day.day, h, m);
        // Allow up to 15 min overdue today so a just-due dose still shows up
        // until checked off, otherwise strictly in the future.
        final diff = schedDt.difference(now);
        if (diff.inMinutes < -15) continue;
        final remaining = diff.isNegative ? Duration.zero : diff;
        if (best == null || schedDt.isBefore(best.scheduledAt)) {
          best = NextScheduledDoseInfo(
            plan: plan,
            slot: slot,
            scheduledAt: schedDt,
            remaining: remaining,
          );
        }
      }
    }
  }
  return best;
}

/// Builds the normalized `[0, 1]` curve tracks for the left vertical rail
/// according to the active polymorphic [TimelineTrackMode].
List<VerticalCurveTrack> buildVerticalCurveTracks({
  required ValenceAppController ctrl,
  required TimelineTrackMode mode,
  required double nowH,
  required double minEpochH,
  required double maxEpochH,
}) {
  final loc = ctrl.locale.locale;
  final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
  final activeTarget = ctrl.prefs.activeHrtTarget;
  final tracks = <VerticalCurveTrack>[];

  // Index effect series by drugId & normalized groupId so `combined` avoids duplicates.
  final effectByDrugId = <String, EffectSeries>{};
  final effectCoveredGroups = <String>{};
  for (final s in ctrl.engine.effectSeries) {
    effectByDrugId[s.drugId] = s;
    final rec = ctrl.engine.getDrug(s.drugId);
    if (rec != null) {
      effectCoveredGroups.add(resolveDrugGroupId(rec).toLowerCase());
    }
  }
  final effectSummaryByDrug = <String, EffectSummary>{
    for (final s in ctrl.engine.effectSummaries) s.drugId: s,
  };

  List<({double epochH, double normValue})> sampleSeries(
    List<double> timeH,
    List<double> vals,
  ) {
    final pts = <({double epochH, double normValue})>[];
    final count = math.min(timeH.length, vals.length);
    for (var i = 0; i < count; i++) {
      final th = timeH[i];
      if (th < minEpochH - 24 || th > maxEpochH + 24) continue;
      pts.add((epochH: th, normValue: vals[i].clamp(0.0, 1.0)));
    }
    return pts;
  }

  List<({double epochH, double normValue})> sampleEffect(EffectSeries s) {
    final vals = (!applyTolerance && s.rawIntensity.length == s.timeH.length)
        ? s.rawIntensity
        : s.intensity;
    return sampleSeries(s.timeH, vals);
  }

  List<({double epochH, double normValue})> samplePreToleranceBaseline(
    EffectSeries s,
  ) {
    if (!applyTolerance ||
        s.rawIntensity.length != s.timeH.length ||
        s.rawIntensity.length != s.intensity.length) {
      return const [];
    }
    var hasAttenuation = false;
    for (var i = 0; i < s.rawIntensity.length; i++) {
      if (s.rawIntensity[i] - s.intensity[i] > 0.025) {
        hasAttenuation = true;
        break;
      }
    }
    if (!hasAttenuation) return const [];
    return sampleSeries(s.timeH, s.rawIntensity);
  }

  DrugRecord? findDrugForOutput(SimulationOutput r) {
    final gLower = r.groupId.toLowerCase();
    for (final d in ctrl.engine.allDrugs) {
      if (resolveDrugGroupId(d).toLowerCase() == gLower ||
          d.name.toLowerCase() == r.drugName.toLowerCase()) {
        return d;
      }
    }
    return null;
  }

  List<({double epochH, double normValue})> samplePk(
    SimulationOutput r,
    CalibrationBand? band,
    double scaleMax,
  ) {
    final denom = math.max(scaleMax, 1e-6);
    final pts = <({double epochH, double normValue})>[];
    final useCal = band != null && band.calibrated.length == r.timeH.length;
    for (var i = 0; i < r.timeH.length; i++) {
      final th = r.timeH[i];
      if (th < minEpochH - 24 || th > maxEpochH + 24) continue;
      final c = useCal ? band.calibrated[i] : r.concentrations[i];
      pts.add((epochH: th, normValue: (c / denom).clamp(0.0, 1.0)));
    }
    return pts;
  }

  double resolvePkScaleMax(SimulationOutput r, CalibrationBand? band) {
    if (activeTarget != null &&
        r.groupId.toLowerCase() == activeTarget.groupId.toLowerCase()) {
      final high = convertConcentration(
        activeTarget.bands.highMax,
        activeTarget.unit,
        r.displayUnit,
      );
      if (high > 0) {
        return high * 1.15;
      }
    }
    final drug = findDrugForOutput(r);
    final tr = resolveTherapeuticRange(drug);
    if (tr != null) {
      final high = convertConcentration(tr.highMax, tr.unit, r.displayUnit);
      if (high > 0) return high * 1.1;
    }
    var peak = 0.0;
    final src = (band != null && band.calibrated.length == r.timeH.length)
        ? band.calibrated
        : r.concentrations;
    for (final v in src) {
      if (v > peak) peak = v;
    }
    return peak > 0 ? peak * 1.1 : 1.0;
  }

  String formatEffectReadout(EffectSeries s, EffectSummary? sum, double cur) {
    final pct = (cur * 100).round();
    if (s.pdMode == PdMode.occupancy) {
      final targetLabel = ctrl.messages.clinical.targetGroupLabel(
        s.targetGroup,
      );
      return '$targetLabel $pct%';
    }
    if (sum != null && sum.phase != EffectPhase.over && cur > 0.01) {
      return '${getLocalizedEffectPhaseLabel(sum.phase, loc)} · $pct%';
    }
    return '$pct%';
  }

  // 1. Effect / Occupancy tracks (for combined, occupancy, effect modes)
  if (mode != TimelineTrackMode.concentration) {
    for (final s in ctrl.engine.effectSeries) {
      final isOcc = s.pdMode == PdMode.occupancy;
      if (mode == TimelineTrackMode.occupancy && !isOcc) continue;
      if (mode == TimelineTrackMode.effect && isOcc) continue;

      final pts = sampleEffect(s);
      if (pts.isEmpty) continue;
      final rawPts = samplePreToleranceBaseline(s);
      final sum = effectSummaryByDrug[s.drugId];
      final rec = ctrl.engine.getDrug(s.drugId);
      final colorKey = resolveSubstanceColorKey(
        groupId: rec?.groupId,
        drugId: s.drugId,
        name: s.name,
      );
      final label = resolveDisplayDrugName(
        s.drugId,
        s.name,
        ctrl.engine.allDrugs,
        loc,
      );
      final cur = (sum != null
              ? ((!applyTolerance && sum.rawCurrentIntensity != null)
                    ? sum.rawCurrentIntensity!
                    : sum.currentIntensity)
              : 0.0)
          .clamp(0.0, 1.0);
      tracks.add(
        VerticalCurveTrack(
          id: 'eff-${s.drugId}',
          label: label,
          color: ctrl.colors.getSubstanceFlutterColor(colorKey),
          points: pts,
          rawPoints: rawPts,
          currentNorm: cur,
          currentReadout: formatEffectReadout(s, sum, cur),
          bandMinNorm: isOcc ? (s.therapeuticLow ?? 0.6) : null,
          bandMaxNorm: isOcc ? (s.therapeuticHigh ?? 0.85) : null,
          cautionLineNorm: !isOcc ? (s.cautionLevel ?? 0.85) : null,
          isOccupancy: isOcc,
        ),
      );
    }
  }

  // 2. PK Concentration tracks (all in `concentration` mode; PK-only/HRT in `combined`)
  if (mode == TimelineTrackMode.concentration ||
      mode == TimelineTrackMode.combined) {
    for (final r in ctrl.engine.rawResults) {
      if (mode == TimelineTrackMode.combined &&
          effectCoveredGroups.contains(r.groupId.toLowerCase())) {
        continue;
      }
      final band =
          ctrl.engine.calibrationBands[r.drugName] ??
          ctrl.engine.calibrationBands[r.groupId];
      final scaleMax = resolvePkScaleMax(r, band);
      final pts = samplePk(r, band, scaleMax);
      if (pts.isEmpty) continue;

      final curConc =
          (band != null && band.calibrated.length == r.timeH.length
              ? interpolateConcentration(r.timeH, band.calibrated, nowH)
              : interpolateConcentration(r.timeH, r.concentrations, nowH)) ??
          0.0;
      final matchedDrug = findDrugForOutput(r);
      final colorKey = resolveSubstanceColorKey(
        groupId: r.groupId,
        drugId: matchedDrug?.drugId,
        name: r.drugName,
      );
      final label = getDrugPrimaryNameFromParts(
        drugId: matchedDrug?.drugId ?? r.groupId,
        name: r.drugName,
        zhName: r.zhName ?? matchedDrug?.zhName,
        locale: loc,
      );

      double? bandMin;
      double? bandMax;
      if (activeTarget != null &&
          r.groupId.toLowerCase() == activeTarget.groupId.toLowerCase()) {
        final lo = convertConcentration(
          activeTarget.bands.midMin,
          activeTarget.unit,
          r.displayUnit,
        );
        final hi = convertConcentration(
          activeTarget.bands.midMax,
          activeTarget.unit,
          r.displayUnit,
        );
        if (lo > 0 && hi > 0 && scaleMax > 0) {
          bandMin = (lo / scaleMax).clamp(0.0, 1.0);
          bandMax = (hi / scaleMax).clamp(0.0, 1.0);
        }
      }

      tracks.add(
        VerticalCurveTrack(
          id: 'pk-${r.groupId}',
          label: label,
          color: ctrl.colors.getSubstanceFlutterColor(colorKey),
          points: pts,
          currentNorm: (curConc / math.max(scaleMax, 1e-6)).clamp(0.0, 1.0),
          currentReadout: formatConcentration(curConc, r.displayUnit),
          scaleMaxLabel: formatConcentration(scaleMax, r.displayUnit),
          bandMinNorm: bandMin,
          bandMaxNorm: bandMax,
        ),
      );
    }
  }

  return tracks;
}

/// Builds smooth normalized `[0, 1]` Valence (pleasure) and Arousal (energy)
/// waveforms for feelings-only / drug-free vertical timeline views.
List<VerticalCurveTrack> buildVerticalMoodTracks({
  required List<FeelingEntry> feelings,
  required TimelineMoodTrackMode mode,
  required double nowH,
  required double minEpochH,
  required double maxEpochH,
  required Color valenceColor,
  required Color arousalColor,
  required String valenceLabel,
  required String arousalLabel,
}) {
  if (feelings.isEmpty) return const [];

  final sorted = List<FeelingEntry>.of(feelings)
    ..sort((a, b) => a.timeH.compareTo(b.timeH));
  final windowed = <FeelingEntry>[
    for (final f in sorted)
      if (f.timeH >= minEpochH - 72.0 && f.timeH <= maxEpochH + 72.0) f,
  ];
  if (windowed.isEmpty) return const [];

  String signedVal(double v) =>
      v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

  VerticalCurveTrack buildOne({
    required String id,
    required String label,
    required Color color,
    required double Function(FeelingEntry) pick,
  }) {
    final markers = <({double epochH, double normValue})>[
      for (final f in windowed)
        (epochH: f.timeH, normValue: ((pick(f) + 1.0) / 2.0).clamp(0.0, 1.0)),
    ];

    final pts = <({double epochH, double normValue})>[];
    if (markers.length == 1) {
      final only = markers.first;
      pts
        ..add((epochH: only.epochH - 0.2, normValue: only.normValue))
        ..add((epochH: only.epochH, normValue: only.normValue))
        ..add((epochH: only.epochH + 0.2, normValue: only.normValue));
    } else {
      // Smooth Catmull-Rom interpolation clamped strictly to [0, 1]
      const stepsPerSpan = 8;
      for (var i = 0; i < markers.length - 1; i++) {
        final p0 = markers[i > 0 ? i - 1 : i];
        final p1 = markers[i];
        final p2 = markers[i + 1];
        final p3 = markers[i + 2 < markers.length ? i + 2 : i + 1];
        final dt = p2.epochH - p1.epochH;
        if (dt <= 1e-6) continue;
        for (var s = 0; s < stepsPerSpan; s++) {
          final u = s / stepsPerSpan;
          final u2 = u * u;
          final u3 = u2 * u;
          final y =
              0.5 *
              ((2.0 * p1.normValue) +
                  (-p0.normValue + p2.normValue) * u +
                  (2.0 * p0.normValue -
                          5.0 * p1.normValue +
                          4.0 * p2.normValue -
                          p3.normValue) *
                      u2 +
                  (-p0.normValue +
                          3.0 * p1.normValue -
                          3.0 * p2.normValue +
                          p3.normValue) *
                      u3);
          pts.add((epochH: p1.epochH + dt * u, normValue: y.clamp(0.0, 1.0)));
        }
      }
      pts.add(markers.last);
    }

    // Current readout: interpolate if `nowH` falls inside [first, last], else use latest recent (<= 24h)
    var currentNorm = 0.0;
    var currentRaw = 0.0;
    if (nowH >= markers.first.epochH && nowH <= markers.last.epochH) {
      final tmp = VerticalCurveTrack(
        id: id,
        label: label,
        color: color,
        points: pts,
        currentNorm: 0.0,
        currentReadout: '',
      );
      currentNorm = tmp.normAt(nowH);
      currentRaw = currentNorm * 2.0 - 1.0;
    } else if ((nowH - markers.last.epochH).abs() <= 24.0) {
      currentNorm = markers.last.normValue;
      currentRaw = pick(windowed.last);
    }

    return VerticalCurveTrack(
      id: id,
      label: label,
      color: color,
      points: pts,
      markerPoints: markers,
      currentNorm: currentNorm,
      currentReadout: signedVal(currentRaw),
      neutralGuideNorm: 0.5,
    );
  }

  final result = <VerticalCurveTrack>[];
  if (mode == TimelineMoodTrackMode.both ||
      mode == TimelineMoodTrackMode.valence) {
    result.add(
      buildOne(
        id: 'mood-valence',
        label: valenceLabel,
        color: valenceColor,
        pick: (f) => f.valence,
      ),
    );
  }
  if (mode == TimelineMoodTrackMode.both ||
      mode == TimelineMoodTrackMode.arousal) {
    result.add(
      buildOne(
        id: 'mood-arousal',
        label: arousalLabel,
        color: arousalColor,
        pick: (f) => f.arousal,
      ),
    );
  }
  return result;
}

/// Precomputed immutable lookup table built ONCE per engine/preference update
/// so 120Hz scroll ticks perform only O(log N) binary searches with zero O(N)
/// full-series peak scans per pixel.
class TimelinePkPdCache {
  TimelinePkPdCache._({
    required this.pkEntries,
    required this.pkByGroupLower,
    required this.pkByNameLower,
    required this.effEntries,
    required this.effByDrugId,
    required this.doseKeysByDrugId,
    required this.displayNameByDrugId,
    required this.colorByDrugId,
  });

  factory TimelinePkPdCache.fromController(ValenceAppController ctrl) {
    final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
    final loc = ctrl.locale.locale;

    final pkEntries = <TimelineCachedPkEntry>[];
    final pkByGroupLower = <String, TimelineCachedPkEntry>{};
    final pkByNameLower = <String, TimelineCachedPkEntry>{};

    for (final r in ctrl.engine.rawResults) {
      final band =
          ctrl.engine.calibrationBands[r.drugName] ??
          ctrl.engine.calibrationBands[r.groupId];
      final useCal = band != null && band.calibrated.length == r.timeH.length;
      final src = useCal ? band.calibrated : r.concentrations;
      var peak = 0.0;
      for (final v in src) {
        if (v > peak) peak = v;
      }
      final pgMlFactor = convertConcentration(1.0, r.displayUnit, 'pg/mL');
      final entry = TimelineCachedPkEntry(
        groupIdLower: r.groupId.toLowerCase(),
        drugNameLower: r.drugName.toLowerCase(),
        displayUnit: r.displayUnit,
        timeH: r.timeH,
        values: src,
        peak: peak,
        pgMlFactor: pgMlFactor,
      );
      pkEntries.add(entry);
      pkByGroupLower[entry.groupIdLower] = entry;
      pkByNameLower[entry.drugNameLower] = entry;
    }

    final effEntries = <TimelineCachedEffEntry>[];
    final effByDrugId = <String, TimelineCachedEffEntry>{};
    for (final s in ctrl.engine.effectSeries) {
      final vals = (!applyTolerance && s.rawIntensity.length == s.timeH.length)
          ? s.rawIntensity
          : s.intensity;
      final rec = ctrl.engine.getDrug(s.drugId);
      final groupLower = rec != null
          ? resolveDrugGroupId(rec).toLowerCase()
          : s.drugId.toLowerCase();
      final entry = TimelineCachedEffEntry(
        drugId: s.drugId,
        drugIdLower: s.drugId.toLowerCase(),
        groupIdLower: groupLower,
        pdMode: s.pdMode,
        targetGroup: s.targetGroup,
        timeH: s.timeH,
        values: vals,
      );
      effEntries.add(entry);
      effByDrugId[s.drugId] = entry;
    }

    final doseKeysByDrugId = <String, Set<String>>{};
    final displayNameByDrugId = <String, String>{};
    final colorByDrugId = <String, Color>{};
    for (final d in ctrl.engine.allDrugs) {
      final keys = <String>{d.drugId.toLowerCase()};
      keys.add(resolveDrugGroupId(d).toLowerCase());
      if (d.groupId.isNotEmpty) keys.add(d.groupId.toLowerCase());
      if (d.name.isNotEmpty) keys.add(d.name.toLowerCase());
      doseKeysByDrugId[d.drugId] = keys;
      displayNameByDrugId[d.drugId] = getDrugPrimaryName(d, loc);
      final ck = resolveSubstanceColorKey(
        groupId: d.groupId,
        drugId: d.drugId,
        name: d.name,
      );
      colorByDrugId[d.drugId] = ctrl.colors.getSubstanceFlutterColor(ck);
    }

    return TimelinePkPdCache._(
      pkEntries: pkEntries,
      pkByGroupLower: pkByGroupLower,
      pkByNameLower: pkByNameLower,
      effEntries: effEntries,
      effByDrugId: effByDrugId,
      doseKeysByDrugId: doseKeysByDrugId,
      displayNameByDrugId: displayNameByDrugId,
      colorByDrugId: colorByDrugId,
    );
  }

  final List<TimelineCachedPkEntry> pkEntries;
  final Map<String, TimelineCachedPkEntry> pkByGroupLower;
  final Map<String, TimelineCachedPkEntry> pkByNameLower;
  final List<TimelineCachedEffEntry> effEntries;
  final Map<String, TimelineCachedEffEntry> effByDrugId;
  final Map<String, Set<String>> doseKeysByDrugId;
  final Map<String, String> displayNameByDrugId;
  final Map<String, Color> colorByDrugId;

  Set<String> keysForDose(DisplayDose dose) {
    final cached = doseKeysByDrugId[dose.drugId];
    if (cached != null) return cached;
    return <String>{
      dose.drugId.toLowerCase(),
      if (dose.drugName.isNotEmpty) dose.drugName.toLowerCase(),
    };
  }

  String displayNameFor(DisplayDose dose, ValenceAppController ctrl) {
    final cached = displayNameByDrugId[dose.drugId];
    if (cached != null) return cached;
    return resolveDisplayDrugName(
      dose.drugId,
      dose.drugName,
      ctrl.engine.allDrugs,
      ctrl.locale.locale,
    );
  }

  Color colorFor(DisplayDose dose, ValenceAppController ctrl) {
    final cached = colorByDrugId[dose.drugId];
    if (cached != null) return cached;
    final rec = ctrl.engine.getDrug(dose.drugId);
    final ck = resolveSubstanceColorKey(
      groupId: rec?.groupId,
      drugId: dose.drugId,
      name: dose.drugName,
    );
    return ctrl.colors.getSubstanceFlutterColor(ck);
  }
}

class TimelineCachedPkEntry {
  const TimelineCachedPkEntry({
    required this.groupIdLower,
    required this.drugNameLower,
    required this.displayUnit,
    required this.timeH,
    required this.values,
    required this.peak,
    required this.pgMlFactor,
  });

  final String groupIdLower;
  final String drugNameLower;
  final String displayUnit;
  final List<double> timeH;
  final List<double> values;
  final double peak;
  final double pgMlFactor;
}

class TimelineCachedEffEntry {
  const TimelineCachedEffEntry({
    required this.drugId,
    required this.drugIdLower,
    required this.groupIdLower,
    required this.pdMode,
    required this.targetGroup,
    required this.timeH,
    required this.values,
  });

  final String drugId;
  final String drugIdLower;
  final String groupIdLower;
  final PdMode pdMode;
  final PdTargetGroup targetGroup;
  final List<double> timeH;
  final List<double> values;
}

double _interpolateSeriesAt(
  List<double> timeH,
  List<double> values,
  double epochH,
) {
  if (timeH.isEmpty || values.length != timeH.length) return 0.0;
  if (epochH < timeH.first || epochH > timeH.last) return 0.0;
  var lo = 0;
  var hi = timeH.length - 1;
  while (lo < hi - 1) {
    final mid = (lo + hi) >> 1;
    if (timeH[mid] <= epochH) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final span = timeH[hi] - timeH[lo];
  if (span <= 1e-9) return values[lo];
  final frac = ((epochH - timeH[lo]) / span).clamp(0.0, 1.0);
  return values[lo] + (values[hi] - values[lo]) * frac;
}

EffectPhase _inferEffectPhaseAt(
  List<double> timeH,
  List<double> values,
  double evalEpochH,
) {
  final vCur = _interpolateSeriesAt(timeH, values, evalEpochH);
  final vNext = _interpolateSeriesAt(timeH, values, evalEpochH + 0.25);
  final vSoon = _interpolateSeriesAt(timeH, values, evalEpochH + 0.75);

  if (vCur <= 0.01 && vSoon <= 0.02) return EffectPhase.over;
  if (vCur <= 0.02 && vSoon > 0.02) return EffectPhase.onset;
  if (vNext > vCur + 0.012) return EffectPhase.comeup;

  // Lightweight 4-point neighborhood check around evalEpochH to detect peak plateau
  final vPrev1 = _interpolateSeriesAt(timeH, values, evalEpochH - 1.0);
  final vPrev2 = _interpolateSeriesAt(timeH, values, evalEpochH - 2.5);
  final vNext1 = _interpolateSeriesAt(timeH, values, evalEpochH + 1.0);
  final vNext2 = _interpolateSeriesAt(timeH, values, evalEpochH + 2.5);
  final localPeak = math.max(
    vCur,
    math.max(math.max(vPrev1, vPrev2), math.max(vNext1, vNext2)),
  );

  if (localPeak > 0.05 && vCur >= localPeak * 0.88) return EffectPhase.peak;
  if (vCur > 0.20) return EffectPhase.offset;
  return EffectPhase.after;
}

/// Computes the mode-aware status readout for a single dose row evaluated at
/// [evalEpochH] (either the live Viewing Axis timestamp when docked, or the
/// dose's own timestamp when homed on the timeline).
///
/// Passing [cache] avoids any O(N) full-series peak scans during 120Hz scroll.
TimelineDoseReadout resolveDoseCardReadout({
  required DisplayDose dose,
  required ValenceAppController ctrl,
  required TimelineTrackMode mode,
  required double evalEpochH,
  required Color defaultColor,
  TimelinePkPdCache? cache,
}) {
  final loc = ctrl.locale.locale;
  final effectiveCache = cache ?? TimelinePkPdCache.fromController(ctrl);
  final drug = ctrl.engine.getDrug(dose.drugId);
  final groupIdLower = (drug != null ? resolveDrugGroupId(drug) : dose.drugId)
      .toLowerCase();

  final effEntry = effectiveCache.effByDrugId[dose.drugId];
  final pkEntry =
      effectiveCache.pkByGroupLower[groupIdLower] ??
      effectiveCache.pkByNameLower[dose.drugName.toLowerCase()];

  TimelineDoseReadout buildConcReadout() {
    if (pkEntry == null) {
      return TimelineDoseReadout(
        statusLabel: '—',
        intensity01: 0,
        accentColor: defaultColor,
      );
    }
    final cur = _interpolateSeriesAt(pkEntry.timeH, pkEntry.values, evalEpochH);
    final norm = pkEntry.peak > 0
        ? (cur / pkEntry.peak).clamp(0.0, 1.0)
        : 0.0;
    return TimelineDoseReadout(
      statusLabel: formatConcentration(cur, pkEntry.displayUnit),
      intensity01: norm,
      accentColor: defaultColor,
    );
  }

  TimelineDoseReadout buildEffectReadout(TimelineCachedEffEntry s) {
    final cur = _interpolateSeriesAt(s.timeH, s.values, evalEpochH).clamp(
      0.0,
      1.0,
    );
    final pct = (cur * 100).round();
    if (s.pdMode == PdMode.occupancy) {
      final tgt = ctrl.messages.clinical.targetGroupLabel(s.targetGroup);
      return TimelineDoseReadout(
        statusLabel: '$tgt $pct%',
        intensity01: cur,
        accentColor: defaultColor,
      );
    }
    final phase = _inferEffectPhaseAt(s.timeH, s.values, evalEpochH);
    final phaseLabel = getLocalizedEffectPhaseLabel(phase, loc);
    return TimelineDoseReadout(
      statusLabel: phase == EffectPhase.over
          ? phaseLabel
          : '$phaseLabel · $pct%',
      intensity01: cur,
      accentColor: defaultColor,
    );
  }

  switch (mode) {
    case TimelineTrackMode.concentration:
      return buildConcReadout();
    case TimelineTrackMode.occupancy:
      if (effEntry != null && effEntry.pdMode == PdMode.occupancy) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
    case TimelineTrackMode.effect:
      if (effEntry != null && effEntry.pdMode != PdMode.occupancy) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
    case TimelineTrackMode.combined:
      if (effEntry != null) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
  }
}

/// Returns lowercase substance/group keys that still have active plasma
/// concentration or active pharmacodynamic effect at [evalEpochH], including
/// freshly administered doses inside their early absorption/onset ramp
/// (`0 <= evalEpochH - dose.timeH <= 6h`) so active cards never drop out and
/// home prematurely before `viewingEpochH` scrolls past their timestamp.
Set<String> resolveActiveSubstanceKeysAt({
  required ValenceAppController ctrl,
  required double evalEpochH,
  TimelinePkPdCache? cache,
  List<TimelineSessionGroup> allSessions = const [],
}) {
  final effectiveCache = cache ?? TimelinePkPdCache.fromController(ctrl);
  final active = <String>{};

  bool pkActiveAt(TimelineCachedPkEntry pk, double t) {
    if (pk.peak <= 0) return false;
    final cur = _interpolateSeriesAt(pk.timeH, pk.values, t);
    return cur.isFinite &&
        cur > 0 &&
        cur * pk.pgMlFactor > 0.01 &&
        cur >= pk.peak * 0.005;
  }

  for (final pk in effectiveCache.pkEntries) {
    if (pkActiveAt(pk, evalEpochH)) {
      active.add(pk.groupIdLower);
      if (pk.drugNameLower.isNotEmpty) active.add(pk.drugNameLower);
    }
  }

  for (final eff in effectiveCache.effEntries) {
    final cur = _interpolateSeriesAt(eff.timeH, eff.values, evalEpochH);
    if (cur > 0.01) {
      active.add(eff.drugIdLower);
      active.add(eff.groupIdLower);
    }
  }

  // Absorption / onset ramp guard: right after dosing (0..6h), coarse PK grid
  // spacing (0.5..2h) or slow IM/ER absorption can sit briefly below 0.5% of a
  // large historical peak. Keep any freshly dosed substance active right down
  // to `evalEpochH == dose.timeH` if its curve rises within its onset horizon.
  if (allSessions.isNotEmpty) {
    const absorptionWindowH = 6.0;
    for (final s in allSessions) {
      for (final d in s.doses) {
        final elapsed = evalEpochH - d.timeH;
        if (elapsed < -kTimelineHomingEpsilonH || elapsed > absorptionWindowH) {
          continue;
        }
        final keys = effectiveCache.keysForDose(d);
        if (keys.any(active.contains)) continue;

        var willActivate = false;
        final eff = effectiveCache.effByDrugId[d.drugId];
        if (eff != null) {
          for (final dt in const [0.5, 1.5, 3.0, 6.0]) {
            if (_interpolateSeriesAt(eff.timeH, eff.values, evalEpochH + dt) >
                0.01) {
              willActivate = true;
              break;
            }
          }
        }
        if (!willActivate) {
          TimelineCachedPkEntry? pk;
          for (final k in keys) {
            pk =
                effectiveCache.pkByGroupLower[k] ??
                effectiveCache.pkByNameLower[k];
            if (pk != null) break;
          }
          if (pk != null) {
            final curNow = _interpolateSeriesAt(
              pk.timeH,
              pk.values,
              evalEpochH,
            );
            if (curNow.isFinite &&
                curNow > 0 &&
                curNow * pk.pgMlFactor > 0.01) {
              willActivate = true;
            } else {
              for (final dt in const [0.5, 2.0, 4.0, 6.0]) {
                if (pkActiveAt(pk, evalEpochH + dt)) {
                  willActivate = true;
                  break;
                }
              }
            }
          }
        }
        if (willActivate) {
          active.addAll(keys);
        }
      }
    }
  }

  return active;
}

/// Progressive density tiers applied to docked dose cards when many active
/// substances compete for vertical space between the top Status Watch and
/// bottom Tolerance card:
/// 1. [full] (`64.5px` single-dose): default height matching feeling cards,
///    with full typography & progress bar
/// 2. [noBar] (`50.5px` single-dose): drops the intensity progress bar
/// 3. [minimal] (`34.5px` single-dose): compact single-line drug + live readout
enum TimelineDoseCardDensity {
  full(rowHeight: 62.0),
  noBar(rowHeight: 48.0),
  minimal(rowHeight: 32.0);

  const TimelineDoseCardDensity({required this.rowHeight});

  final double rowHeight;

  double cardHeight(int doseCount) =>
      doseCount * rowHeight + math.max(0, doseCount - 1) * 1.0 + 2.5;
}

/// A previous dose session pinned cleanly at the top of the timeline viewport
/// so its original card instance smoothly translates into its top slot and
/// seamlessly detaches onto the timeline once scrolled earlier than its time.
class TimelineDockedSession {
  const TimelineDockedSession({
    required this.session,
    required this.topY,
    required this.estimatedHeight,
    this.density = TimelineDoseCardDensity.full,
  });

  final TimelineSessionGroup session;
  final double topY;
  final double estimatedHeight;
  final TimelineDoseCardDensity density;
}

/// Tiny floating-point epsilon (~0.0036 s) so exact equality
/// (`anchorEpochH == viewingEpochH`) remains docked and a session card homes
/// strictly once its dosing timestamp is ALREADY LATER than the Viewing Axis
/// (`s.anchorEpochH > viewingEpochH`).
const double kTimelineHomingEpsilonH = 1e-6;

/// Returns the IDs of all latest dose sessions at or before [viewingEpochH]
/// corresponding to substances that still have active concentration/effect at
/// [viewingEpochH] (used so cards keep streaming live Viewing Axis readouts
/// both while pinned at the top rail and while scrolling naturally between the
/// top rail and the Viewing Axis).
Set<String> selectLiveActiveSessionIds({
  required List<TimelineSessionGroup> allSessions,
  required Set<String> activeSubstanceKeys,
  required Set<String> Function(DisplayDose dose) doseKeysOf,
  required double viewingEpochH,
}) {
  if (allSessions.isEmpty || activeSubstanceKeys.isEmpty) return const {};
  final chrono = List<TimelineSessionGroup>.from(allSessions)
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  final liveIds = <String>{};
  for (final key in activeSubstanceKeys) {
    for (var i = chrono.length - 1; i >= 0; i--) {
      final s = chrono[i];
      if (s.anchorEpochH > viewingEpochH + kTimelineHomingEpsilonH) continue;
      if (s.doses.any((d) => doseKeysOf(d).contains(key))) {
        liveIds.add(s.id);
        break;
      }
    }
  }
  return liveIds;
}

/// Selects previous dose session cards that should currently be pinned at the
/// top of the timeline viewport with seamless 1:1 sticky catch & release.
///
/// Natural scroll-driven kinematics:
/// - **No Viewing-Axis wall**: a session pins at its top slot `slotY` ONLY
///   while its natural timeline position is strictly above `slotY`
///   (`naturalViewportYOf(s) < slotY`).
/// - **0px seamless release & catch**: scrolling UP brings `natY` down to
///   `slotY`, releasing the card cleanly onto the timeline at exact 1:1 scroll
///   velocity so it glides naturally across the Viewing Axis with zero jump;
///   scrolling DOWN brings `natY` up to `slotY`, catching it seamlessly.
/// - When bounded by [maxStackBottomY] and [estimateHeightForDensity] is
///   supplied, progressively compresses pinned cards through
///   `full (64.5px) -> noBar (50.5px) -> minimal (34.5px)` before ever
///   squeezing card spacing.
List<TimelineDockedSession> selectDockedActiveSessions({
  required List<TimelineSessionGroup> allSessions,
  required Set<String> activeSubstanceKeys,
  required Set<String> Function(DisplayDose dose) doseKeysOf,
  required double viewingEpochH,
  required double Function(TimelineSessionGroup s) naturalViewportYOf,
  required double Function(TimelineSessionGroup s) estimateHeightOf,
  double Function(TimelineSessionGroup s, TimelineDoseCardDensity density)?
  estimateHeightForDensity,
  required double unobstructedH,
  List<({double topY, double bottomY})> nonSessionVisibleRects = const [],
  double stickyTopPad = 8.0,
  double stackGap = 8.0,
  double? maxStackBottomY,
}) {
  if (allSessions.isEmpty || unobstructedH < 120.0) return const [];

  // Sort chronologically ascending (oldest -> newest)
  final chrono = List<TimelineSessionGroup>.from(allSessions)
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  bool isAtOrBeforeViewingAxis(TimelineSessionGroup s) =>
      s.anchorEpochH <= viewingEpochH + kTimelineHomingEpsilonH;

  // 1. For every active substance at viewingEpochH, find its latest session
  //    taken at or before the Viewing Axis.
  final selectedById = <String, TimelineSessionGroup>{};
  if (activeSubstanceKeys.isNotEmpty) {
    for (final key in activeSubstanceKeys) {
      for (var i = chrono.length - 1; i >= 0; i--) {
        final s = chrono[i];
        if (!isAtOrBeforeViewingAxis(s)) continue;
        final matches = s.doses.any((d) => doseKeysOf(d).contains(key));
        if (matches) {
          selectedById[s.id] = s;
          break;
        }
      }
    }
  }

  // 2. Fallback when no substance currently holds active concentration:
  //    if no session is currently visible inside the viewport, keep the single
  //    latest session at or before the Viewing Axis pinned until it scrolls
  //    naturally back into view.
  if (selectedById.isEmpty) {
    TimelineSessionGroup? latestBeforeViewing;
    var hasVisibleInView = false;
    for (final s in chrono) {
      final natY = naturalViewportYOf(s);
      if (natY >= stickyTopPad && natY < unobstructedH) {
        hasVisibleInView = true;
      }
      if (isAtOrBeforeViewingAxis(s)) {
        latestBeforeViewing = s;
      }
    }
    if (!hasVisibleInView && latestBeforeViewing != null) {
      selectedById[latestBeforeViewing.id] = latestBeforeViewing;
    }
  }

  if (selectedById.isEmpty) return const [];

  // 3. Chronological candidate list (oldest on top, newest below)
  final ordered = selectedById.values.toList()
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  double gapForDensity(TimelineDoseCardDensity density) => switch (density) {
    TimelineDoseCardDensity.full => stackGap,
    TimelineDoseCardDensity.noBar => math.min(stackGap, 5.0),
    TimelineDoseCardDensity.minimal => math.min(stackGap, 4.0),
  };

  ({
    List<TimelineDockedSession> pinned,
    double? ceilingLimit,
    double stackBottom,
  })
  evaluateTier(TimelineDoseCardDensity density) {
    final gap = gapForDensity(density);
    final pinned = <TimelineDockedSession>[];
    final released = <TimelineSessionGroup>[];
    var slotY = stickyTopPad;

    for (final s in ordered) {
      final natY = naturalViewportYOf(s);
      // Natural 1:1 sticky handoff: pin ONLY while natural timeline Y is
      // strictly above the sticky slot (`natY < slotY`). Once `natY >= slotY`,
      // release cleanly onto the scroll canvas with 0px discontinuity.
      if (natY >= slotY) {
        released.add(s);
        continue;
      }
      final h = estimateHeightForDensity != null
          ? estimateHeightForDensity(s, density)
          : estimateHeightOf(s);
      pinned.add(
        TimelineDockedSession(
          session: s,
          topY: slotY,
          estimatedHeight: h,
          density: density,
        ),
      );
      slotY += h + gap;
    }

    if (pinned.isEmpty) {
      return (pinned: const [], ceilingLimit: null, stackBottom: stickyTopPad);
    }

    final pinnedIds = {for (final d in pinned) d.session.id};
    final stackBottom = pinned.last.topY + pinned.last.estimatedHeight;
    final viewLineY = unobstructedH * 0.5;
    double? topmostBlockingY;

    // Released active sessions riding right below the pinned stack act as a
    // clean ceiling so the pinned stack never re-expands onto them.
    for (final s in released) {
      final natY = naturalViewportYOf(s);
      if (natY > stickyTopPad && natY < stackBottom + gap) {
        if (topmostBlockingY == null || natY < topmostBlockingY) {
          topmostBlockingY = natY;
        }
      }
    }
    // Homed future sessions strictly below the Viewing Axis.
    for (final s in chrono) {
      if (pinnedIds.contains(s.id)) continue;
      if (isAtOrBeforeViewingAxis(s)) continue;
      final natY = naturalViewportYOf(s);
      final h = estimateHeightOf(s);
      if (natY + h > stickyTopPad && natY < stackBottom + gap) {
        if (topmostBlockingY == null || natY < topmostBlockingY) {
          topmostBlockingY = natY;
        }
      }
    }
    for (final r in nonSessionVisibleRects) {
      if (r.topY >= viewLineY - 24.0 &&
          r.bottomY > stickyTopPad &&
          r.topY < stackBottom + gap) {
        if (topmostBlockingY == null || r.topY < topmostBlockingY) {
          topmostBlockingY = r.topY;
        }
      }
    }

    double? ceilingLimit;
    if (topmostBlockingY != null) {
      ceilingLimit = topmostBlockingY - gap;
    }
    if (maxStackBottomY != null) {
      final boundedBottom = math.max(stickyTopPad + 34.5, maxStackBottomY);
      ceilingLimit = ceilingLimit == null
          ? boundedBottom
          : math.min(ceilingLimit, boundedBottom);
    }

    return (
      pinned: pinned,
      ceilingLimit: ceilingLimit,
      stackBottom: stackBottom,
    );
  }

  var chosenDensity = TimelineDoseCardDensity.full;
  var eval = evaluateTier(chosenDensity);
  if (eval.pinned.isEmpty) return const [];
  if (eval.ceilingLimit == null || eval.stackBottom <= eval.ceilingLimit!) {
    return eval.pinned;
  }

  // 4. Progressive density compression when squeezed inside `[stickyTopPad,
  //    ceilingLimit]`: starting from feeling-card-matched `full` (`64.5px`),
  //    first drop the progress bar (`noBar`, `50.5px`), then streamline to
  //    single-line minimal pills (`minimal`, `34.5px`) before squeezing gaps.
  if (estimateHeightForDensity != null && maxStackBottomY != null) {
    for (final tier in const [
      TimelineDoseCardDensity.noBar,
      TimelineDoseCardDensity.minimal,
    ]) {
      final tierEval = evaluateTier(tier);
      chosenDensity = tier;
      eval = tierEval;
      if (eval.pinned.isEmpty) return const [];
      if (eval.ceilingLimit == null || eval.stackBottom <= eval.ceilingLimit!) {
        return eval.pinned;
      }
    }
  }

  final rawDocked = eval.pinned;
  final ceilingLimit = eval.ceilingLimit;
  if (ceilingLimit == null) return rawDocked;

  final stackBottom = eval.stackBottom;
  final totalStackH = stackBottom - stickyTopPad;
  final availSafeH = ceilingLimit - stickyTopPad;
  if (maxStackBottomY != null && totalStackH > availSafeH) {
    final n = rawDocked.length;
    if (n == 1) {
      return [
        TimelineDockedSession(
          session: rawDocked.first.session,
          topY: stickyTopPad,
          estimatedHeight: rawDocked.first.estimatedHeight,
          density: chosenDensity,
        ),
      ];
    }
    final lastTop = math.max(
      stickyTopPad,
      ceilingLimit - rawDocked.last.estimatedHeight,
    );
    final span = math.max(0.0, lastTop - stickyTopPad);
    final step = span / (n - 1);
    return [
      for (var i = 0; i < n; i++)
        TimelineDockedSession(
          session: rawDocked[i].session,
          topY: stickyTopPad + step * i,
          estimatedHeight: rawDocked[i].estimatedHeight,
          density: chosenDensity,
        ),
    ];
  }

  final activeGap = gapForDensity(chosenDensity);
  final resolved = List<TimelineDockedSession>.from(rawDocked);
  var ceilingY = ceilingLimit;
  for (var i = resolved.length - 1; i >= 0; i--) {
    final d = resolved[i];
    final maxAllowedTop = ceilingY - d.estimatedHeight;
    if (d.topY > maxAllowedTop) {
      resolved[i] = TimelineDockedSession(
        session: d.session,
        topY: maxAllowedTop,
        estimatedHeight: d.estimatedHeight,
        density: d.density,
      );
      ceilingY = maxAllowedTop - activeGap;
    } else {
      break;
    }
  }
  return resolved;
}

/// Formats relative elapsed time (`刚刚`, `1 小时前`, `2 天前`, etc.).
String formatTimelineRelativeTime(
  double doseEpochH,
  double nowH,
  TimelineHomeMessages msg,
) {
  final diffMin = ((nowH - doseEpochH) * 60.0).round();
  if (diffMin.abs() < 2) return msg.relativeJustNow;
  if (diffMin < 0) {
    final aheadMin = -diffMin;
    if (aheadMin < 60) return msg.relativeInMinutes(aheadMin);
    return msg.relativeInHours((aheadMin / 60.0).round());
  }
  if (diffMin < 60) return msg.relativeMinutesAgo(diffMin);
  final diffH = (diffMin / 60.0).round();
  if (diffH < 24) return msg.relativeHoursAgo(diffH);
  return msg.relativeDaysAgo((diffH / 24.0).round());
}

/// Formats remaining duration to the next scheduled dose.
String formatTimelineCountdown(Duration remaining, TimelineHomeMessages msg) {
  final totalMin = math.max(1, remaining.inMinutes);
  if (totalMin < 60) return msg.countdownMins(totalMin);
  final hours = totalMin ~/ 60;
  final mins = totalMin % 60;
  if (hours < 24) return msg.countdownHoursMins(hours, mins);
  return msg.countdownDaysHours(hours ~/ 24, hours % 24);
}
