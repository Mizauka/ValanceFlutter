import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

/// Shared interactive overview range scrubber bar used beneath PK and Effect
/// time-series charts.
class ChartOverviewScrubber extends StatefulWidget {
  const ChartOverviewScrubber({
    super.key,
    required this.tokens,
    required this.accent,
    required this.fullExtent,
    required this.viewRange,
    required this.previewTimes,
    required this.previewValues,
    this.yMax = 1.0,
    required this.onRangeChanged,
  });

  final VlThemeTokens tokens;
  final VlAccentColors accent;
  final (double, double) fullExtent;
  final (double, double) viewRange;
  final List<double> previewTimes;
  final List<double> previewValues;
  final double yMax;
  final ValueChanged<(double, double)> onRangeChanged;

  @override
  State<ChartOverviewScrubber> createState() => _ChartOverviewScrubberState();
}

enum _ScrubMode { none, pan, left, right }

class _ChartOverviewScrubberState extends State<ChartOverviewScrubber> {
  _ScrubMode _mode = _ScrubMode.none;
  double _startX = 0;
  (double, double) _startRange = (0, 1);

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final accent = widget.accent;
    final fullSpan = math.max(1.0, widget.fullExtent.$2 - widget.fullExtent.$1);
    final leftRatio = ((widget.viewRange.$1 - widget.fullExtent.$1) / fullSpan)
        .clamp(0.0, 1.0);
    final rightRatio = ((widget.viewRange.$2 - widget.fullExtent.$1) / fullSpan)
        .clamp(0.0, 1.0);

    return VlGestureIgnoreZone(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 280.0;
          final boxL = leftRatio * w;
          final boxR = math.max(boxL + 16.0, rightRatio * w).clamp(16.0, w);
          final boxW = boxR - boxL;

          void handleUpdate(double x) {
            if (_mode == _ScrubMode.none) return;
            final deltaH = ((x - _startX) / math.max(1.0, w)) * fullSpan;
            final sMin = _startRange.$1;
            final sMax = _startRange.$2;
            final fMin = widget.fullExtent.$1;
            final fMax = widget.fullExtent.$2;
            if (_mode == _ScrubMode.pan) {
              final widthH = sMax - sMin;
              final nextMin = (sMin + deltaH)
                  .clamp(fMin, math.max(fMin, fMax - widthH))
                  .toDouble();
              widget.onRangeChanged((nextMin, nextMin + widthH));
            } else if (_mode == _ScrubMode.left) {
              final nextMin = (sMin + deltaH)
                  .clamp(fMin, math.max(fMin, sMax - 2.0))
                  .toDouble();
              widget.onRangeChanged((nextMin, sMax));
            } else if (_mode == _ScrubMode.right) {
              final nextMax = (sMax + deltaH)
                  .clamp(math.min(fMax, sMin + 2.0), fMax)
                  .toDouble();
              widget.onRangeChanged((sMin, nextMax));
            }
          }

          return Container(
            height: 20,
            decoration: BoxDecoration(
              color: t.bgActivity,
              border: Border(
                top: BorderSide(color: t.dividerHairline),
                bottom: BorderSide(color: t.dividerHairline),
              ),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) {
                final lx = d.localPosition.dx;
                if ((lx - boxL).abs() <= 10) {
                  _mode = _ScrubMode.left;
                } else if ((lx - boxR).abs() <= 10) {
                  _mode = _ScrubMode.right;
                } else {
                  _mode = _ScrubMode.pan;
                }
                _startX = lx;
                _startRange = widget.viewRange;
                setState(() {});
              },
              onHorizontalDragUpdate: (d) => handleUpdate(d.localPosition.dx),
              onHorizontalDragEnd: (_) =>
                  setState(() => _mode = _ScrubMode.none),
              child: ClipRect(
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    CustomPaint(
                      size: Size(w, 20),
                      painter: _ChartScrubberPreviewPainter(
                        color: t.textMuted.withValues(alpha: 0.45),
                        fullExtent: widget.fullExtent,
                        times: widget.previewTimes,
                        values: widget.previewValues,
                        yMax: widget.yMax,
                      ),
                    ),
                    Positioned(
                      left: boxL,
                      width: boxW,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: accent.soft.withValues(
                            alpha: _mode != _ScrubMode.none ? 0.9 : 0.72,
                          ),
                          border: Border(
                            top: BorderSide(color: accent.base, width: 2),
                            bottom: BorderSide(color: accent.base, width: 2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(width: 8, color: accent.base),
                            Container(width: 8, color: accent.base),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChartScrubberPreviewPainter extends CustomPainter {
  const _ChartScrubberPreviewPainter({
    required this.color,
    required this.fullExtent,
    required this.times,
    required this.values,
    required this.yMax,
  });

  final Color color;
  final (double, double) fullExtent;
  final List<double> times;
  final List<double> values;
  final double yMax;

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.min(times.length, values.length);
    if (n < 2) return;
    final minH = fullExtent.$1;
    final maxH = fullExtent.$2;
    final span = math.max(1e-6, maxH - minH);

    var startIdx = 0;
    while (startIdx < n - 1 && times[startIdx + 1] < minH) {
      startIdx++;
    }
    var endIdx = n - 1;
    while (endIdx > startIdx && times[endIdx - 1] > maxH) {
      endIdx--;
    }
    if (endIdx <= startIdx) return;

    final sliceCount = endIdx - startIdx + 1;
    final stride = math.max(1, sliceCount ~/ 180);
    final denom = math.max(1e-9, yMax);
    final p = Path();
    var started = false;
    void addPoint(int idx) {
      final x = ((times[idx] - minH) / span) * size.width;
      final y =
          size.height -
          2 -
          (values[idx] / denom).clamp(0.0, 1.0) * (size.height - 4);
      if (!started) {
        p.moveTo(x, y);
        started = true;
      } else {
        p.lineTo(x, y);
      }
    }

    for (var i = startIdx; i <= endIdx; i += stride) {
      addPoint(i);
    }
    if ((endIdx - startIdx) % stride != 0) {
      addPoint(endIdx);
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChartScrubberPreviewPainter old) => true;
}
