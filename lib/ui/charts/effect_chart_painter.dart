import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import 'chart_math.dart';
import 'shared/chart_canvas_utils.dart';

class ColoredEffectSeries {
  const ColoredEffectSeries({required this.series, required this.color});

  final EffectSeries series;
  final Color color;
}

class EffectBandRect {
  const EffectBandRect({
    required this.label,
    required this.minVal,
    required this.maxVal,
    required this.fill,
    this.drawTopLine = true,
  });

  final String label;
  final double minVal;
  final double maxVal;
  final Color fill;
  final bool drawTopLine;

  @override
  bool operator ==(Object other) =>
      other is EffectBandRect &&
      other.label == label &&
      other.minVal == minVal &&
      other.maxVal == maxVal &&
      other.fill == fill &&
      other.drawTopLine == drawTopLine;

  @override
  int get hashCode => Object.hash(label, minVal, maxVal, fill, drawTopLine);
}

class EffectChartPainter extends CustomPainter {
  const EffectChartPainter({
    required this.tokens,
    required this.series,
    required this.therapeuticBands,
    required this.viewRange,
    required this.nowH,
    required this.nowLabel,
    required this.yAxisLabel,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.isMobile,
    required this.applyTolerance,
    required this.monthTick,
  });

  final VlThemeTokens tokens;
  final List<ColoredEffectSeries> series;
  final List<EffectBandRect> therapeuticBands;
  final (double, double) viewRange;
  final double nowH;
  final String nowLabel;
  final String yAxisLabel;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final bool isMobile;
  final bool applyTolerance;
  final String Function(int month) monthTick;

  @override
  void paint(Canvas canvas, Size size) {
    final plotW = math.max(120.0, size.width - padLeft - padRight);
    final plotH = math.max(96.0, size.height - padTop - padBottom);
    final baseY = padTop + plotH;

    double mapX(double th) {
      final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
      return padLeft + ((th - viewRange.$1) / span) * plotW;
    }

    double mapY(double intensity) =>
        padTop + plotH * (1.0 - intensity.clamp(0.0, 1.06));

    drawChartText(
      canvas,
      yAxisLabel,
      Offset(padLeft - 8, 4),
      TextStyle(
        color: tokens.textMuted,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
      ),
      alignRight: true,
    );

    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1;
    final baselinePaint = Paint()
      ..color = tokens.dividerStrong
      ..strokeWidth = 1.25;

    for (var i = 0; i <= 4; i++) {
      final val = 0.25 * i;
      final y = mapY(val);
      canvas.drawLine(
        Offset(padLeft, y),
        Offset(padLeft + plotW, y),
        i == 0 ? baselinePaint : gridPaint,
      );
      drawChartText(
        canvas,
        '${(val * 100).round()}%',
        Offset(padLeft - 8, y - 6),
        TextStyle(
          color: tokens.textMuted,
          fontSize: 10.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        alignRight: true,
      );
    }

    drawChartTimeAxisTicks(
      canvas: canvas,
      tokens: tokens,
      viewRange: viewRange,
      padLeft: padLeft,
      plotW: plotW,
      baseY: baseY,
      isMobile: isMobile,
      monthTick: monthTick,
    );

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop - 4, plotW, plotH + 8));

    for (final band in therapeuticBands) {
      final yTop = mapY(band.maxVal);
      final yBot = mapY(band.minVal);
      final topY = math.min(yTop, yBot);
      final h = (yBot - yTop).abs();
      if (h > 0 && band.label.isNotEmpty) {
        canvas.drawRect(
          Rect.fromLTWH(padLeft, topY, plotW, h),
          Paint()..color = band.fill.withValues(alpha: 0.08),
        );
      }
      if (band.drawTopLine) {
        drawDashedLine(
          canvas,
          Offset(padLeft, yTop),
          Offset(padLeft + plotW, yTop),
          Paint()
            ..color = band.fill.withValues(alpha: 0.5)
            ..strokeWidth = 1,
        );
      }
      if (h >= 12 && band.label.isNotEmpty) {
        drawChartText(
          canvas,
          band.label,
          Offset(padLeft + plotW - 4, topY + 2),
          TextStyle(
            color: band.fill.withValues(alpha: 0.88),
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
          alignRight: true,
        );
      }
    }

    final margin = (viewRange.$2 - viewRange.$1) * 0.15;
    for (final cs in series) {
      _paintSeries(canvas, cs, plotW, baseY, margin, mapX, mapY);
    }

    final inWindow = nowH >= viewRange.$1 && nowH <= viewRange.$2;
    if (inWindow) {
      drawChartNowLine(
        canvas: canvas,
        nowX: mapX(nowH),
        padTop: padTop,
        baseY: baseY,
        color: tokens.primary.base,
      );
    }

    canvas.restore();

    if (inWindow) {
      drawChartNowPill(
        canvas: canvas,
        nowX: mapX(nowH),
        padLeft: padLeft,
        plotW: plotW,
        padTop: padTop,
        label: nowLabel,
        fillColor: tokens.primary.base,
        textColor: tokens.primary.ink,
      );
    }
  }

  void _paintSeries(
    Canvas canvas,
    ColoredEffectSeries cs,
    double plotW,
    double baseY,
    double margin,
    double Function(double) mapX,
    double Function(double) mapY,
  ) {
    final s = cs.series;
    final rawVals = s.rawIntensity.isNotEmpty ? s.rawIntensity : s.intensity;
    final activeVals = applyTolerance ? s.intensity : rawVals;

    var hasAttenuation = false;
    if (applyTolerance && rawVals.length == s.intensity.length) {
      for (var i = 0; i < rawVals.length; i++) {
        if (rawVals[i] - s.intensity[i] > 0.025) {
          hasAttenuation = true;
          break;
        }
      }
    }

    final useLegacyBezier = !s.isPkCoupled && !hasAttenuation;
    final visibleDoses = s.doses
        .where(
          (d) => s.isPkCoupled
              ? (d.timeH >= viewRange.$1 - margin &&
                    d.timeH <= viewRange.$2 + margin)
              : (d.timeH + d.course.overH >= viewRange.$1 - margin &&
                    d.timeH <= viewRange.$2 + margin),
        )
        .toList();

    if (visibleDoses.length <= 60) {
      for (final d in visibleDoses) {
        if (useLegacyBezier) {
          final bezPath = _buildBezierPath(d, mapX, mapY);
          canvas.drawPath(
            Path.from(bezPath)..close(),
            Paint()..color = cs.color.withValues(alpha: 0.12),
          );
          if (s.doses.length > 1) {
            drawDashedPath(
              canvas,
              bezPath,
              Paint()
                ..color = cs.color.withValues(alpha: 0.48)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.25,
              dash: 3,
              gap: 3,
            );
          }
        }
        final center = Offset(mapX(d.timeH), mapY(0));
        final dotR = s.isMaintenance ? 3.0 : 4.0;
        canvas.drawCircle(center, dotR, Paint()..color = tokens.bgBase);
        canvas.drawCircle(
          center,
          dotR,
          Paint()
            ..color = cs.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.isMaintenance ? 1.6 : 2.0,
        );
      }
    }

    // Slow 14–28d clinical steady-state onset curve beneath live occupancy
    if (s.pdMode == PdMode.occupancy &&
        s.clinicalOnset.length == s.timeH.length) {
      final hasOnsetGap = List.generate(
        s.clinicalOnset.length,
        (i) => (activeVals[i] - s.clinicalOnset[i]).abs() > 0.05,
      ).any((v) => v);
      if (hasOnsetGap) {
        _drawDashedSeriesOverlay(
          canvas,
          s.timeH,
          s.clinicalOnset,
          plotW,
          mapX,
          mapY,
          color: cs.color.withValues(alpha: 0.44),
          strokeWidth: 1.35,
          dash: 3,
          gap: 4,
        );
      }
    }

    // Secondary NET occupancy dashed overlay for SNRIs/TCAs when >= 15%
    if (s.pdMode == PdMode.occupancy &&
        s.secondaryOccupancy.length == s.timeH.length &&
        s.secondaryOccupancy.any((v) => v >= 0.15)) {
      _drawDashedSeriesOverlay(
        canvas,
        s.timeH,
        s.secondaryOccupancy,
        plotW,
        mapX,
        mapY,
        color: const Color(0xFF0284C7).withValues(alpha: 0.78),
        strokeWidth: 1.5,
        dash: 5,
        gap: 3,
      );
    }

    // Faint dashed naive baseline curve above when tolerance shifts EC50
    if (hasAttenuation) {
      _drawDashedSeriesOverlay(
        canvas,
        s.timeH,
        rawVals,
        plotW,
        mapX,
        mapY,
        color: cs.color.withValues(alpha: 0.42),
        strokeWidth: 1.4,
        dash: 4,
        gap: 4,
      );
    }

    if (useLegacyBezier && s.doses.length == 1 && visibleDoses.length == 1) {
      canvas.drawPath(
        _buildBezierPath(s.doses.first, mapX, mapY),
        Paint()
          ..color = cs.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }

    final indices = decimateVisibleIndices(
      s.timeH,
      activeVals,
      viewRange.$1,
      viewRange.$2,
      plotW,
    );
    if (indices.length < 2) return;

    final combPath = buildChartLinePath(s.timeH, activeVals, indices, mapX, mapY);
    if (hasAttenuation || s.isPkCoupled) {
      final areaPath = Path()
        ..moveTo(mapX(s.timeH[indices.first]), baseY);
      for (final idx in indices) {
        areaPath.lineTo(mapX(s.timeH[idx]), mapY(activeVals[idx]));
      }
      areaPath
        ..lineTo(mapX(s.timeH[indices.last]), baseY)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()..color = cs.color.withValues(alpha: 0.14),
      );
    }
    canvas.drawPath(
      combPath,
      Paint()
        ..color = cs.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawDashedSeriesOverlay(
    Canvas canvas,
    List<double> timeH,
    List<double> values,
    double plotW,
    double Function(double) mapX,
    double Function(double) mapY, {
    required Color color,
    required double strokeWidth,
    required double dash,
    required double gap,
  }) {
    final indices = decimateVisibleIndices(
      timeH,
      values,
      viewRange.$1,
      viewRange.$2,
      plotW,
    );
    if (indices.length < 2) return;
    drawDashedPath(
      canvas,
      buildChartLinePath(timeH, values, indices, mapX, mapY),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
      dash: dash,
      gap: gap,
    );
  }

  Path _buildBezierPath(
    EffectDoseEvent d,
    double Function(double) mapX,
    double Function(double) mapY,
  ) {
    final seg = getEffectCurveSegments(d.timeH, d.course);
    return Path()
      ..moveTo(mapX(seg.t0), mapY(0))
      ..lineTo(mapX(seg.tOnset), mapY(0.01))
      ..cubicTo(
        mapX(seg.tComeupC1.$1),
        mapY(seg.tComeupC1.$2),
        mapX(seg.tComeupC2.$1),
        mapY(seg.tComeupC2.$2),
        mapX(seg.tPeakStart),
        mapY(seg.ceiling),
      )
      ..lineTo(mapX(seg.tPeakEnd), mapY(seg.ceiling))
      ..cubicTo(
        mapX(seg.tOffsetC1.$1),
        mapY(seg.tOffsetC1.$2),
        mapX(seg.tOffsetC2.$1),
        mapY(seg.tOffsetC2.$2),
        mapX(seg.tOver),
        mapY(0),
      );
  }

  @override
  bool shouldRepaint(covariant EffectChartPainter old) =>
      !_seriesColorsEqual(old.series, series) ||
      !_bandsEqual(old.therapeuticBands, therapeuticBands) ||
      old.viewRange != viewRange ||
      (old.nowH - nowH).abs() > (1.0 / 60.0) ||
      old.nowLabel != nowLabel ||
      old.yAxisLabel != yAxisLabel ||
      old.isMobile != isMobile ||
      old.applyTolerance != applyTolerance ||
      old.tokens != tokens;

  static bool _bandsEqual(List<EffectBandRect> a, List<EffectBandRect> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _seriesColorsEqual(
    List<ColoredEffectSeries> a,
    List<ColoredEffectSeries> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i].series, b[i].series) || a[i].color != b[i].color) {
        return false;
      }
    }
    return true;
  }
}
