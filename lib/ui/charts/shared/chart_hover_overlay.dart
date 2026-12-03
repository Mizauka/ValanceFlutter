import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

class ChartHoverDot {
  const ChartHoverDot({required this.color, required this.y});

  final Color color;
  final double y;
}

/// Shared vertical hover crosshair + ringed series dots rendered above charts.
class ChartHoverCrosshairPainter extends CustomPainter {
  const ChartHoverCrosshairPainter({
    required this.tokens,
    required this.padTop,
    required this.baseY,
    required this.hoverX,
    required this.dots,
  });

  final VlThemeTokens tokens;
  final double padTop;
  final double baseY;
  final double hoverX;
  final List<ChartHoverDot> dots;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(hoverX, padTop),
      Offset(hoverX, baseY),
      Paint()
        ..color = tokens.textSecondary.withValues(alpha: 0.65)
        ..strokeWidth = 1,
    );
    for (final dot in dots) {
      canvas.drawCircle(Offset(hoverX, dot.y), 4.5, Paint()..color = dot.color);
      canvas.drawCircle(
        Offset(hoverX, dot.y),
        4.5,
        Paint()
          ..color = tokens.bgBase
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ChartHoverCrosshairPainter old) =>
      old.hoverX != hoverX ||
      old.padTop != padTop ||
      old.baseY != baseY ||
      old.tokens != tokens ||
      old.dots.length != dots.length;
}

/// Shared edge-clamped frosted floating tooltip card for time-series charts.
class ChartTooltipShell extends StatelessWidget {
  const ChartTooltipShell({
    super.key,
    required this.tokens,
    required this.hoverX,
    required this.chartWidth,
    required this.padLeft,
    required this.padTop,
    required this.isMobile,
    required this.timeLabel,
    required this.rows,
  });

  final VlThemeTokens tokens;
  final double hoverX;
  final double chartWidth;
  final double padLeft;
  final double padTop;
  final bool isMobile;
  final String timeLabel;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    const edgeMargin = 8.0;
    const cursorGap = 10.0;
    final minLeft = padLeft + 4.0;
    final availRight = chartWidth - (hoverX + cursorGap) - edgeMargin;
    final availLeft = (hoverX - cursorGap) - minLeft;
    final placeLeft = availLeft > availRight;
    final sideAvail = placeLeft ? availLeft : availRight;
    final totalAvail = math.max(108.0, chartWidth - minLeft - edgeMargin);
    final maxW = math.min(
      isMobile ? 196.0 : 224.0,
      math.min(totalAvail, math.max(128.0, sideAvail)),
    );
    final double? leftPos = placeLeft
        ? null
        : math.min(
            math.max(minLeft, hoverX + cursorGap),
            math.max(minLeft, chartWidth - maxW - edgeMargin),
          );
    final double? rightPos = placeLeft
        ? math.min(
            math.max(edgeMargin, chartWidth - hoverX + cursorGap),
            math.max(edgeMargin, chartWidth - minLeft - maxW),
          )
        : null;

    return Positioned(
      left: leftPos,
      right: rightPos,
      top: padTop + 4,
      child: IgnorePointer(
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxW),
              child: IntrinsicWidth(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgBase.withValues(alpha: 0.84),
                    border: Border.all(color: tokens.dividerStrong),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(bottom: 4),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: tokens.dividerHairline),
                          ),
                        ),
                        child: Text(
                          timeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      ...rows,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared 8px series color dot used in chart tooltip rows.
class ChartTooltipDot extends StatelessWidget {
  const ChartTooltipDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
