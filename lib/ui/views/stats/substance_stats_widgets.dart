import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'substance_stats_model.dart';

class StatsSubstanceRow extends StatefulWidget {
  const StatsSubstanceRow({
    super.key,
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
  State<StatsSubstanceRow> createState() => StatsSubstanceRowState();
}

class StatsSubstanceRowState extends State<StatsSubstanceRow> {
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

class StatsStackedBarPainter extends CustomPainter {
  const StatsStackedBarPainter({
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
  bool shouldRepaint(covariant StatsStackedBarPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.buckets != buckets ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
