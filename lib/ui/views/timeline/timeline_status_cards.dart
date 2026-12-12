part of 'vertical_timeline_cards.dart';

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
    this.nowH,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final ValenceAppController ctrl;
  final double? nowH;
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
    if (id == null || id.isEmpty) {
      return item;
    }
    final direct = ctrl.engine.getDrug(id);
    if (direct != null) {
      return item.withSubjectName(getDrugPrimaryName(direct, loc));
    }
    final resolved = resolveDisplayDrugName(
      id,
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
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final fMsg = ctrl.messages.feelings;

    final rawAdvice = nowH != null
        ? ctrl.feelings.adviceAt(nowH!)
        : ctrl.feelings.advice;
    final allAdvice = [
      for (final item in rawAdvice)
        _localizeSubject(item, ctrl, loc),
    ];

    if (allAdvice.isEmpty) {
      return const SizedBox.shrink();
    }

    final first = allAdvice.first;
    final firstCopy = fMsg.adviceCopy(first);
    final accent = _accentFor(first.severity, t);
    final icon = _iconFor(first.severity);

    Widget buildCalloutCard({
      required Color cardAccent,
      required String cardIcon,
      required String title,
      required String body,
      required bool collapsible,
      Key? titleKey,
      Key? bodyKey,
    }) {
      return Container(
        constraints: collapsible
            ? const BoxConstraints(minHeight: collapsedHeight)
            : null,
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            cardAccent.withValues(alpha: 0.11),
            t.bgElevated,
          ),
          border: Border(left: BorderSide(color: cardAccent, width: 3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Constant padding + typography between collapsed & expanded keeps
            // the title and first body line at identical (x, y) coordinates.
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 11, 11, 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 18),
                child: Row(
                  children: [
                    VlIcon(cardIcon, size: 13, color: cardAccent),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        title,
                        key: titleKey,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                    if (collapsible) ...[
                      if (allAdvice.length > 1) ...[
                        const SizedBox(width: 6),
                        Text(
                          fMsg.groupCountBadge(allAdvice.length),
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontXs * 0.85,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: VlMotion.normal,
                        curve: VlMotion.decel,
                        child: VlIcon(
                          'chevron-down',
                          size: 13,
                          color: t.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 0, 11, 10.5),
              child: collapsible
                  ? AnimatedSize(
                      duration: VlMotion.normal,
                      curve: VlMotion.decel,
                      alignment: Alignment.topLeft,
                      clipBehavior: Clip.hardEdge,
                      child: Text(
                        body,
                        key: bodyKey,
                        maxLines: expanded ? null : 1,
                        overflow: expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontXs,
                          height: 1.48,
                        ),
                      ),
                    )
                  : Text(
                      body,
                      key: bodyKey,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontXs,
                        height: 1.48,
                      ),
                    ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggleExpanded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          buildCalloutCard(
            cardAccent: accent,
            cardIcon: icon,
            title: firstCopy.title,
            body: firstCopy.body,
            collapsible: true,
            titleKey: const ValueKey('timeline-state-notes-primary-title'),
            bodyKey: const ValueKey('timeline-state-notes-primary-body'),
          ),
          if (allAdvice.length > 1)
            AnimatedSize(
              duration: VlMotion.normal,
              curve: VlMotion.decel,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: !expanded
                  ? const SizedBox.shrink()
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 1; i < allAdvice.length; i++) ...[
                              const SizedBox(height: 6),
                              () {
                                final item = allAdvice[i];
                                final copy = fMsg.adviceCopy(item);
                                return buildCalloutCard(
                                  cardAccent: _accentFor(item.severity, t),
                                  cardIcon: _iconFor(item.severity),
                                  title: copy.title,
                                  body: copy.body,
                                  collapsible: false,
                                );
                              }(),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
        ],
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
