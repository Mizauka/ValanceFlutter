part of 'vertical_timeline_cards.dart';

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
    this.wide = false,
  });

  final ValenceAppController ctrl;
  final FeelingEntry feeling;
  final double nowH;
  final VoidCallback onTap;
  final bool wide;

  static const double cardHeight = 64.5;
  static const double wideCardHeight = 76.0;

  static double estimateHeight(FeelingEntry f, {bool wide = false}) =>
      wide ? wideCardHeight : cardHeight;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final fMsg = ctrl.messages.feelings;
    final tl = ctrl.messages.timelineHome;
    final qColor = vlQuadrantColor(feeling.valence, feeling.arousal, t);
    final zoneLabel = fMsg.zoneLabel(feeling.zone);
    final tagLabels = [
      for (final id in feeling.tags.take(wide ? 2 : 1)) fMsg.tagLabel(id),
    ];
    final spreadPct = (feeling.spread * 100).round();
    final trimmedNote = feeling.note.trim();
    final h = wide ? wideCardHeight : cardHeight;

    String signed(double v) =>
        v >= 0 ? '+${v.toStringAsFixed(1)}' : v.toStringAsFixed(1);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: wide ? t.bgSurface : t.bgSurface.withValues(alpha: 0.72),
          border: Border(
            left: BorderSide(color: qColor, width: 3),
            top: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            right: BorderSide(color: t.dividerHairline.withValues(alpha: 0.85)),
            bottom: BorderSide(
              color: t.dividerHairline.withValues(alpha: 0.85),
            ),
          ),
        ),
        padding: EdgeInsets.symmetric(horizontal: wide ? 10 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: wide ? 36 : 30,
              height: wide ? 36 : 30,
              child: CustomPaint(
                painter: _MiniQuadrantPainter(
                  valence: feeling.valence,
                  arousal: feeling.arousal,
                  spread: feeling.spread,
                  accent: qColor,
                  axisColor: t.dividerStrong,
                  bgColor: t.bgActivity.withValues(alpha: wide ? 0.9 : 0.72),
                ),
              ),
            ),
            SizedBox(width: wide ? 10 : 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tagLabels.isEmpty
                              ? zoneLabel
                              : '$zoneLabel · ${tagLabels.join(' / ')}',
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
                      ),
                      if (wide) ...[
                        const SizedBox(width: 6),
                        Text(
                          'V${signed(feeling.valence)} A${signed(feeling.arousal)}',
                          style: TextStyle(
                            color: qColor,
                            fontSize: 11.0,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    trimmedNote.isNotEmpty
                        ? trimmedNote
                        : tl.feelingSpreadLabel(spreadPct),
                    maxLines: wide ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: trimmedNote.isNotEmpty ? t.textSecondary : qColor,
                      fontSize: 13.0,
                      fontWeight: trimmedNote.isNotEmpty
                          ? FontWeight.w500
                          : FontWeight.w600,
                      height: 1.22,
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

