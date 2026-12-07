import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../widgets/flat_ui.dart';
import 'insights_models.dart';

/// Mood Rhythm & Trigger Co-occurrence Insights View (`情绪节律与触发`):
/// - Standard `VlSegmentSize.md` time-window switcher (`7天 | 30天 | 全部`)
/// - Summary KPI tiles (Mean Valence, Mean Arousal, Mean Spread)
/// - 4-Quadrant proportional distribution bar + breakdown
/// - 4-bucket circadian rhythm bars (`晨 / 午 / 晚 / 夜`) for Valence & Arousal
/// - Tag & context trigger co-occurrence impact ranking (positive anchors vs
///   low-mood triggers)
class MoodTriggersInsightsView extends StatefulWidget {
  const MoodTriggersInsightsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<MoodTriggersInsightsView> createState() =>
      _MoodTriggersInsightsViewState();
}

class _MoodTriggersInsightsViewState extends State<MoodTriggersInsightsView> {
  int? _windowDays = 30;

  String _signed(double v) =>
      v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

  Color _zoneColor(VlQuadrantZone zone, VlThemeTokens t) => switch (zone) {
    VlQuadrantZone.highPositive => t.primary.base,
    VlQuadrantZone.lowPositive => t.secondary.base,
    VlQuadrantZone.highNegative => t.danger.base,
    VlQuadrantZone.lowNegative => t.info.base,
    VlQuadrantZone.neutral => t.textMuted,
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings, ctrl.locale, ctrl.prefs]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final it = ctrl.messages.insightsTools;
        final report = computeMoodPatternsReport(
          entries: ctrl.feelings.entries,
          windowDays: _windowDays,
        );

        final orderedZones = const [
          VlQuadrantZone.highPositive,
          VlQuadrantZone.lowPositive,
          VlQuadrantZone.highNegative,
          VlQuadrantZone.lowNegative,
          VlQuadrantZone.neutral,
        ];

        return Column(
          key: const ValueKey('mood-triggers-insights-view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: fMsg.moodTriggersTitle),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<int?>(
              key: const ValueKey('mood-triggers-window-seg'),
              value: _windowDays,
              size: VlSegmentSize.md,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 7, label: it.reportRange7d),
                VlSegmentOption(value: 30, label: it.reportRange30d),
                VlSegmentOption(value: null, label: it.reportRangeAll),
              ],
              onChanged: (v) => setState(() => _windowDays = v),
            ),
            const SizedBox(height: 12),
            if (report.isEmpty)
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 16,
                ),
                child: VlEmptyState(
                  compact: true,
                  icon: 'compass',
                  title: fMsg.moodTriggersEmptyTitle,
                  description: fMsg.moodTriggersEmptyDesc,
                ),
              )
            else ...[
              // 1. Summary KPI strip
              Row(
                children: [
                  Expanded(
                    child: _MoodStatTile(
                      label: fMsg.moodTriggersMeanValenceLabel,
                      value: _signed(report.meanValence),
                      accent: report.meanValence >= 0
                          ? t.primary.base
                          : t.danger.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MoodStatTile(
                      label: fMsg.moodTriggersMeanArousalLabel,
                      value: _signed(report.meanArousal),
                      accent: t.secondary.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MoodStatTile(
                      label: fMsg.moodTriggersMeanSpreadLabel,
                      value: '${(report.meanSpread * 100).round()}%',
                      accent: t.info.base,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2. Quadrant distribution stacked bar + legend
              FlatSectionHeader(
                title: fMsg.moodTriggersQuadrantHeader,
                meta: fMsg.sampleCountBadge(report.totalEntries),
              ),
              const SizedBox(height: 8),
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 12,
                      child: Row(
                        children: [
                          for (final z in orderedZones)
                            if ((report.quadrantCounts[z] ?? 0) > 0)
                              Expanded(
                                flex: report.quadrantCounts[z]!,
                                child: Container(color: _zoneColor(z, t)),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < orderedZones.length; i++) ...[
                      if ((report.quadrantCounts[orderedZones[i]] ?? 0) >
                          0) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                color: _zoneColor(orderedZones[i], t),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  fMsg.zoneLabel(orderedZones[i]),
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: scale.fontSm,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${(((report.quadrantCounts[orderedZones[i]] ?? 0) / report.totalEntries) * 100).round()}% · '
                                '${fMsg.trajectoryDayEntriesCount(report.quadrantCounts[orderedZones[i]] ?? 0)}',
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: scale.fontXs,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Circadian Time-of-Day Rhythm (4 buckets)
              FlatSectionHeader(title: fMsg.moodTriggersCircadianHeader),
              const SizedBox(height: 8),
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < report.timeOfDayBuckets.length; i++) ...[
                      if (i > 0) Container(height: 1, color: t.dividerHairline),
                      _CircadianBucketRow(
                        label: fMsg.moodTriggersTimeBuckets[i],
                        bucket: report.timeOfDayBuckets[i],
                        countLabel: fMsg.trajectoryDayEntriesCount(
                          report.timeOfDayBuckets[i].count,
                        ),
                        signed: _signed,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 4. Tag & Context Co-occurrence Impact Ranking
              FlatSectionHeader(title: fMsg.moodTriggersTagsHeader),
              const SizedBox(height: 8),
              if (report.tagImpacts.isEmpty)
                Container(
                  color: t.bgSurface,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    fMsg.moodTriggersTagsEmptyHint,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontSm,
                      height: 1.45,
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < report.tagImpacts.take(12).length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      _MoodTagImpactRow(
                        impact: report.tagImpacts[i],
                        label: fMsg.tagLabel(report.tagImpacts[i].tagId),
                        countLabel: fMsg.sampleCountBadge(
                          report.tagImpacts[i].count,
                        ),
                        anchorBadge: fMsg.moodTriggersAnchorBadge,
                        triggerBadge: fMsg.moodTriggersTriggerBadge,
                        signed: _signed,
                      ),
                    ],
                  ],
                ),
            ],
          ],
        );
      },
    );
  }
}

class _MoodStatTile extends StatelessWidget {
  const _MoodStatTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      color: t.bgSurface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: scale.isPhone ? 18 : 20,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircadianBucketRow extends StatelessWidget {
  const _CircadianBucketRow({
    required this.label,
    required this.bucket,
    required this.countLabel,
    required this.signed,
  });

  final String label;
  final MoodTimeBucket bucket;
  final String countLabel;
  final String Function(double) signed;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hasData = bucket.count > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: hasData ? t.textPrimary : t.textMuted,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                hasData
                    ? 'V ${signed(bucket.meanValence)} · A ${signed(bucket.meanArousal)} · $countLabel'
                    : countLabel,
                style: TextStyle(
                  color: hasData ? t.textSecondary : t.textMuted,
                  fontSize: scale.fontXs,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _SignedMetricBar(
            value: hasData ? bucket.meanValence : 0.0,
            active: hasData,
            positiveColor: t.primary.base,
            negativeColor: t.danger.base,
          ),
          const SizedBox(height: 4),
          _SignedMetricBar(
            value: hasData ? bucket.meanArousal : 0.0,
            active: hasData,
            positiveColor: t.secondary.base,
            negativeColor: t.info.base,
          ),
        ],
      ),
    );
  }
}

class _SignedMetricBar extends StatelessWidget {
  const _SignedMetricBar({
    required this.value,
    required this.active,
    required this.positiveColor,
    required this.negativeColor,
  });

  final double value;
  final bool active;
  final Color positiveColor;
  final Color negativeColor;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final clamped = value.clamp(-1.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final half = w / 2.0;
        final barW = active ? (clamped.abs() * half).clamp(2.0, half) : 0.0;
        final left = clamped >= 0 ? half : half - barW;
        return SizedBox(
          height: 5,
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: t.bgChip)),
              Positioned(
                left: half - 0.5,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: t.dividerStrong),
              ),
              if (active)
                Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: barW,
                  child: ColoredBox(
                    color: clamped >= 0 ? positiveColor : negativeColor,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MoodTagImpactRow extends StatelessWidget {
  const _MoodTagImpactRow({
    required this.impact,
    required this.label,
    required this.countLabel,
    required this.anchorBadge,
    required this.triggerBadge,
    required this.signed,
  });

  final MoodTagImpact impact;
  final String label;
  final String countLabel;
  final String anchorBadge;
  final String triggerBadge;
  final String Function(double) signed;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final isAnchor = impact.meanValence >= 0.30;
    final isTrigger = impact.meanValence <= -0.20;
    final accent = isAnchor
        ? t.success.base
        : isTrigger
        ? t.danger.base
        : t.secondary.base;

    return Container(
      color: t.bgSurface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isAnchor || isTrigger) ...[
                Container(
                  color: accent.withValues(alpha: 0.14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    isAnchor ? anchorBadge : triggerBadge,
                    style: TextStyle(
                      color: accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                'V ${signed(impact.meanValence)} · ΔV ${signed(impact.deltaValence)} · $countLabel',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _SignedMetricBar(
            value: impact.meanValence,
            active: true,
            positiveColor: t.success.base,
            negativeColor: t.danger.base,
          ),
        ],
      ),
    );
  }
}
