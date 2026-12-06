import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_advice_engine.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';
import '../stats/substance_stats_model.dart';
import 'vertical_timeline_model.dart';

/// Compact Piru-inspired top checklist card showing today's scheduled plan slots
/// with 1-tap smart apply (auto within ±10 min, time confirmation outside).
class TimelineTodayPlanCard extends StatelessWidget {
  const TimelineTodayPlanCard({
    super.key,
    required this.ctrl,
    required this.items,
    required this.onTapSlot,
    required this.onOpenPlans,
  });

  final ValenceAppController ctrl;
  final List<TodayPlanSlotItem> items;
  final ValueChanged<TodayPlanSlotItem> onTapSlot;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final tl = ctrl.messages.timelineHome;
    final doneCount = items.where((i) => i.taken).length;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenPlans,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
              child: Row(
                children: [
                  Text(
                    tl.todayPlansTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontMd,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  VlPillBadge(
                    label: tl.todayPlansProgress(doneCount, items.length),
                    backgroundColor: doneCount == items.length
                        ? t.secondary.soft
                        : t.bgChip,
                    textColor: doneCount == items.length
                        ? t.secondary.text
                        : t.textSecondary,
                    fontSize: scale.fontXs,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                  ),
                  const Spacer(),
                  VlIcon('chevron-right', size: 13, color: t.textMuted),
                ],
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 156),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    Divider(height: 1, thickness: 1, color: t.dividerHairline),
                    _TodayPlanRow(
                      item: items[i],
                      ctrl: ctrl,
                      loc: loc,
                      onTap: () => onTapSlot(items[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayPlanRow extends StatelessWidget {
  const _TodayPlanRow({
    required this.item,
    required this.ctrl,
    required this.loc,
    required this.onTap,
  });

  final TodayPlanSlotItem item;
  final ValenceAppController ctrl;
  final VlLocale loc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final drugName = resolveDisplayDrugName(
      item.plan.drugId,
      item.plan.drugName,
      ctrl.engine.allDrugs,
      loc,
    );
    final unit = item.plan.doseUnitForSlot(item.slot);
    final amountText = '${formatDoseAmount(item.slot.doseAmount)} $unit';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: item.taken ? t.secondary.base : Colors.transparent,
                shape: BoxShape.circle,
                border: item.taken
                    ? null
                    : Border.all(color: t.dividerStrong, width: 1.5),
              ),
              child: item.taken
                  ? Center(
                      child: VlIcon('check', size: 11, color: t.secondary.ink),
                    )
                  : null,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                drugName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: item.taken ? t.textSecondary : t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$amountText · ${item.slot.time}',
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal axis scale header aligned strictly above the vertical timeline's
/// three columns (`Time gutter | 0%..50%..100% Curve rail | Live viewing status`).
class TimelineHorizontalAxisBar extends StatelessWidget {
  const TimelineHorizontalAxisBar({
    super.key,
    required this.totalW,
    required this.leftPad,
    required this.rightPad,
    required this.railStartX,
    required this.railEndX,
    required this.cardLeftX,
    required this.mode,
    required this.tracks,
    required this.tl,
    required this.viewingStatusLabel,
    required this.isAlignedWithNow,
  });

  final double totalW;
  final double leftPad;
  final double rightPad;
  final double railStartX;
  final double railEndX;
  final double cardLeftX;
  final TimelineTrackMode mode;
  final List<VerticalCurveTrack> tracks;
  final TimelineHomeMessages tl;
  final String viewingStatusLabel;
  final bool isAlignedWithNow;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    final String minTick;
    final String? midTick;
    final String maxTick;
    if (mode == TimelineTrackMode.concentration) {
      minTick = '0';
      if (tracks.length == 1 && tracks.first.scaleMaxLabel != null) {
        midTick = null;
        maxTick = tracks.first.scaleMaxLabel!;
      } else {
        midTick = '50%';
        maxTick = tl.axisPeakLabel;
      }
    } else {
      minTick = '0%';
      midTick = '50%';
      maxTick = '100%';
    }

    final railW = math.max(40.0, railEndX - railStartX);
    final timeW = math.max(24.0, railStartX - leftPad - 6.0);
    final cardW = math.max(80.0, totalW - cardLeftX - rightPad);

    return Container(
      key: const ValueKey('timeline-horizontal-axis-bar'),
      height: 26,
      decoration: BoxDecoration(
        color: t.bgBase,
        border: Border(
          bottom: BorderSide(color: t.dividerHairline.withValues(alpha: 0.7)),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: leftPad,
            width: timeW,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                tl.axisTimeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Positioned(
            left: railStartX,
            width: railW,
            top: 0,
            bottom: 0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    minTick,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 10.0,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (midTick != null && railW >= 64.0)
                  Align(
                    alignment: Alignment.center,
                    child: Text(
                      midTick,
                      style: TextStyle(
                        color: t.textMuted.withValues(alpha: 0.8),
                        fontSize: 9.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    maxTick,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: 10.0,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Container(width: 1, height: 4, color: t.dividerStrong),
                ),
                Positioned(
                  left: railW * 0.5,
                  bottom: 0,
                  child: Container(
                    width: 1,
                    height: 3,
                    color: t.dividerHairline,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(width: 1, height: 4, color: t.dividerStrong),
                ),
              ],
            ),
          ),
          Positioned(
            left: cardLeftX,
            width: cardW,
            top: 0,
            bottom: 0,
            child: Row(
              children: [
                for (final tr in tracks.take(4))
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: tr.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      viewingStatusLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isAlignedWithNow
                            ? t.primary.text
                            : t.secondary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ultra-compact half-width dose session card rendered in the right card lane
/// of the vertical timeline, matched to [TimelineFeelingCard]'s compact scale.
///
/// Omits redundant metadata already conveyed by the timeline axis (no session
/// footer, no relative time, no route pill, no timestamp label) so each dose
/// stays crisp at ~50px tall and fits cleanly in a half-width lane.
///
/// When [isDocked] is `true`, readouts reflect live values at [evalEpochH]
/// (the Viewing Axis timestamp); when homed (`isDocked == false`), readouts
/// reflect dosing-time values at each dose's own timestamp.
class TimelineSessionCard extends StatelessWidget {
  const TimelineSessionCard({
    super.key,
    required this.ctrl,
    required this.session,
    required this.mode,
    required this.evalEpochH,
    required this.onTapDose,
    required this.onOpenDayDetail,
    this.isDocked = false,
    this.dockedStatusLabel,
    this.pkPdCache,
  });

  final ValenceAppController ctrl;
  final TimelineSessionGroup session;
  final TimelineTrackMode mode;
  final double evalEpochH;
  final ValueChanged<DisplayDose> onTapDose;
  final VoidCallback onOpenDayDetail;
  final bool isDocked;
  final String? dockedStatusLabel;
  final TimelinePkPdCache? pkPdCache;

  static const double rowHeight = 74.0;

  /// Exact deterministic height (`76.5px` single-dose, intentionally taller
  /// than [TimelineFeelingCard]'s `64.5px`), identical between homed & docked
  /// states and matched identically by [TimelineToleranceCard] / [TimelineStatsCard].
  static double estimateHeight(int doseCount) =>
      doseCount * rowHeight + math.max(0, doseCount - 1) * 1.0 + 2.5;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final loc = ctrl.locale.locale;
    final firstDose = session.doses.first;
    final leadColor = pkPdCache != null
        ? pkPdCache!.colorFor(firstDose, ctrl)
        : ctrl.colors.getSubstanceFlutterColor(
            resolveSubstanceColorKey(
              groupId: ctrl.engine.getDrug(firstDose.drugId)?.groupId,
              drugId: firstDose.drugId,
              name: firstDose.drugName,
            ),
          );

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface.withValues(alpha: 0.72),
        border: Border(
          left: BorderSide(color: leadColor, width: 3),
          top: BorderSide(
            color: isDocked
                ? t.secondary.base
                : t.dividerHairline.withValues(alpha: 0.85),
            width: isDocked ? 1.5 : 1.0,
          ),
          right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
          bottom: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < session.doses.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
            _SessionDoseRow(
              ctrl: ctrl,
              dose: session.doses[i],
              mode: mode,
              evalEpochH: isDocked ? evalEpochH : session.doses[i].timeH,
              loc: loc,
              pkPdCache: pkPdCache,
              onTap: () => onTapDose(session.doses[i]),
              onLongPress: onOpenDayDetail,
            ),
          ],
        ],
      ),
    );
  }
}

class _SessionDoseRow extends StatelessWidget {
  const _SessionDoseRow({
    required this.ctrl,
    required this.dose,
    required this.mode,
    required this.evalEpochH,
    required this.loc,
    required this.onTap,
    required this.onLongPress,
    this.pkPdCache,
  });

  final ValenceAppController ctrl;
  final DisplayDose dose;
  final TimelineTrackMode mode;
  final double evalEpochH;
  final VlLocale loc;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final TimelinePkPdCache? pkPdCache;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final dotColor = pkPdCache != null
        ? pkPdCache!.colorFor(dose, ctrl)
        : ctrl.colors.getSubstanceFlutterColor(
            resolveSubstanceColorKey(
              groupId: ctrl.engine.getDrug(dose.drugId)?.groupId,
              drugId: dose.drugId,
              name: dose.drugName,
            ),
          );
    final drugName = pkPdCache != null
        ? pkPdCache!.displayNameFor(dose, ctrl)
        : resolveDisplayDrugName(
            dose.drugId,
            dose.drugName,
            ctrl.engine.allDrugs,
            loc,
          );
    final amountText =
        '${formatDoseAmount(dose.displayAmount)}${dose.displayUnit}';
    final readout = resolveDoseCardReadout(
      dose: dose,
      ctrl: ctrl,
      mode: mode,
      evalEpochH: evalEpochH,
      defaultColor: dotColor,
      cache: pkPdCache,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        height: TimelineSessionCard.rowHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 8.0,
                    height: 8.0,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5.5),
                  Expanded(
                    child: Text(
                      drugName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    amountText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6.5),
              Text(
                readout.statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: dotColor,
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  leadingDistribution: TextLeadingDistribution.even,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8.0),
              SizedBox(
                height: 4.0,
                child: ClipRect(
                  child: Stack(
                    children: [
                      Container(color: t.bgChip.withValues(alpha: 0.65)),
                      FractionallySizedBox(
                        widthFactor: readout.intensity01.clamp(0.0, 1.0),
                        alignment: Alignment.centerLeft,
                        child: Container(color: dotColor),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact half-width four-quadrant mood card overlaid on the expanded left
/// curve rail of the vertical timeline, matched to [TimelineSessionCard]'s
/// exact compact height and translucent surface.
class TimelineFeelingCard extends StatelessWidget {
  const TimelineFeelingCard({
    super.key,
    required this.ctrl,
    required this.feeling,
    required this.nowH,
    required this.onTap,
  });

  final ValenceAppController ctrl;
  final FeelingEntry feeling;
  final double nowH;
  final VoidCallback onTap;

  static double estimateHeight(FeelingEntry f) => 64.5;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final fMsg = ctrl.messages.feelings;
    final tl = ctrl.messages.timelineHome;
    final qColor = vlQuadrantColor(feeling.valence, feeling.arousal, t);
    final zoneLabel = fMsg.zoneLabel(feeling.zone);
    final tagLabels = [for (final id in feeling.tags.take(1)) fMsg.tagLabel(id)];
    final spreadPct = (feeling.spread * 100).round();
    final trimmedNote = feeling.note.trim();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 64.5,
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.72),
          border: Border(
            left: BorderSide(color: qColor, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(
                painter: _MiniQuadrantPainter(
                  valence: feeling.valence,
                  arousal: feeling.arousal,
                  spread: feeling.spread,
                  accent: qColor,
                  axisColor: t.dividerStrong,
                  bgColor: t.bgActivity.withValues(alpha: 0.72),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tagLabels.isEmpty
                        ? zoneLabel
                        : '$zoneLabel · ${tagLabels.first}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      height: 1.18,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    trimmedNote.isNotEmpty
                        ? trimmedNote
                        : tl.feelingSpreadLabel(spreadPct),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: trimmedNote.isNotEmpty ? t.textSecondary : qColor,
                      fontSize: 13.0,
                      fontWeight: trimmedNote.isNotEmpty
                          ? FontWeight.w500
                          : FontWeight.w600,
                      height: 1.18,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniQuadrantPainter extends CustomPainter {
  const _MiniQuadrantPainter({
    required this.valence,
    required this.arousal,
    required this.spread,
    required this.accent,
    required this.axisColor,
    required this.bgColor,
  });

  final double valence;
  final double arousal;
  final double spread;
  final Color accent;
  final Color axisColor;
  final Color bgColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);
    final cx = size.width / 2;
    final cy = size.height / 2;
    final axisPaint = Paint()
      ..color = axisColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), axisPaint);
    canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), axisPaint);

    final dx = (cx + valence.clamp(-1.0, 1.0) * (cx - 4)).clamp(4.0, size.width - 4);
    final dy = (cy - arousal.clamp(-1.0, 1.0) * (cy - 4)).clamp(4.0, size.height - 4);
    final haloR = math.max(3.5, spread.clamp(0.0, 1.0) * (cx - 3));
    canvas.drawCircle(
      Offset(dx, dy),
      haloR,
      Paint()..color = accent.withValues(alpha: 0.22),
    );
    canvas.drawCircle(Offset(dx, dy), 2.8, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MiniQuadrantPainter oldDelegate) =>
      oldDelegate.valence != valence ||
      oldDelegate.arousal != arousal ||
      oldDelegate.spread != spread ||
      oldDelegate.accent != accent;
}

/// Compact per-day summary pill rendered when pinched out to Week / Month scale.
class TimelineCompactDayCard extends StatelessWidget {
  const TimelineCompactDayCard({
    super.key,
    required this.ctrl,
    required this.summary,
    required this.onTap,
  });

  final ValenceAppController ctrl;
  final TimelineDaySummary summary;
  final VoidCallback onTap;

  static const double estimatedHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final tl = ctrl.messages.timelineHome;

    final countText = summary.doses.isNotEmpty && summary.feelings.isNotEmpty
        ? tl.daySummaryBoth(summary.doses.length, summary.feelings.length)
        : summary.doses.isNotEmpty
        ? tl.daySummaryDosesOnly(summary.doses.length)
        : tl.daySummaryFeelingsOnly(summary.feelings.length);

    final dateText = '${summary.dayDate.month}/${summary.dayDate.day}';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: estimatedHeight,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.72),
          border: Border.all(color: t.dividerHairline.withValues(alpha: 0.85)),
        ),
        child: Row(
          children: [
            Text(
              dateText,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 14.0,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            for (final ck in summary.colorKeys.take(3)) ...[
              Container(
                width: 6.5,
                height: 6.5,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: ctrl.colors.getSubstanceFlutterColor(ck),
                  shape: BoxShape.circle,
                ),
              ),
            ],
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                countText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.textSecondary, fontSize: 13.0),
              ),
            ),
            VlIcon('chevron-right', size: 12, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Floating top Status Watch (`状态留意`) banner overlaid at the top of the
/// vertical timeline viewport; reports its exact rendered height so dose cards
/// automatically avoid it with zero overlap.
class TimelineFloatingStateNotesCard extends StatefulWidget {
  const TimelineFloatingStateNotesCard({
    super.key,
    required this.ctrl,
    required this.onHeightChanged,
  });

  final ValenceAppController ctrl;
  final ValueChanged<double> onHeightChanged;

  static double defaultHeight({required bool hasAdvice}) => 54.0;

  @override
  State<TimelineFloatingStateNotesCard> createState() =>
      _TimelineFloatingStateNotesCardState();
}

class _TimelineFloatingStateNotesCardState
    extends State<TimelineFloatingStateNotesCard> {
  final GlobalKey _cardKey = GlobalKey();
  bool _expanded = false;
  double _lastReportedH = -1.0;

  void _scheduleHeightReport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final h = box.size.height;
      if ((h - _lastReportedH).abs() > 0.5) {
        _lastReportedH = h;
        widget.onHeightChanged(h);
      }
    });
  }

  FeelingAdviceItem _localizeSubject(
    FeelingAdviceItem item,
    ValenceAppController ctrl,
    VlLocale loc,
  ) {
    final id = item.subjectDrugId;
    final rawName = item.subjectName;
    if ((id == null || id.isEmpty) && (rawName == null || rawName.isEmpty)) {
      return item;
    }
    final direct = id != null ? ctrl.engine.getDrug(id) : null;
    if (direct != null) {
      return item.withSubjectName(getDrugPrimaryName(direct, loc));
    }
    final resolved = resolveDisplayDrugName(
      id ?? '',
      rawName ?? '',
      ctrl.engine.allDrugs,
      loc,
    );
    return item.withSubjectName(resolved.isNotEmpty ? resolved : rawName);
  }

  Color _accentFor(FeelingAdviceSeverity severity, VlThemeTokens t) =>
      switch (severity) {
        FeelingAdviceSeverity.warning => t.danger.base,
        FeelingAdviceSeverity.caution => t.warning.base,
        FeelingAdviceSeverity.info => t.info.base,
        FeelingAdviceSeverity.positive => t.success.base,
      };

  String _iconFor(FeelingAdviceSeverity severity) => switch (severity) {
    FeelingAdviceSeverity.warning => 'warning',
    FeelingAdviceSeverity.caution => 'alert-circle',
    FeelingAdviceSeverity.info => 'info',
    FeelingAdviceSeverity.positive => 'check-circle',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final t = context.vl;
    final loc = ctrl.locale.locale;
    final fMsg = ctrl.messages.feelings;
    final tl = ctrl.messages.timelineHome;

    final allAdvice = [
      for (final item in ctrl.feelings.advice)
        _localizeSubject(item, ctrl, loc),
    ];
    _scheduleHeightReport();

    if (allAdvice.isEmpty) {
      return Container(
        key: _cardKey,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: t.bgElevated.withValues(alpha: 0.90),
          border: Border(
            left: BorderSide(color: t.secondary.base, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                VlIcon('compass', size: 14, color: t.secondary.base),
                const SizedBox(width: 6),
                Text(
                  tl.stateNotesCardTitle,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tl.stateNotesEmptyHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 11.5,
                height: 1.25,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ],
        ),
      );
    }

    final first = allAdvice.first;
    final firstCopy = fMsg.adviceCopy(first);
    final accent = _accentFor(first.severity, t);
    final icon = _iconFor(first.severity);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        key: _cardKey,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: t.bgElevated.withValues(alpha: 0.90),
          border: Border(
            left: BorderSide(color: accent, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                VlIcon(icon, size: 14, color: accent),
                const SizedBox(width: 6),
                Text(
                  tl.stateNotesCardTitle,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                if (allAdvice.length > 1) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                    ),
                    child: Text(
                      '${allAdvice.length}',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    firstCopy.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0.0,
                  duration: VlMotion.fast,
                  curve: VlMotion.standard,
                  child: VlIcon('chevron-down', size: 13, color: t.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (!_expanded)
              Text(
                firstCopy.body,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 11.5,
                  height: 1.25,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 168),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        firstCopy.body,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: 12.0,
                          height: 1.4,
                        ),
                      ),
                      for (var i = 1; i < allAdvice.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Divider(
                            height: 1,
                            thickness: 1,
                            color: t.dividerHairline,
                          ),
                        ),
                        () {
                          final item = allAdvice[i];
                          final copy = fMsg.adviceCopy(item);
                          final c = _accentFor(item.severity, t);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  VlIcon(_iconFor(item.severity), size: 13, color: c),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      copy.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                copy.body,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 11.5,
                                  height: 1.38,
                                ),
                              ),
                            ],
                          );
                        }(),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact tolerance summary card pinned at the bottom of the right dose lane,
/// matching the exact width and height (`76.5px`) of a single-dose
/// [TimelineSessionCard]. Tapping opens [ToleranceDetailView].
class TimelineToleranceCard extends StatelessWidget {
  const TimelineToleranceCard({
    super.key,
    required this.ctrl,
    required this.nowH,
    required this.onTap,
  });

  final ValenceAppController ctrl;
  final double nowH;
  final VoidCallback onTap;

  static double get cardHeight => TimelineSessionCard.estimateHeight(1);

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final loc = ctrl.locale.locale;
    final tl = ctrl.messages.timelineHome;

    final tolStartH = nowH - 60.0 * 24.0;
    final tolEndH = nowH + 7.0 * 24.0;
    final tolStates = [
      for (final s in ctrl.engine.toleranceStates)
        if (s.segments.any(
              (seg) => seg.endH >= tolStartH && seg.startH <= tolEndH,
            ) ||
            s.isActive)
          s,
    ]..sort((a, b) => b.currentTolerance.compareTo(a.currentTolerance));

    final top = tolStates.isNotEmpty ? tolStates.first : null;
    final Color leadColor;
    final String subtitle;
    if (top != null) {
      final ck = resolveSubstanceColorKey(
        groupId: top.groupId,
        drugId: top.drugId,
        name: top.name,
      );
      leadColor = ctrl.colors.getSubstanceFlutterColor(ck);
      final name = getDrugPrimaryNameFromParts(
        drugId: top.drugId,
        name: top.name,
        zhName: top.zhName,
        locale: loc,
      );
      final pct = (top.currentTolerance * 100).round();
      subtitle = '$name · $pct%';
    } else {
      leadColor = t.dividerStrong;
      subtitle = tl.toleranceCardEmpty;
    }

    final barEntries = <({Color color, double ratio})>[
      for (final s in tolStates.take(3))
        (
          color: ctrl.colors.getSubstanceFlutterColor(
            resolveSubstanceColorKey(
              groupId: s.groupId,
              drugId: s.drugId,
              name: s.name,
            ),
          ),
          ratio: s.currentTolerance.clamp(0.0, 1.0),
        ),
    ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: cardHeight,
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.78),
          border: Border(
            left: BorderSide(color: leadColor, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tl.toleranceCardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
                if (tolStates.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    tl.toleranceActiveCount(tolStates.length),
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(width: 2),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: top != null ? leadColor : t.textMuted,
                fontSize: 13.0,
                fontWeight: top != null ? FontWeight.w700 : FontWeight.w500,
                height: 1.15,
                leadingDistribution: TextLeadingDistribution.even,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 12.0,
              child: CustomPaint(
                painter: _MiniToleranceBarsPainter(
                  trackColor: t.bgChip.withValues(alpha: 0.65),
                  entries: barEntries,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniToleranceBarsPainter extends CustomPainter {
  const _MiniToleranceBarsPainter({
    required this.trackColor,
    required this.entries,
  });

  final Color trackColor;
  final List<({Color color, double ratio})> entries;

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()..color = trackColor;
    if (entries.isEmpty) {
      final y = (size.height - 3.5) * 0.5;
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3.5), trackPaint);
      return;
    }
    final n = entries.length;
    const gap = 2.0;
    final barH = math.min(4.0, (size.height - gap * (n - 1)) / n);
    final totalH = barH * n + gap * (n - 1);
    var y = (size.height - totalH) * 0.5;
    for (final e in entries) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, barH), trackPaint);
      final fillW = math.max(3.0, size.width * e.ratio);
      canvas.drawRect(
        Rect.fromLTWH(0, y, fillW, barH),
        Paint()..color = e.color,
      );
      y += barH + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniToleranceBarsPainter oldDelegate) =>
      oldDelegate.trackColor != trackColor ||
      oldDelegate.entries.length != entries.length;
}

/// Compact 30-day usage statistics card pinned at the bottom of the right dose
/// lane, matching the exact width and height (`76.5px`) of a single-dose
/// [TimelineSessionCard]. Tapping opens [SubstanceStatsView].
class TimelineStatsCard extends StatelessWidget {
  const TimelineStatsCard({
    super.key,
    required this.ctrl,
    required this.onTap,
  });

  final ValenceAppController ctrl;
  final VoidCallback onTap;

  static double get cardHeight => TimelineSessionCard.estimateHeight(1);

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final loc = ctrl.locale.locale;
    final tl = ctrl.messages.timelineHome;

    final stats30 = computeSubstanceUsageStats(
      ctrl: ctrl,
      loc: loc,
      window: StatsTimeWindow.d30,
      metric: StatsMetricMode.commonDoses,
    );
    var totalDoses = 0;
    for (final s in stats30.substances) {
      totalDoses += s.count;
    }
    final top = stats30.substances.isNotEmpty ? stats30.substances.first : null;
    final leadColor = top?.color ?? t.primary.base;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: cardHeight,
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.78),
          border: Border(
            left: BorderSide(color: leadColor, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tl.statsCardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
                if (totalDoses > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    tl.statsCardDoseCount(totalDoses),
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(width: 2),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              top != null ? top.name : tl.statsCardEmpty,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: top != null ? leadColor : t.textMuted,
                fontSize: 13.0,
                fontWeight: top != null ? FontWeight.w700 : FontWeight.w500,
                height: 1.15,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 14.0,
              child: CustomPaint(
                painter: _MiniStatsBarsPainter(
                  tickColor: t.dividerHairline,
                  buckets: stats30.buckets,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatsBarsPainter extends CustomPainter {
  const _MiniStatsBarsPainter({
    required this.tickColor,
    required this.buckets,
  });

  final Color tickColor;
  final List<StatsTimeBucket> buckets;

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;
    final n = buckets.length;
    final slotW = size.width / n;
    final barW = math.max(1.8, math.min(5.0, slotW * 0.68));
    var maxTotal = 0.0;
    for (final b in buckets) {
      if (b.total > maxTotal) maxTotal = b.total;
    }
    final tickPaint = Paint()..color = tickColor;
    final baseY = size.height;
    for (var i = 0; i < n; i++) {
      final b = buckets[i];
      final cx = i * slotW + slotW * 0.5;
      if (b.slices.isEmpty || maxTotal <= 0) {
        canvas.drawRect(
          Rect.fromLTWH(cx - barW * 0.5, baseY - 1.5, barW, 1.5),
          tickPaint,
        );
        continue;
      }
      var curY = baseY;
      for (final sl in b.slices) {
        final h = math.max(2.0, (sl.value / maxTotal) * (size.height - 1.0));
        final topY = math.max(0.0, curY - h);
        canvas.drawRect(
          Rect.fromLTRB(cx - barW * 0.5, topY, cx + barW * 0.5, curY),
          Paint()..color = sl.color,
        );
        curY = topY;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MiniStatsBarsPainter oldDelegate) =>
      oldDelegate.tickColor != tickColor || oldDelegate.buckets != buckets;
}
