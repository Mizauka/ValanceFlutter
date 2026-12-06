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
/// of the vertical timeline.
///
/// Omits redundant metadata already conveyed by the timeline axis (no session
/// footer, no relative time, no route pill, no timestamp label). When docked
/// under vertical crowding, progressively compresses through
/// [TimelineDoseCardDensity.full] (`76.5px`) -> [TimelineDoseCardDensity.matched]
/// (`64.5px`, matching [TimelineFeelingCard]) -> [TimelineDoseCardDensity.noBar]
/// (`50.5px`, omits progress bar) -> [TimelineDoseCardDensity.minimal] (`34.5px`,
/// compact single-line name + live readout).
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
    this.density = TimelineDoseCardDensity.full,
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
  final TimelineDoseCardDensity density;
  final TimelinePkPdCache? pkPdCache;

  static const double rowHeight = 74.0;

  /// Exact deterministic height for a given [doseCount] and [density] tier.
  static double estimateHeight(
    int doseCount, {
    TimelineDoseCardDensity density = TimelineDoseCardDensity.full,
  }) => density.cardHeight(doseCount);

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
              density: density,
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
    required this.density,
    required this.onTap,
    required this.onLongPress,
    this.pkPdCache,
  });

  final ValenceAppController ctrl;
  final DisplayDose dose;
  final TimelineTrackMode mode;
  final double evalEpochH;
  final VlLocale loc;
  final TimelineDoseCardDensity density;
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
    final readout = resolveDoseCardReadout(
      dose: dose,
      ctrl: ctrl,
      mode: mode,
      evalEpochH: evalEpochH,
      defaultColor: dotColor,
      cache: pkPdCache,
    );

    if (density == TimelineDoseCardDensity.minimal) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: density.rowHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(
              children: [
                Container(
                  width: 6.0,
                  height: 6.0,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4.5),
                Expanded(
                  child: Text(
                    drugName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 74),
                  child: Text(
                    readout.statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: dotColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final amountText =
        '${formatDoseAmount(dose.displayAmount)}${dose.displayUnit}';
    final (
      double hPad,
      double dotSize,
      double dotGap,
      double nameFont,
      double amountFont,
      double statusGap,
      double statusFont,
      double barGap,
      double barHeight,
      bool showBar,
    ) = switch (density) {
      TimelineDoseCardDensity.full => (
        9.0,
        8.0,
        5.5,
        15.5,
        13.5,
        6.5,
        14.0,
        8.0,
        4.0,
        true,
      ),
      TimelineDoseCardDensity.matched => (
        8.5,
        7.0,
        5.0,
        14.5,
        12.5,
        4.5,
        13.0,
        5.5,
        3.0,
        true,
      ),
      TimelineDoseCardDensity.noBar => (
        8.0,
        6.5,
        4.5,
        13.5,
        11.5,
        3.5,
        12.5,
        0.0,
        0.0,
        false,
      ),
      TimelineDoseCardDensity.minimal => (
        7.0,
        6.0,
        4.5,
        12.5,
        11.0,
        0.0,
        11.5,
        0.0,
        0.0,
        false,
      ),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        height: density.rowHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: dotGap),
                  Expanded(
                    child: Text(
                      drugName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: nameFont,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    amountText,
                    key: ValueKey('dose-row-amount-${dose.doseId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: amountFont,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              SizedBox(height: statusGap),
              Text(
                readout.statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: dotColor,
                  fontSize: statusFont,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  leadingDistribution: TextLeadingDistribution.even,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (showBar) ...[
                SizedBox(height: barGap),
                SizedBox(
                  key: ValueKey('dose-row-progress-bar-${dose.doseId}'),
                  height: barHeight,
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

  static const double cardHeight = 64.5;

  static double estimateHeight(FeelingEntry f) => cardHeight;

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
        height: cardHeight,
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
/// vertical timeline viewport.
///
/// Always maintains a fixed collapsed height (`64.5px`, matching
/// [TimelineFeelingCard.cardHeight]) so the dose lane's top avoidance zone
/// remains rock-solid; when expanded, additional advice content animates open
/// smoothly floating ABOVE the full-timeline backdrop scrim and dose cards
/// without squeezing them.
class TimelineFloatingStateNotesCard extends StatelessWidget {
  const TimelineFloatingStateNotesCard({
    super.key,
    required this.ctrl,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final ValenceAppController ctrl;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  /// Exact collapsed outer height (`64.5px`, matching [TimelineFeelingCard]).
  static const double collapsedHeight = TimelineFeelingCard.cardHeight;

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
    final t = context.vl;
    final loc = ctrl.locale.locale;
    final fMsg = ctrl.messages.feelings;
    final tl = ctrl.messages.timelineHome;

    final allAdvice = [
      for (final item in ctrl.feelings.advice)
        _localizeSubject(item, ctrl, loc),
    ];

    if (allAdvice.isEmpty) {
      return Container(
        height: collapsedHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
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
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 18.0,
              child: Row(
                children: [
                  VlIcon('compass', size: 14, color: t.secondary.base),
                  const SizedBox(width: 6),
                  Text(
                    tl.stateNotesCardTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5.0),
            SizedBox(
              height: 16.5,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  tl.stateNotesEmptyHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: 12.0,
                    height: 1.25,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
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
      onTap: onToggleExpanded,
      child: AnimatedContainer(
        duration: VlMotion.normal,
        curve: VlMotion.decel,
        decoration: BoxDecoration(
          color: expanded ? t.bgElevated : t.bgElevated.withValues(alpha: 0.90),
          border: Border(
            left: BorderSide(color: accent, width: 3),
            top: BorderSide(
              color: expanded
                  ? accent.withValues(alpha: 0.45)
                  : t.dividerHairline.withValues(alpha: 0.85),
            ),
            right: BorderSide(
              color: expanded
                  ? accent.withValues(alpha: 0.45)
                  : t.dividerHairline.withValues(alpha: 0.85),
            ),
            bottom: BorderSide(
              color: expanded
                  ? accent.withValues(alpha: 0.45)
                  : t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fixed top header row (`11.5 + 18.0 = 29.5px`): remains pixel-still
            // while body below smoothly expands/collapses via AnimatedSize.
            const SizedBox(height: 11.5),
            SizedBox(
              height: 18.0,
              child: Row(
                children: [
                  VlIcon(icon, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    tl.stateNotesCardTitle,
                    style: TextStyle(
                      color: accent,
                      fontSize: 12.5,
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: VlMotion.normal,
                    curve: VlMotion.decel,
                    child: VlIcon('chevron-down', size: 13, color: t.textMuted),
                  ),
                ],
              ),
            ),
            // Smooth height expand/collapse body: collapsed height is exact
            // `5.0 + 16.5 + 11.5 = 33.0px` -> total card = `62.5 + 2.0 = 64.5px`.
            AnimatedSize(
              duration: VlMotion.normal,
              curve: VlMotion.decel,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: !expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 5.0, bottom: 11.5),
                      child: SizedBox(
                        height: 16.5,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            firstCopy.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 12.0,
                              height: 1.25,
                              leadingDistribution: TextLeadingDistribution.even,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 8.0, bottom: 12.0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                firstCopy.body,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                              for (var i = 1; i < allAdvice.length; i++) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          VlIcon(
                                            _iconFor(item.severity),
                                            size: 13,
                                            color: c,
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              copy.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: t.textPrimary,
                                                fontSize: 13.0,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        copy.body,
                                        style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 12.0,
                                          height: 1.42,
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
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact tolerance summary card pinned at the bottom of the right dose lane,
/// matching the exact height of [TimelineFeelingCard] (`64.5px`) and the width
/// of the dose lane. Tapping opens [ToleranceDetailView].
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

  static const double cardHeight = TimelineFeelingCard.cardHeight;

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
                      fontSize: 13.5,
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
            const SizedBox(height: 3.5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: top != null ? leadColor : t.textMuted,
                fontSize: 12.5,
                fontWeight: top != null ? FontWeight.w700 : FontWeight.w500,
                height: 1.15,
                leadingDistribution: TextLeadingDistribution.even,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 10.5,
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
      final y = (size.height - 3.0) * 0.5;
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3.0), trackPaint);
      return;
    }
    final n = entries.length;
    const gap = 1.8;
    final barH = math.min(3.5, (size.height - gap * (n - 1)) / n);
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
