import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/flat_ui.dart';
import '../widgets/tolerance_timeline_chart.dart';

enum InsightTolRange { days7, days30, days60 }

class InsightsToleranceSection extends StatelessWidget {
  const InsightsToleranceSection({
    super.key,
    required this.ctrl,
    required this.loc,
    required this.inSidebar,
    required this.range,
    required this.windowDays,
    required this.onRangeChanged,
  });

  final ValenceAppController ctrl;
  final VlLocale loc;
  final bool inSidebar;
  final InsightTolRange range;
  final double windowDays;
  final ValueChanged<InsightTolRange> onRangeChanged;

  ToleranceStatsMessages get _ts => getTvpMessages(loc).toleranceStats;

  String _sectionTitle() => _ts.insightsTolTitle;

  String _activeMeta(int active, int total) =>
      _ts.insightsTolActiveMeta(active, total);

  String _rangeLabel(InsightTolRange r) => switch (r) {
    InsightTolRange.days7 => _ts.rangeDays7,
    InsightTolRange.days30 => _ts.rangeDays30,
    InsightTolRange.days60 => _ts.rangeDays60,
  };

  String _odeSubtitle() => _ts.insightsOdeSubtitle;

  String _timelineSubtitle() => _ts.insightsTimelineSubtitle;

  String _emptyTitle() => _ts.insightsEmptyTitle;

  String _emptyBody() => _ts.insightsEmptyBody;

  String _openFullBtnLabel() => _ts.openFullForecastBtn;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final cardBg = inSidebar ? t.bgActivity : t.bgSurface;
    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    final windowStartH = nowH - windowDays * 24.0;
    final windowEndH = nowH + (range == InsightTolRange.days7 ? 3.0 : 7.0) * 24.0;

    final allStates = ctrl.engine.toleranceStates;
    final activeCount = allStates.where((s) => s.isActive).length;
    final visibleStates = [
      for (final s in allStates)
        if (s.segments.any(
              (seg) => seg.endH >= windowStartH && seg.startH <= windowEndH,
            ) ||
            s.isActive)
          s,
    ];
    final chartStates = visibleStates.isNotEmpty ? visibleStates : allStates;

    return Column(
      key: const ValueKey('insights-tolerance-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlatSectionHeader(
          title: _sectionTitle(),
          meta: allStates.isEmpty ? null : _activeMeta(activeCount, allStates.length),
        ),
        const SizedBox(height: 10),
        if (allStates.isEmpty)
          Container(
            color: cardBg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    VlIcon('activity', size: 15, color: t.primary.base),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _emptyTitle(),
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.isPhone ? scale.fontSm : 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _emptyBody(),
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.isPhone ? scale.fontXs : 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          )
        else ...[
          VlSegmentedControl<InsightTolRange>(
            value: range,
            surface: inSidebar
                ? VlSegmentSurface.surface
                : VlSegmentSurface.activity,
            fullWidth: true,
            options: [
              for (final r in InsightTolRange.values)
                VlSegmentOption(value: r, label: _rangeLabel(r)),
            ],
            onChanged: onRangeChanged,
          ),
          const SizedBox(height: 10),
          // 1. Continuous 0%–100% Receptor Downregulation Curve 1 - R(t)
          Container(
            color: cardBg,
            padding: EdgeInsets.all(inSidebar ? 10 : scale.panePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _odeSubtitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontXs,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '0–100%',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ReceptorToleranceCurveChart(
                  states: chartStates,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  height: inSidebar ? 148 : 176,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 2. Journal-style Horizontal Tolerance Timeline
          Container(
            color: cardBg,
            padding: EdgeInsets.all(inSidebar ? 10 : scale.panePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _timelineSubtitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                ToleranceTimelineChart(
                  states: chartStates,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  compact: inSidebar,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // 3. Per-substance detailed PK/PD receptor breakdown cards
          for (var i = 0; i < chartStates.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _InsightToleranceCard(
              ctrl: ctrl,
              loc: loc,
              state: chartStates[i],
              nowH: nowH,
              cardBg: cardBg,
              inSidebar: inSidebar,
            ),
          ],
          const SizedBox(height: 10),
          VlButton(
            key: const ValueKey('insights-open-tolerance-detail-btn'),
            size: scale.isPhone ? VlButtonSize.md : VlButtonSize.sm,
            variant: VlButtonVariant.secondary,
            shape: VlButtonShape.morph,
            block: true,
            icon: 'clock',
            onPressed: () => ctrl.workbench.openToleranceDetail(loc),
            child: Text(_openFullBtnLabel()),
          ),
        ],
      ],
    );
  }
}

class _InsightToleranceCard extends StatelessWidget {
  const _InsightToleranceCard({
    required this.ctrl,
    required this.loc,
    required this.state,
    required this.nowH,
    required this.cardBg,
    required this.inSidebar,
  });

  final ValenceAppController ctrl;
  final VlLocale loc;
  final SubstanceToleranceState state;
  final double nowH;
  final Color cardBg;
  final bool inSidebar;

  ToleranceStatsMessages get _ts => getTvpMessages(loc).toleranceStats;

  String _tolBadge(int pct) => _ts.activeTolBadge(pct);

  String _clearedBadge() => _ts.baselineBadge;

  String _receptorLabel(int rPct) => _ts.receptorSensitivityText(rPct);

  String _peakLabel(int pPct) => _ts.peakPctText(pPct);

  String _washoutText() {
    String? halfDate;
    String? zeroDate;
    if (state.estimatedHalfTimeH != null && state.estimatedHalfTimeH! > nowH) {
      final dt = epochHoursToDateTime(state.estimatedHalfTimeH!);
      halfDate = '${dt.month}/${dt.day}';
    }
    if (state.estimatedZeroTimeH != null && state.estimatedZeroTimeH! > nowH) {
      final dt = epochHoursToDateTime(state.estimatedZeroTimeH!);
      zeroDate = '${dt.month}/${dt.day}';
    }
    final parts = <String>[];
    if (halfDate != null && halfDate != zeroDate) {
      parts.add(_ts.halfDateText(halfDate));
    }
    if (zeroDate != null) {
      parts.add(_ts.zeroDateText(zeroDate));
    }
    return parts.join(' · ');
  }

  String _crossSummary() {
    final grp = state.profile.crossToleranceGroup;
    if (grp == null) return '';
    final grpLabel = formatCrossToleranceGroupLabel(grp, loc);
    if (state.crossTolerantDrugNames.isNotEmpty) {
      final peers = state.crossTolerantDrugNames.join('、');
      return _ts.crossPeersText(grpLabel, peers);
    }
    return _ts.crossClassText(grpLabel);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final colorKey = resolveSubstanceColorKey(
      groupId: state.groupId,
      drugId: state.drugId,
      name: state.name,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = getDrugPrimaryNameFromParts(
      drugId: state.drugId,
      name: state.name,
      zhName: state.zhName,
      locale: loc,
    );
    final tolPct = (state.currentTolerance * 100).round();
    final rPct = (state.currentReceptorR * 100).round();
    final peakPct = (state.peakTolerance * 100).round();
    final ec50Mult = state.ec50Multiplier.toStringAsFixed(2);
    final washout = _washoutText();
    final cross = _crossSummary();

    return Container(
      color: cardBg,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: color),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: inSidebar ? 9 : 11,
                  vertical: 9,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.isPhone ? scale.fontMd : 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          color: state.isActive
                              ? color.withValues(alpha: 0.16)
                              : t.bgChip,
                          child: Text(
                            state.isActive
                                ? _tolBadge(tolPct)
                                : _clearedBadge(),
                            style: TextStyle(
                              color: state.isActive ? color : t.textMuted,
                              fontSize: scale.isPhone ? scale.fontXs : 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Flat borderless tolerance fill bar
                    SizedBox(
                      height: 4,
                      width: double.infinity,
                      child: ColoredBox(
                        color: t.bgChip,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: state.currentTolerance.clamp(0.0, 1.0),
                            heightFactor: 1.0,
                            child: ColoredBox(color: color),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _metricTag(
                          context,
                          text: _receptorLabel(rPct),
                          highlight: state.currentReceptorR < 0.85,
                        ),
                        _metricTag(
                          context,
                          text: 'EC50 ×$ec50Mult',
                          highlight: state.ec50Multiplier >= 1.25,
                        ),
                        if (peakPct > 0)
                          _metricTag(context, text: _peakLabel(peakPct)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'k_down ${state.profile.kDown.toStringAsFixed(3)} · '
                      'k_rec ${state.profile.kRec.toStringAsFixed(4)} h⁻¹'
                      '${washout.isNotEmpty ? ' · $washout' : ''}',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.isPhone ? scale.fontXs : 10.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        height: 1.4,
                      ),
                    ),
                    if (cross.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        cross,
                        style: TextStyle(
                          color: state.crossTolerantDrugNames.isNotEmpty
                              ? t.primary.text
                              : t.textSecondary,
                          fontSize: scale.isPhone ? scale.fontXs : 10.5,
                          fontWeight: state.crossTolerantDrugNames.isNotEmpty
                              ? FontWeight.w600
                              : FontWeight.w400,
                          height: 1.35,
                        ),
                      ),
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

  Widget _metricTag(
    BuildContext context, {
    required String text,
    bool highlight = false,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: highlight ? t.primary.soft : t.bgChip,
      child: Text(
        text,
        style: TextStyle(
          color: highlight ? t.primary.text : t.textSecondary,
          fontSize: scale.isPhone ? scale.fontXs : 10.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
