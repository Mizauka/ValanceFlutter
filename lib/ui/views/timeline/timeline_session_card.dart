part of 'vertical_timeline_cards.dart';

/// Ultra-compact half-width dose session card rendered in the right card lane
/// of the vertical timeline.
///
/// Omits redundant metadata already conveyed by the timeline axis (no session
/// footer, no relative time, no route pill, no timestamp label). Its default
/// height (`64.5px` single-dose) matches [TimelineFeelingCard.cardHeight]; when
/// docked under vertical crowding, it smoothly animates height and content
/// through [TimelineDoseCardDensity.full] (`64.5px`) ->
/// [TimelineDoseCardDensity.noBar] (`50.5px`, omits progress bar) ->
/// [TimelineDoseCardDensity.minimal] (`34.5px`, single-line name + readout).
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

  static const double rowHeight = 62.0;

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
      padding: const EdgeInsets.only(top: 0.5),
      decoration: BoxDecoration(
        color: t.bgSurface.withValues(alpha: 0.72),
        border: Border(
          left: BorderSide(color: leadColor, width: 3),
          top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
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

    final Widget content;
    if (density == TimelineDoseCardDensity.minimal) {
      content = Padding(
        key: const ValueKey(TimelineDoseCardDensity.minimal),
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
      );
    } else {
      final amountText =
          '${formatDoseAmount(dose.displayAmount)}${dose.displayUnit}';
      final isFull = density == TimelineDoseCardDensity.full;
      final hPad = isFull ? 8.5 : 8.0;
      final dotSize = isFull ? 7.5 : 6.5;
      final dotGap = isFull ? 5.0 : 4.5;
      final nameFont = isFull ? 15.0 : 13.5;
      final amountFont = isFull ? 12.5 : 11.5;
      final statusGap = isFull ? 4.0 : 3.5;
      final statusFont = isFull ? 13.5 : 12.5;

      content = Padding(
        key: ValueKey(density),
        padding: EdgeInsets.symmetric(horizontal: hPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            if (isFull) ...[
              const SizedBox(height: 5.5),
              SizedBox(
                key: ValueKey('dose-row-progress-bar-${dose.doseId}'),
                height: 3.5,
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
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: VlMotion.normal,
        curve: VlMotion.decel,
        height: density.rowHeight,
        clipBehavior: Clip.hardEdge,
        decoration: const BoxDecoration(),
        child: OverflowBox(
          minHeight: 0,
          maxHeight: double.infinity,
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: VlMotion.fast,
            switchInCurve: VlMotion.decel,
            switchOutCurve: VlMotion.standard,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.center,
              children: [...previousChildren, ?currentChild],
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

