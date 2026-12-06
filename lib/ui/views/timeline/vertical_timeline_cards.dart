import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';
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
                if (midTick != null)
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
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: tr.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                const Spacer(),
                Flexible(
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Piru-style co-administered dose session card rendered on the right side of
/// the vertical timeline, synced with the active [TimelineTrackMode].
///
/// When [isDocked] is `true` (pinned at top of viewport because no natural dose
/// card is on screen), readouts reflect live values at [evalEpochH] (the
/// Viewing Axis timestamp) and display a compact [dockedBannerLabel] header.
/// When homed on the timeline (`isDocked == false`), readouts reflect the
/// dosing-time state at each dose's own timestamp.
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
    this.dockedBannerLabel,
    this.maxHeight,
  });

  final ValenceAppController ctrl;
  final TimelineSessionGroup session;
  final TimelineTrackMode mode;
  final double evalEpochH;
  final ValueChanged<DisplayDose> onTapDose;
  final VoidCallback onOpenDayDetail;
  final bool isDocked;
  final String? dockedBannerLabel;
  final double? maxHeight;

  static double estimateHeight(int doseCount, {bool isDocked = false}) =>
      doseCount * 68.0 + 34.0 + (isDocked ? 24.0 : 0.0);

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final tl = ctrl.messages.timelineHome;

    final doseRows = Column(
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
            refNowH: evalEpochH,
            loc: loc,
            tl: tl,
            onTap: () => onTapDose(session.doses[i]),
          ),
        ],
      ],
    );

    return Container(
      constraints: maxHeight != null
          ? BoxConstraints(maxHeight: maxHeight!)
          : null,
      decoration: BoxDecoration(
        color: isDocked ? t.bgElevated : t.bgSurface,
        border: Border(
          top: BorderSide(
            color: isDocked ? t.secondary.base : t.dividerHairline,
            width: isDocked ? 2.0 : 1.0,
          ),
          left: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
        boxShadow: isDocked
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isDocked && dockedBannerLabel != null) ...[
            Container(
              color: t.secondary.soft.withValues(alpha: 0.65),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: t.secondary.base,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      dockedBannerLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.secondary.text,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: t.dividerHairline),
          ],
          if (maxHeight != null)
            Flexible(child: SingleChildScrollView(child: doseRows))
          else
            doseRows,
          Divider(height: 1, thickness: 1, color: t.dividerHairline),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenDayDetail,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    tl.sessionActionLabel,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  VlIcon('chevron-right', size: 11, color: t.textMuted),
                ],
              ),
            ),
          ),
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
    required this.refNowH,
    required this.loc,
    required this.tl,
    required this.onTap,
  });

  final ValenceAppController ctrl;
  final DisplayDose dose;
  final TimelineTrackMode mode;
  final double evalEpochH;
  final double refNowH;
  final VlLocale loc;
  final TimelineHomeMessages tl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final rec = ctrl.engine.getDrug(dose.drugId);
    final colorKey = resolveSubstanceColorKey(
      groupId: rec?.groupId,
      drugId: dose.drugId,
      name: dose.drugName,
    );
    final dotColor = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final drugName = resolveDisplayDrugName(
      dose.drugId,
      dose.drugName,
      ctrl.engine.allDrugs,
      loc,
    );
    final routeLabel = getLocalizedRouteLabel(dose.routeOfAdministration, loc);
    final amountText =
        '${formatDoseAmount(dose.displayAmount)} ${dose.displayUnit}';
    final relTime = formatTimelineRelativeTime(dose.timeH, refNowH, tl);
    final readout = resolveDoseCardReadout(
      dose: dose,
      ctrl: ctrl,
      mode: mode,
      evalEpochH: evalEpochH,
      defaultColor: dotColor,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    drugName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontMd,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        amountText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontSm,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      VlPillBadge(
                        label: routeLabel,
                        backgroundColor: t.secondary.soft,
                        textColor: t.secondary.text,
                        fontSize: scale.fontXs,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    relTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    readout.statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: dotColor,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 46,
                    height: 3.5,
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Container(color: t.bgChip),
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
            const SizedBox(width: 5),
            VlIcon('chevron-right', size: 12, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Compact four-quadrant mood card anchored directly onto the vertical timeline.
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

  static double estimateHeight(FeelingEntry f) =>
      f.note.trim().isNotEmpty ? 74.0 : 58.0;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final fMsg = ctrl.messages.feelings;
    final tl = ctrl.messages.timelineHome;
    final qColor = vlQuadrantColor(feeling.valence, feeling.arousal, t);
    final zoneLabel = fMsg.zoneLabel(feeling.zone);
    final tagLabels = [for (final id in feeling.tags.take(2)) fMsg.tagLabel(id)];
    final relTime = formatTimelineRelativeTime(feeling.timeH, nowH, tl);
    final spreadPct = (feeling.spread * 100).round();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: t.bgSurface,
          border: Border(
            left: BorderSide(color: qColor, width: 3),
            top: BorderSide(color: t.dividerHairline),
            right: BorderSide(color: t.dividerHairline),
            bottom: BorderSide(color: t.dividerHairline),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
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
                  bgColor: t.bgActivity,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tagLabels.isEmpty
                              ? zoneLabel
                              : '$zoneLabel · ${tagLabels.join(' / ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        relTime,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tl.feelingSpreadLabel(spreadPct),
                    style: TextStyle(
                      color: qColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (feeling.note.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      feeling.note.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            VlIcon('chevron-right', size: 11, color: t.textMuted),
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

  static const double estimatedHeight = 42.0;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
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
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: t.bgSurface,
          border: Border.all(color: t.dividerHairline),
        ),
        child: Row(
          children: [
            Text(
              dateText,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            for (final ck in summary.colorKeys.take(4)) ...[
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: ctrl.colors.getSubstanceFlutterColor(ck),
                  shape: BoxShape.circle,
                ),
              ),
            ],
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                countText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.textSecondary, fontSize: scale.fontXs),
              ),
            ),
            VlIcon('chevron-right', size: 11, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Compact floating next-dose countdown bar inspired by Piru's bottom strip,
/// anchored cleanly above `VlDockSheet`.
class TimelineNextDoseBar extends StatelessWidget {
  const TimelineNextDoseBar({
    super.key,
    required this.ctrl,
    required this.nextDose,
    required this.onQuickApply,
  });

  final ValenceAppController ctrl;
  final NextScheduledDoseInfo nextDose;
  final VoidCallback onQuickApply;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final tl = ctrl.messages.timelineHome;

    final drugName = resolveDisplayDrugName(
      nextDose.plan.drugId,
      nextDose.plan.drugName,
      ctrl.engine.allDrugs,
      loc,
    );
    final countdown = formatTimelineCountdown(nextDose.remaining, tl);

    return Container(
      height: 48,
      padding: const EdgeInsets.fromLTRB(14, 0, 6, 0),
      decoration: BoxDecoration(
        color: t.bgElevated,
        border: Border.all(color: t.dividerHairline),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          VlIcon('clock', size: 15, color: t.primary.text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tl.nextDoseBanner(drugName, countdown),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 6),
          VlIconButton(
            key: const ValueKey('timeline-next-dose-apply-btn'),
            icon: 'plus',
            size: VlIconButtonSize.md,
            tone: VlIconButtonTone.primary,
            onPressed: onQuickApply,
          ),
        ],
      ),
    );
  }
}
