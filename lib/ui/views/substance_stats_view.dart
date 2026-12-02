import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/engine_store.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/flat_ui.dart';

enum StatsMetricMode { count, commonDoses }

enum StatsTimeWindow { d14, d30, w8, w26, m12 }

class StatsBarSlice {
  const StatsBarSlice({
    required this.colorKey,
    required this.color,
    required this.name,
    required this.value,
  });

  final String colorKey;
  final Color color;
  final String name;
  final double value;
}

class StatsTimeBucket {
  const StatsTimeBucket({
    required this.start,
    required this.end,
    required this.label,
    required this.slices,
  });

  final DateTime start;
  final DateTime end;
  final String label;
  final List<StatsBarSlice> slices;

  double get total {
    var s = 0.0;
    for (final sl in slices) {
      s += sl.value;
    }
    return s;
  }
}

class StatsSubstanceSummary {
  const StatsSubstanceSummary({
    required this.colorKey,
    required this.drugId,
    required this.name,
    required this.color,
    required this.count,
    required this.commonDoses,
    required this.totalDisplayAmount,
    required this.displayUnit,
    required this.hasUniformUnit,
  });

  final String colorKey;
  final String drugId;
  final String name;
  final Color color;
  final int count;
  final double commonDoses;
  final double totalDisplayAmount;
  final String displayUnit;
  final bool hasUniformUnit;
}

/// Computes normalized common-dose equivalents (`cd`) for a recorded dose.
double computeCommonDoseEquivalent(DisplayDose dose, DrugRecord? drug) {
  if (dose.routeOfAdministration.toLowerCase() == 'patchremove') return 0.0;
  final tiers = getDosageTiers(drug, dose.routeOfAdministration);
  if (tiers != null && tiers.common > 0) {
    final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
    final inTierUnit = mgToDoseUnit(
      dose.doseAmount,
      tiers.unit,
      densityGPerMl: density,
    );
    if (inTierUnit > 0) {
      return (inTierUnit / tiers.common).clamp(0.05, 50.0);
    }
  }
  return 1.0;
}

/// Aggregates recorded doses into stacked time buckets and per-substance totals
/// over [window]. Shared between the home 30-day preview card and the full
/// statistics secondary page.
({
  DateTime rangeStart,
  DateTime rangeEnd,
  List<StatsTimeBucket> buckets,
  List<StatsSubstanceSummary> substances,
})
computeSubstanceUsageStats({
  required ValenceAppController ctrl,
  required VlLocale loc,
  required StatsTimeWindow window,
  required StatsMetricMode metric,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final allDrugs = ctrl.engine.allDrugs;

  final List<({DateTime start, DateTime end, String label})> slots = [];
  late final DateTime rangeStart;
  final rangeEnd = DateTime(today.year, today.month, today.day + 1);

  switch (window) {
    case StatsTimeWindow.d14:
    case StatsTimeWindow.d30:
      final days = window == StatsTimeWindow.d14 ? 14 : 30;
      rangeStart = DateTime(today.year, today.month, today.day - (days - 1));
      for (var i = 0; i < days; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month, rangeStart.day + i);
        final e = DateTime(s.year, s.month, s.day + 1);
        slots.add((start: s, end: e, label: '${s.month}/${s.day}'));
      }
    case StatsTimeWindow.w8:
    case StatsTimeWindow.w26:
      final weeks = window == StatsTimeWindow.w8 ? 8 : 26;
      final endMon = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - DateTime.monday),
      );
      rangeStart = DateTime(endMon.year, endMon.month, endMon.day - (weeks - 1) * 7);
      for (var i = 0; i < weeks; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month, rangeStart.day + i * 7);
        final e = DateTime(s.year, s.month, s.day + 7);
        slots.add((start: s, end: e, label: '${s.month}/${s.day}'));
      }
    case StatsTimeWindow.m12:
      rangeStart = DateTime(today.year, today.month - 11, 1);
      for (var i = 0; i < 12; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month + i, 1);
        final e = DateTime(s.year, s.month + 1, 1);
        final lbl = loc == VlLocale.en ? '${s.month}' : '${s.month}月';
        slots.add((start: s, end: e, label: lbl));
      }
  }

  final totalsByKey =
      <
        String,
        ({
          String drugId,
          String name,
          Color color,
          int count,
          double cd,
          double amount,
          String unit,
          bool uniformUnit,
        })
      >{};

  final bucketMaps = List.generate(slots.length, (_) => <String, double>{});

  for (final d in ctrl.engine.doses) {
    final dt = DateTime.fromMillisecondsSinceEpoch(
      (d.timestamp * 1000.0).round(),
    );
    if (dt.isBefore(rangeStart) || !dt.isBefore(rangeEnd)) continue;

    final matched = ctrl.engine.getDrug(d.drugId);
    final colorKey = resolveSubstanceColorKey(
      groupId: matched?.groupId,
      drugId: d.drugId,
      name: d.drugName,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = resolveDisplayDrugName(d.drugId, d.drugName, allDrugs, loc);
    final cd = computeCommonDoseEquivalent(d, matched);
    final val = metric == StatsMetricMode.count ? 1.0 : cd;

    final prev = totalsByKey[colorKey];
    if (prev == null) {
      totalsByKey[colorKey] = (
        drugId: d.drugId,
        name: name,
        color: color,
        count: 1,
        cd: cd,
        amount: d.displayAmount,
        unit: d.displayUnit,
        uniformUnit: true,
      );
    } else {
      final sameUnit = prev.uniformUnit && prev.unit == d.displayUnit;
      totalsByKey[colorKey] = (
        drugId: prev.drugId,
        name: prev.name,
        color: prev.color,
        count: prev.count + 1,
        cd: prev.cd + cd,
        amount: sameUnit ? prev.amount + d.displayAmount : prev.amount,
        unit: prev.unit,
        uniformUnit: sameUnit,
      );
    }

    for (var i = 0; i < slots.length; i++) {
      if (!dt.isBefore(slots[i].start) && dt.isBefore(slots[i].end)) {
        bucketMaps[i][colorKey] = (bucketMaps[i][colorKey] ?? 0.0) + val;
        break;
      }
    }
  }

  final substances = [
    for (final e in totalsByKey.entries)
      StatsSubstanceSummary(
        colorKey: e.key,
        drugId: e.value.drugId,
        name: e.value.name,
        color: e.value.color,
        count: e.value.count,
        commonDoses: e.value.cd,
        totalDisplayAmount: e.value.amount,
        displayUnit: e.value.unit,
        hasUniformUnit: e.value.uniformUnit,
      ),
  ]..sort((a, b) {
      final va = metric == StatsMetricMode.count ? a.count.toDouble() : a.commonDoses;
      final vb = metric == StatsMetricMode.count ? b.count.toDouble() : b.commonDoses;
      return vb.compareTo(va);
    });

  final rank = <String, int>{
    for (var i = 0; i < substances.length; i++) substances[i].colorKey: i,
  };
  final byKey = <String, StatsSubstanceSummary>{
    for (final s in substances) s.colorKey: s,
  };

  final buckets = <StatsTimeBucket>[];
  for (var i = 0; i < slots.length; i++) {
    final m = bucketMaps[i];
    final keys = m.keys.toList()
      ..sort((a, b) => (rank[a] ?? 999).compareTo(rank[b] ?? 999));
    buckets.add(
      StatsTimeBucket(
        start: slots[i].start,
        end: slots[i].end,
        label: slots[i].label,
        slices: [
          for (final k in keys)
            StatsBarSlice(
              colorKey: k,
              color: byKey[k]!.color,
              name: byKey[k]!.name,
              value: m[k]!,
            ),
        ],
      ),
    );
  }

  return (
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
    buckets: buckets,
    substances: substances,
  );
}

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

  String _title(VlLocale loc) => switch (loc) {
    VlLocale.en => 'My Statistics',
    VlLocale.zhTW => '我的統計資料',
    VlLocale.ja => '統計データ',
    VlLocale.zhCN => '我的统计资料',
  };

  String _metricLabel(StatsMetricMode m, VlLocale loc) => switch (loc) {
    VlLocale.en => m == StatsMetricMode.count ? 'Ingestions' : 'Doses (cd)',
    VlLocale.zhTW => m == StatsMetricMode.count ? '使用紀錄' : '劑量',
    VlLocale.ja => m == StatsMetricMode.count ? '使用回数' : '用量',
    VlLocale.zhCN => m == StatsMetricMode.count ? '使用记录' : '剂量',
  };

  String _windowLabel(StatsTimeWindow w, VlLocale loc) => switch (loc) {
    VlLocale.en => switch (w) {
      StatsTimeWindow.d14 => '14d',
      StatsTimeWindow.d30 => '30d',
      StatsTimeWindow.w8 => '8w',
      StatsTimeWindow.w26 => '26w',
      StatsTimeWindow.m12 => '12m',
    },
    VlLocale.zhTW => switch (w) {
      StatsTimeWindow.d14 => '14天',
      StatsTimeWindow.d30 => '30天',
      StatsTimeWindow.w8 => '8週',
      StatsTimeWindow.w26 => '26週',
      StatsTimeWindow.m12 => '12個月',
    },
    VlLocale.ja => switch (w) {
      StatsTimeWindow.d14 => '14日',
      StatsTimeWindow.d30 => '30日',
      StatsTimeWindow.w8 => '8週',
      StatsTimeWindow.w26 => '26週',
      StatsTimeWindow.m12 => '12ヶ月',
    },
    VlLocale.zhCN => switch (w) {
      StatsTimeWindow.d14 => '14天',
      StatsTimeWindow.d30 => '30天',
      StatsTimeWindow.w8 => '8周',
      StatsTimeWindow.w26 => '26周',
      StatsTimeWindow.m12 => '12个月',
    },
  };

  String _sinceLabel(VlLocale loc, DateTime start) {
    final metricText = _metricLabel(_metric, loc);
    return switch (loc) {
      VlLocale.en => '$metricText since ${start.year}-${start.month}-${start.day}',
      VlLocale.zhTW => '$metricText 自 ${start.year}年${start.month}月${start.day}日',
      VlLocale.ja => '$metricText ${start.year}年${start.month}月${start.day}日〜',
      VlLocale.zhCN => '$metricText 自 ${start.year}年${start.month}月${start.day}日',
    };
  }

  String _emptyTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'No records in this window',
    VlLocale.zhTW => '此時段尚無用藥紀錄',
    VlLocale.ja => 'この期間の記録がありません',
    VlLocale.zhCN => '此时段尚无用药记录',
  };

  String _formatRowValue(StatsSubstanceSummary s, VlLocale loc) {
    if (_metric == StatsMetricMode.count) {
      return switch (loc) {
        VlLocale.en => '${s.count}x',
        VlLocale.zhTW => '${s.count} 次',
        VlLocale.ja => '${s.count} 回',
        VlLocale.zhCN => '${s.count} 次',
      };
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
                                  painter: _StatsStackedBarPainter(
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
                    _StatsSubstanceRow(
                      summary: stats.substances[i],
                      valueText: _formatRowValue(stats.substances[i], loc),
                      ratio: maxSubVal > 0
                          ? ((_metric == StatsMetricMode.count
                                        ? stats.substances[i].count.toDouble()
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
        );
      },
    );
  }
}

class _StatsSubstanceRow extends StatefulWidget {
  const _StatsSubstanceRow({
    required this.summary,
    required this.valueText,
    required this.ratio,
    required this.onTap,
  });

  final StatsSubstanceSummary summary;
  final String valueText;
  final double ratio;
  final VoidCallback onTap;

  @override
  State<_StatsSubstanceRow> createState() => _StatsSubstanceRowState();
}

class _StatsSubstanceRowState extends State<_StatsSubstanceRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: AnimatedContainer(
        duration: VlMotion.fast,
        color: _hover
            ? Color.lerp(t.bgSurface, t.bgHover, 0.75)!
            : t.bgSurface,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: widget.summary.color.withValues(alpha: 0.16),
            highlightColor: widget.summary.color.withValues(alpha: 0.08),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onTap,
            child: Stack(
              children: [
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: widget.ratio,
                    child: ColoredBox(
                      color: widget.summary.color.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 4, color: widget.summary.color),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.summary.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: scale.fontMd,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.valueText,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: scale.fontSm,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              VlIcon(
                                'chevron-right',
                                size: 12,
                                color: t.textMuted,
                              ),
                            ],
                          ),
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
    );
  }
}

class _StatsStackedBarPainter extends CustomPainter {
  const _StatsStackedBarPainter({
    required this.tokens,
    required this.buckets,
    required this.hoveredIndex,
    required this.rightAxisW,
  });

  final VlThemeTokens tokens;
  final List<StatsTimeBucket> buckets;
  final int? hoveredIndex;
  final double rightAxisW;

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 8.0;
    const bottomPad = 22.0;
    final plotW = math.max(40.0, size.width - rightAxisW);
    final plotH = math.max(40.0, size.height - topPad - bottomPad);
    final baseY = topPad + plotH;

    var maxTotal = 0.0;
    for (final b in buckets) {
      if (b.total > maxTotal) maxTotal = b.total;
    }
    final yMax = maxTotal <= 0 ? 4.0 : _niceTop(maxTotal);

    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1.0;

    // 3 horizontal grid lines + right Y labels (0, mid, top)
    for (var i = 0; i <= 3; i++) {
      final frac = i / 3.0;
      final y = baseY - plotH * frac;
      canvas.drawLine(Offset(0, y), Offset(plotW, y), gridPaint);

      final v = yMax * frac;
      final txt = v >= 10 || (v - v.round()).abs() < 0.05
          ? '${v.round()}'
          : v.toStringAsFixed(1);
      final tp = TextPainter(
        text: TextSpan(
          text: txt,
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 10.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(plotW + 6, y - tp.height / 2));
    }

    if (buckets.isEmpty) return;

    final slotW = plotW / buckets.length;
    final barW = math.max(2.0, math.min(18.0, slotW * 0.64));

    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final cx = i * slotW + slotW * 0.5;
      if (hoveredIndex == i) {
        canvas.drawRect(
          Rect.fromLTWH(i * slotW, topPad, slotW, plotH),
          Paint()..color = tokens.bgHover.withValues(alpha: 0.4),
        );
      }

      if (b.slices.isNotEmpty) {
        var curY = baseY;
        for (final sl in b.slices) {
          final h = (sl.value / yMax) * plotH;
          if (h < 0.5) continue;
          final topY = math.max(topPad, curY - h);
          canvas.drawRect(
            Rect.fromLTRB(cx - barW / 2, topY, cx + barW / 2, curY),
            Paint()..color = sl.color,
          );
          curY = topY;
        }
      }
    }

    // X-axis labels (4-5 evenly spaced)
    final labelCount = math.min(5, buckets.length);
    for (var k = 0; k < labelCount; k++) {
      final idx = labelCount == 1
          ? 0
          : ((k / (labelCount - 1)) * (buckets.length - 1)).round();
      final cx = idx * slotW + slotW * 0.5;
      final tp = TextPainter(
        text: TextSpan(
          text: buckets[idx].label,
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 10.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (cx - tp.width / 2)
          .clamp(0.0, math.max(0.0, plotW - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(dx, baseY + 5));
    }
  }

  double _niceTop(double v) {
    if (v <= 3) return 3.0;
    final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final norm = v / mag;
    final step = norm <= 1.2
        ? 1.5
        : norm <= 2
        ? 2.0
        : norm <= 3
        ? 3.0
        : norm <= 5
        ? 5.0
        : norm <= 6
        ? 6.0
        : 10.0;
    return step * mag;
  }

  @override
  bool shouldRepaint(covariant _StatsStackedBarPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.buckets != buckets ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
