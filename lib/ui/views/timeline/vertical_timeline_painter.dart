import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'vertical_timeline_model.dart';

/// Anchor metadata used by [VerticalTimelinePainter] to draw dots on the left
/// time rail and graceful cubic Bézier leader threads to right-hand cards.
class TimelineLeaderLink {
  const TimelineLeaderLink({
    required this.trueAnchorY,
    required this.cardAttachY,
    required this.colors,
    required this.timeLabel,
    this.showTimeLabel = true,
  });

  final double trueAnchorY;
  final double cardAttachY;
  final List<Color> colors;
  final String timeLabel;
  final bool showTimeLabel;
}

/// Paints the Piru-inspired vertical PK/PD curve rail, time ticks, `• Now`
/// hairline, lab markers, cubic Bézier leader threads, and optional scrub rule.
class VerticalTimelinePainter extends CustomPainter {
  const VerticalTimelinePainter({
    required this.tokens,
    required this.tracks,
    required this.links,
    required this.topEpochH,
    required this.bottomEpochH,
    required this.nowH,
    required this.pxPerHour,
    required this.topPad,
    required this.railWidth,
    required this.cardLeftX,
    required this.nowLabel,
    required this.yesterdayLabel,
    this.scrubEpochH,
    this.labDots = const [],
  });

  final VlThemeTokens tokens;
  final List<VerticalCurveTrack> tracks;
  final List<TimelineLeaderLink> links;
  final double topEpochH;
  final double bottomEpochH;
  final double nowH;
  final double pxPerHour;
  final double topPad;
  final double railWidth;
  final double cardLeftX;
  final String nowLabel;
  final String yesterdayLabel;
  final double? scrubEpochH;
  final List<({double epochH, Color color})> labDots;

  double yForEpochH(double epochH) => topPad + (topEpochH - epochH) * pxPerHour;

  @override
  void paint(Canvas canvas, Size size) {
    final usableRailW = (railWidth - 10.0).clamp(40.0, size.width * 0.4);
    final nowY = yForEpochH(nowH);

    // 1. Subtle rail backdrop tint so the vertical curve lane is effortlessly legible
    canvas.drawRect(
      Rect.fromLTWH(0, 0, railWidth, size.height),
      Paint()..color = tokens.bgSurface.withValues(alpha: 0.35),
    );
    canvas.drawLine(
      Offset(railWidth, 0),
      Offset(railWidth, size.height),
      Paint()
        ..color = tokens.dividerHairline.withValues(alpha: 0.55)
        ..strokeWidth = 1.0,
    );

    // 2. Reference therapeutic / target band or 85% caution vertical line in rail
    _paintReferenceBands(canvas, size, usableRailW);

    // 3. Horizontal hour / day gridlines + time pills
    _paintTimeGridAndLabels(canvas, size, nowY);

    // 4. Vertical smooth filled curves on the left rail
    for (final track in tracks) {
      _paintTrack(canvas, size, track, usableRailW);
    }

    // 5. Lab calibration points on the left rail
    for (final lab in labDots) {
      final ly = yForEpochH(lab.epochH);
      if (ly < 0 || ly > size.height) continue;
      canvas.drawCircle(
        Offset(10, ly),
        4.0,
        Paint()..color = tokens.bgBase,
      );
      canvas.drawCircle(
        Offset(10, ly),
        3.2,
        Paint()
          ..color = lab.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // 6. Cubic Bézier leader threads from left rail anchor dots to right cards
    _paintLeaderLinks(canvas, size);

    // 7. Crisp `• Now` marker line + active dots on curves + Now pill
    if (nowY >= 0 && nowY <= size.height) {
      final nowColor = tokens.primary.base;
      canvas.drawLine(
        Offset(0, nowY),
        Offset(size.width, nowY),
        Paint()
          ..color = nowColor.withValues(alpha: 0.55)
          ..strokeWidth = 1.5,
      );
      for (final track in tracks) {
        final cx = 2.0 + track.currentNorm * usableRailW;
        if (track.currentNorm <= 0.005) continue;
        canvas.drawCircle(
          Offset(cx, nowY),
          4.2,
          Paint()..color = tokens.bgBase,
        );
        canvas.drawCircle(
          Offset(cx, nowY),
          2.8,
          Paint()..color = track.color,
        );
      }
      _paintPillLabel(
        canvas,
        text: '• $nowLabel',
        left: 6,
        centerY: nowY,
        bg: tokens.primary.soft,
        border: nowColor.withValues(alpha: 0.45),
        fg: tokens.primary.text,
        bold: true,
      );
    }

    // 8. Interactive scrub crosshair when dragging on left curve rail
    if (scrubEpochH != null) {
      final sy = yForEpochH(scrubEpochH!);
      if (sy >= 0 && sy <= size.height) {
        final scrubColor = tokens.secondary.base;
        canvas.drawLine(
          Offset(0, sy),
          Offset(size.width, sy),
          Paint()
            ..color = scrubColor.withValues(alpha: 0.78)
            ..strokeWidth = 1.5,
        );
        for (final track in tracks) {
          final norm = track.normAt(scrubEpochH!);
          if (norm <= 0.005) continue;
          final sx = 2.0 + norm * usableRailW;
          canvas.drawCircle(
            Offset(sx, sy),
            4.5,
            Paint()..color = tokens.bgBase,
          );
          canvas.drawCircle(
            Offset(sx, sy),
            3.0,
            Paint()..color = track.color,
          );
        }
      }
    }
  }

  void _paintReferenceBands(Canvas canvas, Size size, double usableRailW) {
    // Draw first track's therapeutic/target band if present
    for (final track in tracks) {
      if (track.bandMinNorm != null && track.bandMaxNorm != null) {
        final x1 = 2.0 + track.bandMinNorm! * usableRailW;
        final x2 = 2.0 + track.bandMaxNorm! * usableRailW;
        canvas.drawRect(
          Rect.fromLTRB(x1, 0, x2, size.height),
          Paint()..color = tokens.secondary.base.withValues(alpha: 0.08),
        );
        break;
      }
    }
    // Draw 85% high-risk vertical dashed line when any track specifies caution
    for (final track in tracks) {
      final c = track.cautionLineNorm;
      if (c != null) {
        final cx = 2.0 + c * usableRailW;
        final paint = Paint()
          ..color = tokens.danger.base.withValues(alpha: 0.35)
          ..strokeWidth = 1.0;
        for (var y = 0.0; y < size.height; y += 8.0) {
          canvas.drawLine(
            Offset(cx, y),
            Offset(cx, math.min(y + 4.0, size.height)),
            paint,
          );
        }
        break;
      }
    }
  }

  void _paintTrack(
    Canvas canvas,
    Size size,
    VerticalCurveTrack track,
    double usableRailW,
  ) {
    final pts = track.points;
    if (pts.length < 2) return;

    // Sample points cleanly (downsampling dense points to ~2.5px vertical step)
    final path = Path();
    final fillPath = Path();
    var started = false;
    var firstY = 0.0;
    var lastY = 0.0;
    var lastSampledY = double.infinity;

    // Iterate newest -> oldest so Y increases monotonically downward
    for (var i = pts.length - 1; i >= 0; i--) {
      final p = pts[i];
      final y = yForEpochH(p.epochH);
      if (y < -40 || y > size.height + 40) continue;
      if (started && (y - lastSampledY).abs() < 2.2 && i > 0) {
        continue;
      }
      final x = 2.0 + p.normValue * usableRailW;
      if (!started) {
        path.moveTo(x, y);
        fillPath.moveTo(0, y);
        fillPath.lineTo(x, y);
        firstY = y;
        started = true;
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
      lastY = y;
      lastSampledY = y;
    }

    if (!started || (lastY - firstY).abs() < 1.0) return;

    fillPath.lineTo(0, lastY);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          track.color.withValues(alpha: 0.24),
          track.color.withValues(alpha: 0.06),
        ],
      ).createShader(Rect.fromLTWH(0, firstY, usableRailW + 4, lastY - firstY))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = track.color.withValues(alpha: 0.88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  void _paintTimeGridAndLabels(Canvas canvas, Size size, double nowY) {
    final gridPaint = Paint()
      ..color = tokens.dividerHairline.withValues(alpha: 0.42)
      ..strokeWidth = 1.0;

    final int stepHours;
    if (pxPerHour >= 42.0) {
      stepHours = 1;
    } else if (pxPerHour >= 22.0) {
      stepHours = 3;
    } else if (pxPerHour >= 12.0) {
      stepHours = 6;
    } else if (pxPerHour >= 6.0) {
      stepHours = 24;
    } else {
      stepHours = 72;
    }

    final topDt = DateTime.fromMillisecondsSinceEpoch(
      (topEpochH * 3600000).round(),
    );
    final nowDt = DateTime.fromMillisecondsSinceEpoch(
      (nowH * 3600000).round(),
    );
    final todayDate = DateTime(nowDt.year, nowDt.month, nowDt.day);
    final yesterdayDate = todayDate.subtract(const Duration(days: 1));

    // Align first tick to a clean local hour or midnight boundary
    DateTime cursor;
    if (stepHours >= 24) {
      cursor = DateTime(topDt.year, topDt.month, topDt.day);
    } else {
      final alignedHour = (topDt.hour ~/ stepHours) * stepHours;
      cursor = DateTime(topDt.year, topDt.month, topDt.day, alignedHour);
    }

    final labelOccupiedYs = <double>[nowY];
    var guard = 0;
    while (guard++ < 400) {
      final epochH = cursor.millisecondsSinceEpoch / 3600000.0;
      if (epochH < bottomEpochH - stepHours) break;
      final y = yForEpochH(epochH);
      if (y >= 8.0 && y <= size.height - 12.0) {
        final isMidnight = cursor.hour == 0 && cursor.minute == 0;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          isMidnight
              ? (Paint()
                  ..color = tokens.dividerStrong.withValues(alpha: 0.45)
                  ..strokeWidth = 1.0)
              : gridPaint,
        );

        final tooClose = labelOccupiedYs.any((oy) => (oy - y).abs() < 24.0);
        if (!tooClose) {
          final cDate = DateTime(cursor.year, cursor.month, cursor.day);
          String label;
          if (stepHours >= 24 || isMidnight) {
            if (cDate == yesterdayDate && stepHours < 24) {
              label = yesterdayLabel;
            } else {
              label = '${cursor.month}/${cursor.day}';
            }
          } else {
            label = _formatHourTick(cursor.hour);
          }
          _paintPillLabel(
            canvas,
            text: label,
            left: 6,
            centerY: y,
            bg: tokens.bgBase.withValues(alpha: 0.88),
            border: tokens.dividerHairline,
            fg: isMidnight ? tokens.textSecondary : tokens.textMuted,
            bold: isMidnight,
          );
          labelOccupiedYs.add(y);
        }
      }
      cursor = cursor.subtract(Duration(hours: stepHours));
    }
  }

  void _paintLeaderLinks(Canvas canvas, Size size) {
    final anchorX = 11.0;
    for (final link in links) {
      if (link.trueAnchorY < -20 || link.trueAnchorY > size.height + 20) {
        continue;
      }
      final leadColor = link.colors.isNotEmpty
          ? link.colors.first
          : tokens.primary.base;

      // Draw soft cubic Bézier thread from anchor dot to card left attachment
      final start = Offset(anchorX + 6, link.trueAnchorY);
      final end = Offset(cardLeftX, link.cardAttachY);
      final ctrlSpan = (end.dx - start.dx) * 0.52;
      final curvePath = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          start.dx + ctrlSpan,
          start.dy,
          end.dx - ctrlSpan,
          end.dy,
          end.dx,
          end.dy,
        );
      canvas.drawPath(
        curvePath,
        Paint()
          ..color = leadColor.withValues(alpha: 0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );

      // Draw up to 3 stacked colored anchor dots at true time on the left rail
      final visibleColors = link.colors.take(3).toList();
      final totalDotsH = (visibleColors.length - 1) * 7.0;
      for (var i = 0; i < visibleColors.length; i++) {
        final dy = link.trueAnchorY - totalDotsH / 2 + i * 7.0;
        canvas.drawCircle(
          Offset(anchorX, dy),
          4.0,
          Paint()..color = tokens.bgBase,
        );
        canvas.drawCircle(
          Offset(anchorX, dy),
          2.8,
          Paint()..color = visibleColors[i],
        );
      }

      if (link.showTimeLabel && link.timeLabel.isNotEmpty) {
        _paintPillLabel(
          canvas,
          text: link.timeLabel,
          left: anchorX + 8,
          centerY: link.trueAnchorY,
          bg: tokens.bgBase.withValues(alpha: 0.94),
          border: leadColor.withValues(alpha: 0.35),
          fg: tokens.textPrimary,
          bold: true,
        );
      }
    }
  }

  void _paintPillLabel(
    Canvas canvas, {
    required String text,
    required double left,
    required double centerY,
    required Color bg,
    required Color border,
    required Color fg,
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: 11.0,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final rect = Rect.fromLTWH(
      left,
      centerY - (tp.height + 6) / 2,
      tp.width + 10,
      tp.height + 6,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(rrect, Paint()..color = bg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    tp.paint(canvas, Offset(rect.left + 5, rect.top + 3));
  }

  static String _formatHourTick(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';

  @override
  bool shouldRepaint(covariant VerticalTimelinePainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.tracks != tracks ||
      oldDelegate.links != links ||
      oldDelegate.topEpochH != topEpochH ||
      oldDelegate.bottomEpochH != bottomEpochH ||
      oldDelegate.nowH != nowH ||
      oldDelegate.pxPerHour != pxPerHour ||
      oldDelegate.railWidth != railWidth ||
      oldDelegate.cardLeftX != cardLeftX ||
      oldDelegate.scrubEpochH != scrubEpochH ||
      oldDelegate.labDots != labDots;
}
