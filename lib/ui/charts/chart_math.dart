import 'dart:math' as math;
import 'package:valance_ui/valance_ui.dart';
import '../../i18n/i18n.dart';

class TimeTick {
  const TimeTick({
    required this.timeH,
    required this.x,
    required this.label,
    required this.isMajor,
  });

  final double timeH;
  final double x;
  final String label;
  final bool isMajor;
}

List<TimeTick> buildTimeAxisTicks(
  double minH,
  double maxH,
  double padLeft,
  double plotW,
  bool isMobile,
  String Function(int month) monthTickFormatter,
) {
  final spanH = math.max(0.5, maxH - minH);
  final targetCount = isMobile ? 4 : math.max(5, (plotW / 115).floor());
  final rawStep = spanH / targetCount;
  const niceSteps = [
    0.5,
    1.0,
    2.0,
    3.0,
    4.0,
    6.0,
    12.0,
    24.0,
    48.0,
    72.0,
    120.0,
    168.0,
    336.0,
    720.0,
  ];
  var stepH = (rawStep / 24.0).ceil() * 24.0;
  for (final s in niceSteps) {
    if (s >= rawStep) {
      stepH = s;
      break;
    }
  }

  final tzOffsetH = -DateTime.now().timeZoneOffset.inMinutes / 60.0;
  final localMin = minH - tzOffsetH;
  final firstLocal = (localMin / stepH).ceil() * stepH;
  final firstH = firstLocal + tzOffsetH;

  double mapX(double t) => padLeft + ((t - minH) / spanH) * plotW;
  final ticks = <TimeTick>[];
  var prevDay = -1;

  for (var t = firstH; t <= maxH + 1e-6; t += stepH) {
    final x = mapX(t);
    if (x < padLeft - 2 || x > padLeft + plotW + 2) continue;
    final dt = DateTime.fromMillisecondsSinceEpoch((t * 3600000.0).round());
    final dayKey = dt.year * 10000 + dt.month * 100 + dt.day;
    final isNewDay = dayKey != prevDay;
    prevDay = dayKey;

    final String label;
    if (stepH < 24) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      label = isNewDay ? '${dt.month}/${dt.day} $hh:$mm' : '$hh:$mm';
    } else if (dt.day == 1) {
      label = monthTickFormatter(dt.month);
    } else {
      label = '${dt.month}/${dt.day}';
    }
    ticks.add(
      TimeTick(
        timeH: t,
        x: x,
        label: label,
        isMajor: dt.day == 1,
      ),
    );
  }
  return ticks;
}

List<int> decimateVisibleIndices(
  List<double> timeH,
  List<double> values,
  double minH,
  double maxH,
  double plotW,
) {
  final margin = (maxH - minH) * 0.08;
  final lo = minH - margin;
  final hi = maxH + margin;

  var start = 0;
  while (start < timeH.length && timeH[start] < lo) {
    start++;
  }
  var end = start;
  while (end < timeH.length && timeH[end] <= hi) {
    end++;
  }
  if (end < timeH.length) end++;

  final count = end - start;
  if (count <= 0) return const [];

  final maxBuckets =
      math.max(180, math.min(420, (plotW * 0.85).ceil()));
  if (count <= maxBuckets * 2) {
    return List<int>.generate(count, (k) => start + k);
  }

  final out = <int>[start];
  final bucketSize = count / maxBuckets;
  for (var b = 0; b < maxBuckets; b++) {
    final bStart = start + (b * bucketSize).floor();
    final bEnd = math.min(end, start + ((b + 1) * bucketSize).floor());
    if (bStart >= bEnd) continue;
    var minIdx = bStart;
    var maxIdx = bStart;
    var minV = values[bStart];
    var maxV = minV;
    for (var i = bStart + 1; i < bEnd; i++) {
      final v = values[i];
      if (v < minV) {
        minV = v;
        minIdx = i;
      }
      if (v > maxV) {
        maxV = v;
        maxIdx = i;
      }
    }
    if (minIdx <= maxIdx) {
      if (out.last != minIdx) out.add(minIdx);
      if (maxIdx != minIdx) out.add(maxIdx);
    } else {
      if (out.last != maxIdx) out.add(maxIdx);
      out.add(minIdx);
    }
  }
  if (out.last != end - 1) out.add(end - 1);
  return out;
}

String formatDurationCompact(double hours, VlLocale locale) {
  if (!hours.isFinite || hours <= 0) return '';
  final dFmt = getTvpMessages(locale).effectChart.duration;
  final mins = (hours * 60.0).round();
  if (mins < 60) return dFmt.min(mins);
  final h = mins ~/ 60;
  final m = mins % 60;
  if (h >= 24) {
    final d = h ~/ 24;
    final remH = h % 24;
    return remH > 0 ? dFmt.dayHour(d, remH) : dFmt.day(d);
  }
  return m > 0 ? dFmt.hourMin(h, m) : dFmt.hour(h);
}

double niceCeil(double val) {
  if (!val.isFinite || val <= 0) return 100.0;
  final mag = math.pow(10.0, (math.log(val) / math.ln10).floor()).toDouble();
  final norm = val / mag;
  final step = norm <= 1.0
      ? 1.0
      : norm <= 1.2
          ? 1.2
          : norm <= 1.5
              ? 1.5
              : norm <= 2.0
                  ? 2.0
                  : norm <= 2.5
                      ? 2.5
                      : norm <= 3.0
                          ? 3.0
                          : norm <= 4.0
                              ? 4.0
                              : norm <= 5.0
                                  ? 5.0
                                  : norm <= 6.0
                                      ? 6.0
                                      : norm <= 8.0
                                          ? 8.0
                                          : 10.0;
  return step * mag;
}

double arrayMax(List<double> arr) {
  var max = 0.0;
  for (final v in arr) {
    if (v > max) max = v;
  }
  return max;
}

String fmtChartVal(double v) {
  if (v >= 1000) return v.toStringAsFixed(0);
  if (v >= 100) return v.toStringAsFixed(1);
  if (v >= 10) return v.toStringAsFixed(1);
  if (v >= 1) return v.toStringAsFixed(2);
  return v.toStringAsFixed(3);
}
