import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';
import 'stats/substance_stats_model.dart';
import 'stats/substance_stats_widgets.dart';

export 'stats/substance_stats_model.dart';

/// Secondary page replicating PsychonautWiki Journal's "My Statistics" screen:
/// metric mode switcher, time window selector, stacked bar chart, and
/// ranked per-substance summary rows.
class SubstanceStatsView extends StatefulWidget {
  const SubstanceStatsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<SubstanceStatsView> createState() => _SubstanceStatsViewState();
}

class _SubstanceStatsViewState extends State<SubstanceStatsView> {
  StatsMetricMode _metric = StatsMetricMode.commonDoses;
  StatsTimeWindow _window = StatsTimeWindow.d30;
  int? _hoveredBucket;

  String _title(VlLocale loc) => getTvpMessages(loc).dashboard.myStatsTitle;

  String _metricLabel(StatsMetricMode m, VlLocale loc) {
    final ts = getTvpMessages(loc).toleranceStats;
    return m == StatsMetricMode.count
        ? ts.metricCountLabel
        : ts.metricCommonDoseLabel;
  }

  String _windowLabel(StatsTimeWindow w, VlLocale loc) {
    final ts = getTvpMessages(loc).toleranceStats;
    return switch (w) {
      StatsTimeWindow.d14 => ts.statsWin14d,
      StatsTimeWindow.d30 => ts.statsWin30d,
      StatsTimeWindow.w8 => ts.statsWin8w,
      StatsTimeWindow.w26 => ts.statsWin26w,
      StatsTimeWindow.m12 => ts.statsWin12m,
    };
  }

  String _sinceLabel(VlLocale loc, DateTime start) => getTvpMessages(
    loc,
  ).toleranceStats.statsSinceText(_metricLabel(_metric, loc), start);

  String _emptyTitle(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.statsEmptyTitle;

  String _formatRowValue(StatsSubstanceSummary s, VlLocale loc) {
    if (_metric == StatsMetricMode.count) {
      return getTvpMessages(loc).toleranceStats.statsCountValue(s.count);
    }
    final cdStr = s.commonDoses >= 10
        ? s.commonDoses.toStringAsFixed(1)
        : s.commonDoses.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (s.hasUniformUnit && s.totalDisplayAmount > 0) {
      return '$cdStr cd (${formatDoseAmount(s.totalDisplayAmount)} ${s.displayUnit})';
    }
    return '$cdStr cd';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final stats = computeSubstanceUsageStats(
          ctrl: ctrl,
          loc: loc,
          window: _window,
          metric: _metric,
        );
        final maxSubVal = stats.substances.isEmpty
            ? 1.0
            : stats.substances
                  .map(
                    (s) => _metric == StatsMetricMode.count
                        ? s.count.toDouble()
                        : s.commonDoses,
                  )
                  .reduce(math.max);

        final hovered =
            (_hoveredBucket != null &&
                _hoveredBucket! >= 0 &&
                _hoveredBucket! < stats.buckets.length)
            ? stats.buckets[_hoveredBucket!]
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: _title(loc)),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<StatsMetricMode>(
              value: _metric,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(
                  value: StatsMetricMode.count,
                  label: _metricLabel(StatsMetricMode.count, loc),
                ),
                VlSegmentOption(
                  value: StatsMetricMode.commonDoses,
                  label: _metricLabel(StatsMetricMode.commonDoses, loc),
                ),
              ],
              onChanged: (next) => setState(() {
                _metric = next;
                _hoveredBucket = null;
              }),
            ),
            const SizedBox(height: 8),
            VlSegmentedControl<StatsTimeWindow>(
              value: _window,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                for (final w in StatsTimeWindow.values)
                  VlSegmentOption(value: w, label: _windowLabel(w, loc)),
              ],
              onChanged: (next) => setState(() {
                _window = next;
                _hoveredBucket = null;
              }),
            ),
            const SizedBox(height: 12),
            // Stacked Bar Chart (borderless surface)
            Container(
              color: t.bgSurface,
              padding: EdgeInsets.fromLTRB(
                scale.panePad,
                12,
                scale.panePad,
                10,
              ),
              child: SizedBox(
                height: scale.isPhone ? 186 : 220,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final chartW = constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : 340.0;
                    final chartH = constraints.maxHeight;
                    const rightAxisW = 34.0;
                    final plotW = math.max(40.0, chartW - rightAxisW);

                    void updateHover(double localX) {
                      if (stats.buckets.isEmpty) return;
                      final idx = ((localX / plotW) * stats.buckets.length)
                          .floor();
                      final clamped = idx.clamp(0, stats.buckets.length - 1);
                      if (_hoveredBucket != clamped) {
                        setState(() => _hoveredBucket = clamped);
                      }
                    }

                    final tipMaxW = math
                        .min(scale.isPhone ? 168.0 : 190.0, plotW - 12.0)
                        .clamp(110.0, 200.0)
                        .toDouble();
                    double? tipLeft;
                    if (hovered != null &&
                        hovered.slices.isNotEmpty &&
                        stats.buckets.isNotEmpty) {
                      final slotW = plotW / stats.buckets.length;
                      final barCenterX = (_hoveredBucket! + 0.5) * slotW;
                      final placeLeft = barCenterX > plotW * 0.52;
                      final rawLeft = placeLeft
                          ? barCenterX - tipMaxW - 10.0
                          : barCenterX + 10.0;
                      tipLeft = rawLeft
                          .clamp(4.0, math.max(4.0, plotW - tipMaxW - 4.0))
                          .toDouble();
                    }

                    return VlGestureIgnoreZone(
                      child: Listener(
                        onPointerUp: (e) {
                          if (e.kind != PointerDeviceKind.mouse &&
                              _hoveredBucket != null) {
                            setState(() => _hoveredBucket = null);
                          }
                        },
                        onPointerCancel: (e) {
                          if (e.kind != PointerDeviceKind.mouse &&
                              _hoveredBucket != null) {
                            setState(() => _hoveredBucket = null);
                          }
                        },
                        child: MouseRegion(
                          onHover: (e) => updateHover(e.localPosition.dx),
                          onExit: (_) {
                            if (_hoveredBucket != null) {
                              setState(() => _hoveredBucket = null);
                            }
                          },
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (d) => updateHover(d.localPosition.dx),
                            onHorizontalDragUpdate: (d) =>
                                updateHover(d.localPosition.dx),
                            onHorizontalDragEnd: (_) {
                              if (_hoveredBucket != null) {
                                setState(() => _hoveredBucket = null);
                              }
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  size: Size(chartW, chartH),
                                  painter: StatsStackedBarPainter(
                                    tokens: t,
                                    buckets: stats.buckets,
                                    hoveredIndex: _hoveredBucket,
                                    rightAxisW: rightAxisW,
                                  ),
                                ),
                                if (hovered != null &&
                                    hovered.slices.isNotEmpty &&
                                    tipLeft != null)
                                  Positioned(
                                    left: tipLeft,
                                    top: 8,
                                    child: IgnorePointer(
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: tipMaxW,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            color: t.bgElevated.withValues(
                                              alpha: 0.96,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.14,
                                                ),
                                                blurRadius: 10,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                hovered.label,
                                                style: TextStyle(
                                                  color: t.textPrimary,
                                                  fontSize: scale.isPhone
                                                      ? 12
                                                      : 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              for (final sl in hovered.slices
                                                  .take(4))
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 2,
                                                      ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Container(
                                                        width: 7,
                                                        height: 7,
                                                        color: sl.color,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Flexible(
                                                        child: Text(
                                                          sl.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color:
                                                                t.textSecondary,
                                                            fontSize:
                                                                scale.isPhone
                                                                ? 11.5
                                                                : 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        sl.value >= 10
                                                            ? sl.value
                                                                  .toStringAsFixed(
                                                                    1,
                                                                  )
                                                            : sl.value
                                                                  .toStringAsFixed(
                                                                    1,
                                                                  )
                                                                  .replaceFirst(
                                                                    RegExp(
                                                                      r'\.0$',
                                                                    ),
                                                                    '',
                                                                  ),
                                                        style: TextStyle(
                                                          color: t.textPrimary,
                                                          fontSize:
                                                              scale.isPhone
                                                              ? 11.5
                                                              : 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontFeatures: const [
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            VlPushPageDelayedContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlatSectionHeader(
                    title: _sinceLabel(loc, stats.rangeStart),
                    meta: '${stats.substances.length}',
                  ),
                  const SizedBox(height: 6),
                  if (stats.substances.isEmpty)
                    Container(
                      color: t.bgSurface,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: VlEmptyState(
                        compact: true,
                        shape: M3ShapeName.clover4,
                        icon: 'curve',
                        title: _emptyTitle(loc),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < stats.substances.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          StatsSubstanceRow(
                            summary: stats.substances[i],
                            valueText: _formatRowValue(
                              stats.substances[i],
                              loc,
                            ),
                            ratio: maxSubVal > 0
                                ? ((_metric == StatsMetricMode.count
                                              ? stats.substances[i].count
                                                    .toDouble()
                                              : stats.substances[i].commonDoses) /
                                          maxSubVal)
                                      .clamp(0.0, 1.0)
                                : 0.0,
                            onTap: () {
                              final rec = ctrl.engine.getDrug(
                                stats.substances[i].drugId,
                              );
                              if (rec != null) {
                                ctrl.workbench.openDrugDetailTab(rec, loc);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
