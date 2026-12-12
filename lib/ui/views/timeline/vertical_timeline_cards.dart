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

part 'timeline_session_card.dart';
part 'timeline_feeling_and_day_cards.dart';
part 'timeline_status_cards.dart';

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
    this.isMoodMode = false,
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
  final bool isMoodMode;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    final String minTick;
    final String? midTick;
    final String maxTick;
    if (isMoodMode) {
      minTick = tl.axisMoodLow;
      midTick = '0';
      maxTick = tl.axisMoodHigh;
    } else if (mode == TimelineTrackMode.concentration) {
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

