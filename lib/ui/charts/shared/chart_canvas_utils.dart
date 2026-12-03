import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../services/platform_bridge.dart';
import '../chart_math.dart';

const String kChartFontFamily = 'Microsoft YaHei UI';
const List<String> kChartFontFallback = <String>[
  'PingFang SC',
  'Noto Sans SC',
  'Segoe UI',
  'Roboto',
];

TextStyle chartTextStyle(TextStyle style) => style.copyWith(
  fontFamily: style.fontFamily ?? kChartFontFamily,
  fontFamilyFallback: style.fontFamilyFallback ?? kChartFontFallback,
);

void drawChartText(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style, {
  bool alignRight = false,
  bool alignCenter = false,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: chartTextStyle(style)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final dx = alignRight
      ? pos.dx - tp.width
      : alignCenter
      ? pos.dx - tp.width / 2
      : pos.dx;
  tp.paint(canvas, Offset(dx, pos.dy));
}

void drawDashedLine(
  Canvas canvas,
  Offset a,
  Offset b,
  Paint paint, {
  double dash = 4,
  double gap = 3,
}) {
  final total = (b - a).distance;
  if (total <= 0) return;
  final dir = (b - a) / total;
  var dist = 0.0;
  while (dist < total) {
    final end = math.min(total, dist + dash);
    canvas.drawLine(a + dir * dist, a + dir * end, paint);
    dist += dash + gap;
  }
}

void drawDashedPath(
  Canvas canvas,
  Path path,
  Paint paint, {
  double dash = 5,
  double gap = 4,
}) {
  for (final metric in path.computeMetrics()) {
    var dist = 0.0;
    while (dist < metric.length) {
      final next = math.min(metric.length, dist + dash);
      canvas.drawPath(metric.extractPath(dist, next), paint);
      dist += dash + gap;
    }
  }
}

Path buildChartLinePath(
  List<double> timeH,
  List<double> values,
  List<int> indices,
  double Function(double) mapX,
  double Function(double) mapY,
) {
  final path = Path();
  for (var k = 0; k < indices.length; k++) {
    final idx = indices[k];
    final x = mapX(timeH[idx]);
    final y = mapY(values[idx]);
    if (k == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  return path;
}

void drawChartTimeAxisTicks({
  required Canvas canvas,
  required VlThemeTokens tokens,
  required (double, double) viewRange,
  required double padLeft,
  required double plotW,
  required double baseY,
  required bool isMobile,
  required String Function(int month) monthTick,
}) {
  final xTicks = buildTimeAxisTicks(
    viewRange.$1,
    viewRange.$2,
    padLeft,
    plotW,
    isMobile,
    monthTick,
  );
  final tickMarkPaint = Paint()
    ..color = tokens.dividerStrong
    ..strokeWidth = 1;
  for (final xt in xTicks) {
    canvas.drawLine(
      Offset(xt.x, baseY),
      Offset(xt.x, baseY + 4),
      tickMarkPaint,
    );
    drawChartText(
      canvas,
      xt.label,
      Offset(xt.x, baseY + 6),
      TextStyle(
        color: xt.isMajor ? tokens.textPrimary : tokens.textMuted,
        fontSize: 10.5,
        fontWeight: xt.isMajor ? FontWeight.w700 : FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      alignCenter: true,
    );
  }
}

void drawChartNowLine({
  required Canvas canvas,
  required double nowX,
  required double padTop,
  required double baseY,
  required Color color,
}) {
  drawDashedLine(
    canvas,
    Offset(nowX, padTop),
    Offset(nowX, baseY),
    Paint()
      ..color = color
      ..strokeWidth = 1.5,
    dash: 4,
    gap: 3,
  );
}

void drawChartNowPill({
  required Canvas canvas,
  required double nowX,
  required double padLeft,
  required double plotW,
  required double padTop,
  required String label,
  required Color fillColor,
  required Color textColor,
}) {
  final nx = nowX.clamp(padLeft + 24.0, padLeft + plotW - 24.0);
  final pillRect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset(nx, padTop - 10), width: 38, height: 17),
    const Radius.circular(8.5),
  );
  canvas.drawRRect(pillRect, Paint()..color = fillColor);
  drawChartText(
    canvas,
    label,
    Offset(nx, padTop - 16),
    TextStyle(color: textColor, fontSize: 9.5, fontWeight: FontWeight.w800),
    alignCenter: true,
  );
}

bool chartColorsEqual(List<Color>? a, List<Color> b) {
  if (a == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

double chartXToTimeH(
  double localX,
  double padLeft,
  double plotW,
  (double, double) viewRange,
) {
  final frac = ((localX - padLeft) / plotW).clamp(0.0, 1.0);
  return viewRange.$1 + frac * (viewRange.$2 - viewRange.$1);
}

(double, double) computeWheelZoomRange({
  required double deltaY,
  required double localX,
  required double padLeft,
  required double plotW,
  required (double, double) viewRange,
  required double maxSpanHours,
}) {
  final anchorH = chartXToTimeH(localX, padLeft, plotW, viewRange);
  final span = viewRange.$2 - viewRange.$1;
  final factor = deltaY > 0 ? 1.18 : 1.0 / 1.18;
  final nextSpan = (span * factor).clamp(2.0, maxSpanHours);
  final frac = (anchorH - viewRange.$1) / math.max(1e-6, span);
  final nextMin = anchorH - frac * nextSpan;
  return (nextMin, nextMin + nextSpan);
}

Future<void> saveOrCopyChartExport({
  required String filename,
  required String content,
  required VlToastController toast,
  required String successMessage,
}) async {
  final saved = await PlatformBridge.instance.saveTextFile(filename, content);
  if (!saved) {
    await Clipboard.setData(ClipboardData(text: content));
  }
  toast.show(successMessage, tone: VlToastTone.success);
}
