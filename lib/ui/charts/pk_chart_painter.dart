import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

class PkPreparedLabDot {
  const PkPreparedLabDot({
    required this.id,
    required this.timeH,
    required this.value,
  });

  final String id;
  final double timeH;
  final double value;
}

class PkPreparedSeries {
  const PkPreparedSeries({
    required this.key,
    required this.name,
    required this.displayName,
    this.zhName,
    required this.groupId,
    required this.color,
    required this.unit,
    required this.factor,
    required this.nativeUnit,
    required this.molecularWeight,
    required this.hasCalibration,
    required this.timeH,
    required this.raw,
    this.calibrated,
    this.ci68Low,
    this.ci68High,
    this.ci95Low,
    this.ci95High,
    required this.labs,
  });

  final String key;
  final String name;
  final String displayName;
  final String? zhName;
  final String groupId;
  final Color color;
  final String unit;
  final double factor;
  final String nativeUnit;
  final double molecularWeight;
  final bool hasCalibration;
  final List<double> timeH;
  final List<double> raw;
  final List<double>? calibrated;
  final List<double>? ci68Low;
  final List<double>? ci68High;
  final List<double>? ci95Low;
  final List<double>? ci95High;
  final List<PkPreparedLabDot> labs;
}

class PkHrtBandRect {
  const PkHrtBandRect({
    required this.label,
    required this.minVal,
    required this.maxVal,
    required this.fill,
  });

  final String label;
  final double minVal;
  final double maxVal;
  final Color fill;
}

class PkFeelingMarker {
  const PkFeelingMarker({
    required this.x,
    required this.timeH,
    required this.color,
    required this.spread,
  });

  final double x;
  final double timeH;
  final Color color;
  final double spread;
}

class PkChartPainter extends CustomPainter {
  const PkChartPainter({
    required this.tokens,
    required this.series,
    required this.yMax,
    required this.anchorUnit,
    required this.viewRange,
    required this.nowH,
    required this.nowLabel,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.isMobile,
    required this.monthTick,
    required this.hrtBands,
    required this.doseTicksX,
    this.feelingMarkers = const [],
  });

  final VlThemeTokens tokens;
  final List<PkPreparedSeries> series;
  final double yMax;
  final String anchorUnit;
  final (double, double) viewRange;
  final double nowH;
  final String nowLabel;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final bool isMobile;
  final String Function(int month) monthTick;
  final List<PkHrtBandRect> hrtBands;
  final List<double> doseTicksX;
  final List<PkFeelingMarker> feelingMarkers;

  @override
  void paint(Canvas canvas, Size size) {
    final plotW = math.max(120.0, size.width - padLeft - padRight);
    final plotH = math.max(110.0, size.height - padTop - padBottom);
    final baseY = padTop + plotH;

    double mapX(double th) {
      final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
      return padLeft + ((th - viewRange.$1) / span) * plotW;
    }

    double mapY(double v) {
      final r = (v / math.max(1e-9, yMax)).clamp(0.0, 1.08);
      return padTop + plotH * (1.0 - r);
    }

    if (anchorUnit.isNotEmpty) {
      vlDrawChartText(
        canvas,
        anchorUnit,
        Offset(padLeft - 8, 4),
        TextStyle(
          color: tokens.textMuted,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
        alignRight: true,
      );
    }

    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1;
    final baselinePaint = Paint()
      ..color = tokens.dividerStrong
      ..strokeWidth = 1.25;

    for (var i = 0; i <= 4; i++) {
      final val = (yMax / 4) * i;
      final y = mapY(val);
      canvas.drawLine(
        Offset(padLeft, y),
        Offset(padLeft + plotW, y),
        i == 0 ? baselinePaint : gridPaint,
      );
      final label = val == 0
          ? '0'
          : val >= 1000
          ? '${(val / 1000).toStringAsFixed(val % 1000 == 0 ? 0 : 1)}k'
          : val >= 10
          ? val.round().toString()
          : val >= 1
          ? val.toStringAsFixed(1)
          : val.toStringAsFixed(2);
      vlDrawChartText(
        canvas,
        label,
        Offset(padLeft - 8, y - 6),
        TextStyle(
          color: tokens.textMuted,
          fontSize: 10.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        alignRight: true,
      );
    }

    vlDrawChartTimeAxisTicks(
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

    for (final band in hrtBands) {
      final yTop = mapY(band.maxVal);
      final yBot = mapY(band.minVal);
      final topY = math.min(yTop, yBot);
      final h = (yBot - yTop).abs();
      if (h > 0) {
        canvas.drawRect(
          Rect.fromLTWH(padLeft, topY, plotW, h),
          Paint()..color = band.fill.withValues(alpha: 0.08),
        );
      }
      vlDrawDashedLine(
        canvas,
        Offset(padLeft, yTop),
        Offset(padLeft + plotW, yTop),
        Paint()
          ..color = band.fill.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
      vlDrawChartText(
        canvas,
        band.label,
        Offset(padLeft + plotW - 4, yTop + 2),
        TextStyle(
          color: band.fill.withValues(alpha: 0.85),
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
        alignRight: true,
      );
    }

    final doseTickPaint = Paint()
      ..color = tokens.primary.base.withValues(alpha: 0.75)
      ..strokeWidth = 2;
    for (final dx in doseTicksX) {
      canvas.drawLine(Offset(dx, baseY - 6), Offset(dx, baseY), doseTickPaint);
    }

    for (final s in series) {
      final primaryVals = s.calibrated ?? s.raw;
      final areaIndices = vlDecimateVisibleIndices(
        s.timeH,
        primaryVals,
        viewRange.$1,
        viewRange.$2,
        plotW,
      );
      if (areaIndices.isNotEmpty) {
        final areaPath = Path();
        final firstX = mapX(s.timeH[areaIndices.first]);
        areaPath.moveTo(firstX, baseY);
        var lastX = firstX;
        for (final i in areaIndices) {
          final px = mapX(s.timeH[i]);
          areaPath.lineTo(px, mapY(primaryVals[i]));
          lastX = px;
        }
        areaPath.lineTo(lastX, baseY);
        areaPath.close();
        canvas.drawPath(
          areaPath,
          Paint()..color = s.color.withValues(alpha: 0.08),
        );
      }

      if (s.ci95Low != null && s.ci95High != null) {
        _drawBand(
          canvas,
          s.timeH,
          s.ci95Low!,
          s.ci95High!,
          plotW,
          mapX,
          mapY,
          s.color.withValues(alpha: 0.12),
        );
      }
      if (s.ci68Low != null && s.ci68High != null) {
        _drawBand(
          canvas,
          s.timeH,
          s.ci68Low!,
          s.ci68High!,
          plotW,
          mapX,
          mapY,
          s.color.withValues(alpha: 0.22),
        );
      }

      final rawIndices = vlDecimateVisibleIndices(
        s.timeH,
        s.raw,
        viewRange.$1,
        viewRange.$2,
        plotW,
      );
      if (rawIndices.length >= 2) {
        final path = vlBuildChartLinePath(s.timeH, s.raw, rawIndices, mapX, mapY);
        if (s.hasCalibration) {
          vlDrawDashedPath(
            canvas,
            path,
            Paint()
              ..color = s.color.withValues(alpha: 0.58)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        } else {
          canvas.drawPath(
            path,
            Paint()
              ..color = s.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.35
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }

      if (s.calibrated != null) {
        final calIndices = vlDecimateVisibleIndices(
          s.timeH,
          s.calibrated!,
          viewRange.$1,
          viewRange.$2,
          plotW,
        );
        if (calIndices.length >= 2) {
          canvas.drawPath(
            vlBuildChartLinePath(s.timeH, s.calibrated!, calIndices, mapX, mapY),
            Paint()
              ..color = s.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }

      for (final lab in s.labs) {
        final center = Offset(mapX(lab.timeH), mapY(lab.value));
        canvas.drawCircle(center, 4.5, Paint()..color = tokens.bgBase);
        canvas.drawCircle(
          center,
          4.5,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
    }

    final inWindow = nowH >= viewRange.$1 && nowH <= viewRange.$2;
    if (inWindow) {
      vlDrawChartNowLine(
        canvas: canvas,
        nowX: mapX(nowH),
        padTop: padTop,
        baseY: baseY,
        color: tokens.secondary.base,
      );
    }

    // Subtle feeling timeline markers (diamond pins along top rail + soft guide)
    if (feelingMarkers.isNotEmpty) {
      final markerY = padTop + 10.0;
      for (final fm in feelingMarkers) {
        final linePaint = Paint()
          ..color = fm.color.withValues(alpha: 0.24)
          ..strokeWidth = 1.0;
        for (var y = markerY + 5.0; y < baseY; y += 6.0) {
          canvas.drawLine(
            Offset(fm.x, y),
            Offset(fm.x, math.min(y + 2.5, baseY)),
            linePaint,
          );
        }
        final haloR = 5.5 + fm.spread.clamp(0.0, 1.0) * 5.0;
        canvas.drawCircle(
          Offset(fm.x, markerY),
          haloR,
          Paint()..color = fm.color.withValues(alpha: 0.16),
        );
        final diamond = Path()
          ..moveTo(fm.x, markerY - 4.4)
          ..lineTo(fm.x + 4.4, markerY)
          ..lineTo(fm.x, markerY + 4.4)
          ..lineTo(fm.x - 4.4, markerY)
          ..close();
        canvas.drawPath(diamond, Paint()..color = fm.color);
        canvas.drawPath(
          diamond,
          Paint()
            ..color = tokens.bgSurface
            ..strokeWidth = 1.3
            ..style = PaintingStyle.stroke,
        );
      }
    }

    canvas.restore();

    if (inWindow) {
      vlDrawChartNowPill(
        canvas: canvas,
        nowX: mapX(nowH),
        padLeft: padLeft,
        plotW: plotW,
        padTop: padTop,
        label: nowLabel,
        fillColor: tokens.secondary.base,
        textColor: tokens.secondary.ink,
      );
    }
  }

  void _drawBand(
    Canvas canvas,
    List<double> timeH,
    List<double> low,
    List<double> high,
    double plotW,
    double Function(double) mapX,
    double Function(double) mapY,
    Color fill,
  ) {
    final indices = vlDecimateVisibleIndices(
      timeH,
      high,
      viewRange.$1,
      viewRange.$2,
      plotW,
    );
    if (indices.length < 2) return;
    final p = Path();
    for (var k = 0; k < indices.length; k++) {
      final idx = indices[k];
      final pt = Offset(mapX(timeH[idx]), mapY(high[idx]));
      if (k == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    for (var k = indices.length - 1; k >= 0; k--) {
      final idx = indices[k];
      p.lineTo(mapX(timeH[idx]), mapY(low[idx]));
    }
    p.close();
    canvas.drawPath(p, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(covariant PkChartPainter old) =>
      !identical(old.series, series) ||
      old.yMax != yMax ||
      old.anchorUnit != anchorUnit ||
      old.viewRange != viewRange ||
      (old.nowH - nowH).abs() > (1.0 / 60.0) ||
      old.nowLabel != nowLabel ||
      old.isMobile != isMobile ||
      old.tokens != tokens ||
      old.hrtBands.length != hrtBands.length ||
      old.doseTicksX.length != doseTicksX.length ||
      old.feelingMarkers.length != feelingMarkers.length ||
      !_hrtBandsEqual(old.hrtBands, hrtBands) ||
      !_doubleListEqual(old.doseTicksX, doseTicksX) ||
      !_feelingMarkersEqual(old.feelingMarkers, feelingMarkers);

  static bool _feelingMarkersEqual(
    List<PkFeelingMarker> a,
    List<PkFeelingMarker> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].x != b[i].x ||
          a[i].color != b[i].color ||
          a[i].spread != b[i].spread) {
        return false;
      }
    }
    return true;
  }

  static bool _hrtBandsEqual(List<PkHrtBandRect> a, List<PkHrtBandRect> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].minVal != b[i].minVal ||
          a[i].maxVal != b[i].maxVal ||
          a[i].label != b[i].label ||
          a[i].fill != b[i].fill) {
        return false;
      }
    }
    return true;
  }

  static bool _doubleListEqual(List<double> a, List<double> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
