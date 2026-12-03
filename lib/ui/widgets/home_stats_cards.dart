import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../views/substance_stats_view.dart';
import 'tolerance_timeline_chart.dart';

/// Returns whether there are active or recent tolerance entries to display on
/// the home tolerance preview card.
bool hasActiveHomeTolerance(ValenceAppController ctrl) {
  final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
  final tolStartH = nowH - 60.0 * 24.0;
  final tolEndH = nowH + 7.0 * 24.0;
  return ctrl.engine.toleranceStates.any(
    (s) =>
        s.segments.any(
          (seg) => seg.endH >= tolStartH && seg.startH <= tolEndH,
        ) ||
        s.isActive,
  );
}

/// Standalone 30-day substance usage preview card for modular dashboard grids.
class HomeMonthlyUsageCard extends StatelessWidget {
  const HomeMonthlyUsageCard({super.key, this.showEyebrow = true});

  final bool showEyebrow;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final stats30 = computeSubstanceUsageStats(
          ctrl: ctrl,
          loc: loc,
          window: StatsTimeWindow.d30,
          metric: StatsMetricMode.commonDoses,
        );
        return _MonthlyUsagePreviewCard(
          loc: loc,
          buckets: stats30.buckets,
          substances: stats30.substances,
          showEyebrow: showEyebrow,
          onTap: () => ctrl.workbench.openSubstanceStats(loc),
        );
      },
    );
  }
}

/// Standalone 2-month tolerance preview card for modular dashboard grids.
class HomeTolerancePreviewCard extends StatelessWidget {
  const HomeTolerancePreviewCard({super.key, this.showEyebrow = true});

  final bool showEyebrow;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final tolStartH = nowH - 60.0 * 24.0;
        final tolEndH = nowH + 7.0 * 24.0;
        final tolStates = [
          for (final s in ctrl.engine.toleranceStates)
            if (s.segments.any(
                  (seg) => seg.endH >= tolStartH && seg.startH <= tolEndH,
                ) ||
                s.isActive)
              s,
        ];
        if (tolStates.isEmpty) return const SizedBox.shrink();
        return _TolerancePreviewCard(
          loc: loc,
          states: tolStates,
          windowStartH: tolStartH,
          windowEndH: tolEndH,
          nowH: nowH,
          showEyebrow: showEyebrow,
          onTap: () => ctrl.workbench.openToleranceDetail(loc),
        );
      },
    );
  }
}

/// Borderless Journal-inspired home-page statistics preview cards:
/// 1. Last 30 days stacked substance usage bar chart (pure preview; tapping
///    the whole card opens [SubstanceStatsView] as a level-2 push page / tab).
/// 2. Current Tolerance preview chart over the past 2 months (tapping the
///    whole card opens [ToleranceDetailView] as a level-2 push page / tab).
class HomeStatsCards extends StatelessWidget {
  const HomeStatsCards({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final hasTol = hasActiveHomeTolerance(ctrl);
        const usageCard = HomeMonthlyUsageCard();
        if (!hasTol) return usageCard;
        const tolCard = HomeTolerancePreviewCard();

        return LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 400.0;
            if (w >= 620.0) {
              return const IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: usageCard),
                    SizedBox(width: 10),
                    Expanded(child: tolCard),
                  ],
                ),
              );
            }
            return const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                usageCard,
                SizedBox(height: 10),
                tolCard,
              ],
            );
          },
        );
      },
    );
  }
}

class _BorderlessPreviewShell extends StatefulWidget {
  const _BorderlessPreviewShell({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_BorderlessPreviewShell> createState() =>
      _BorderlessPreviewShellState();
}

class _BorderlessPreviewShellState extends State<_BorderlessPreviewShell> {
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
        curve: VlMotion.standard,
        color: _hover
            ? Color.lerp(t.bgSurface, t.bgHover, 0.75)!
            : t.bgSurface,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: t.primary.base.withValues(alpha: 0.14),
            highlightColor: t.primary.base.withValues(alpha: 0.06),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onTap,
            child: Padding(
              padding: EdgeInsets.all(scale.panePad),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

const double _kHomePreviewChartHeight = 88.0;

class _MonthlyUsagePreviewCard extends StatelessWidget {
  const _MonthlyUsagePreviewCard({
    required this.loc,
    required this.buckets,
    required this.substances,
    required this.showEyebrow,
    required this.onTap,
  });

  final VlLocale loc;
  final List<StatsTimeBucket> buckets;
  final List<StatsSubstanceSummary> substances;
  final bool showEyebrow;
  final VoidCallback onTap;

  String _eyebrow() => switch (loc) {
    VlLocale.en => 'Substance Usage · Past 30 Days',
    VlLocale.zhTW => '物質使用分佈 · 近 30 天',
    VlLocale.ja => '物質使用グラフ · 過去 30 日',
    VlLocale.zhCN => '物质使用分布 · 近 30 天',
  };

  String _emptyTitle() => switch (loc) {
    VlLocale.en => 'No recent doses',
    VlLocale.zhTW => '近一個月暫無記錄',
    VlLocale.ja => '直近1ヶ月の記録なし',
    VlLocale.zhCN => '近一个月暂无记录',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final headline = substances.isNotEmpty
        ? substances.first.name
        : _emptyTitle();

    final eyebrowStyle = TextStyle(
      color: t.textMuted,
      fontSize: scale.fontXs,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
    final headlineStyle = TextStyle(
      color: t.textPrimary,
      fontSize: scale.fontLg,
      fontWeight: FontWeight.w800,
      height: 1.25,
    );

    return _BorderlessPreviewShell(
      key: const ValueKey('home-monthly-usage-card'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showEyebrow) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _eyebrow(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: eyebrowStyle,
                    strutStyle: StrutStyle.fromTextStyle(
                      eyebrowStyle,
                      forceStrutHeight: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 3),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headlineStyle,
                  strutStyle: StrutStyle.fromTextStyle(
                    headlineStyle,
                    forceStrutHeight: true,
                  ),
                ),
              ),
              if (!showEyebrow) ...[
                const SizedBox(width: 6),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: _kHomePreviewChartHeight,
            child: CustomPaint(
              painter: _DecorativeMonthlyBarPainter(
                tokens: t,
                buckets: buckets,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecorativeMonthlyBarPainter extends CustomPainter {
  const _DecorativeMonthlyBarPainter({
    required this.tokens,
    required this.buckets,
  });

  final VlThemeTokens tokens;
  final List<StatsTimeBucket> buckets;

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;
    final n = buckets.length;
    final slotW = size.width / n;
    final barW = math.max(2.5, math.min(11.0, slotW * 0.66));
    const topPad = 4.0;
    const baseLineH = 2.0;
    final plotH = math.max(12.0, size.height - topPad - baseLineH);
    final baseY = size.height - baseLineH;

    var maxTotal = 0.0;
    for (final b in buckets) {
      if (b.total > maxTotal) maxTotal = b.total;
    }

    // Subtle baseline ticks for empty days so the 30-day rhythm reads effortlessly
    final tickPaint = Paint()..color = tokens.dividerHairline;
    for (var i = 0; i < n; i++) {
      final b = buckets[i];
      final cx = i * slotW + slotW * 0.5;
      if (b.slices.isEmpty || maxTotal <= 0) {
        canvas.drawRect(
          Rect.fromLTWH(cx - barW / 2, baseY - 2, barW, 2),
          tickPaint,
        );
        continue;
      }

      var curY = baseY;
      for (final sl in b.slices) {
        final h = math.max(3.0, (sl.value / maxTotal) * plotH);
        final topY = math.max(topPad, curY - h);
        canvas.drawRect(
          Rect.fromLTRB(cx - barW / 2, topY, cx + barW / 2, curY),
          Paint()..color = sl.color,
        );
        curY = topY;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DecorativeMonthlyBarPainter oldDelegate) =>
      oldDelegate.tokens != tokens || oldDelegate.buckets != buckets;
}

class _TolerancePreviewCard extends StatelessWidget {
  const _TolerancePreviewCard({
    required this.loc,
    required this.states,
    required this.windowStartH,
    required this.windowEndH,
    required this.nowH,
    required this.showEyebrow,
    required this.onTap,
  });

  final VlLocale loc;
  final List<SubstanceToleranceState> states;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
  final bool showEyebrow;
  final VoidCallback onTap;

  String _eyebrow() => switch (loc) {
    VlLocale.en => 'Current Tolerance',
    VlLocale.zhTW => '目前耐受性',
    VlLocale.ja => '現在の耐性',
    VlLocale.zhCN => '目前耐受性',
  };

  String _windowMeta() => switch (loc) {
    VlLocale.en => 'Past 2 months',
    VlLocale.zhTW => '過去 2 個月',
    VlLocale.ja => '過去 2 ヶ月',
    VlLocale.zhCN => '过去 2 个月',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final top = states.first;
    final headline = getDrugPrimaryNameFromParts(
      drugId: top.drugId,
      name: top.name,
      zhName: top.zhName,
      locale: loc,
    );

    final eyebrowStyle = TextStyle(
      color: t.textMuted,
      fontSize: scale.fontXs,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
    final headlineStyle = TextStyle(
      color: t.textPrimary,
      fontSize: scale.fontLg,
      fontWeight: FontWeight.w800,
      height: 1.25,
    );

    return _BorderlessPreviewShell(
      key: const ValueKey('home-tolerance-card'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showEyebrow) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_eyebrow()} · ${_windowMeta()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: eyebrowStyle,
                    strutStyle: StrutStyle.fromTextStyle(
                      eyebrowStyle,
                      forceStrutHeight: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 3),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headlineStyle,
                  strutStyle: StrutStyle.fromTextStyle(
                    headlineStyle,
                    forceStrutHeight: true,
                  ),
                ),
              ),
              if (!showEyebrow) ...[
                const SizedBox(width: 6),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ],
          ),
          const SizedBox(height: 10),
          ToleranceTimelineChart(
            states: states,
            windowStartH: windowStartH,
            windowEndH: windowEndH,
            nowH: nowH,
            compact: true,
            compactHeight: _kHomePreviewChartHeight,
          ),
        ],
      ),
    );
  }
}
