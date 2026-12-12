import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';

part 'vertical_timeline_sessions.dart';
part 'vertical_timeline_tracks.dart';
part 'vertical_timeline_pkpd_cache.dart';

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
