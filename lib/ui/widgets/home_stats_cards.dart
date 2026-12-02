import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../views/substance_stats_view.dart';
import 'tolerance_timeline_chart.dart';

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

        final stats30 = computeSubstanceUsageStats(
          ctrl: ctrl,
          loc: loc,
          window: StatsTimeWindow.d30,
          metric: StatsMetricMode.commonDoses,
        );

        final usageCard = _MonthlyUsagePreviewCard(
          loc: loc,
          buckets: stats30.buckets,
          substances: stats30.substances,
          onTap: () => ctrl.workbench.openSubstanceStats(loc),
        );

        final tolCard = tolStates.isEmpty
            ? null
            : _TolerancePreviewCard(
                loc: loc,
                states: tolStates,
                windowStartH: tolStartH,
                windowEndH: tolEndH,
                nowH: nowH,
                onTap: () => ctrl.workbench.openToleranceDetail(loc),
              );

        if (tolCard == null) return usageCard;

        return LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 400.0;
            if (w >= 620.0) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: usageCard),
                    const SizedBox(width: 10),
                    Expanded(child: tolCard),
                  ],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                usageCard,
                const SizedBox(height: 10),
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

class _MonthlyUsagePreviewCard extends StatelessWidget {
  const _MonthlyUsagePreviewCard({
    required this.loc,
    required this.buckets,
    required this.substances,
    required this.onTap,
  });

  final VlLocale loc;
  final List<StatsTimeBucket> buckets;
  final List<StatsSubstanceSummary> substances;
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

    return _BorderlessPreviewShell(
      key: const ValueKey('home-monthly-usage-card'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _eyebrow(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              VlIcon('chevron-right', size: 12, color: t.textMuted),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontLg,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 88,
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
    required this.onTap,
  });

  final VlLocale loc;
  final List<SubstanceToleranceState> states;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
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

    return _BorderlessPreviewShell(
      key: const ValueKey('home-tolerance-card'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _eyebrow(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                _windowMeta(),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              VlIcon('chevron-right', size: 12, color: t.textMuted),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontLg,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          ToleranceTimelineChart(
            states: states,
            windowStartH: windowStartH,
            windowEndH: windowEndH,
            nowH: nowH,
            compact: true,
          ),
        ],
      ),
    );
  }
}
