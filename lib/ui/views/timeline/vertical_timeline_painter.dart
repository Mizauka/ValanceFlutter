import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'vertical_timeline_model.dart';

/// Anchor metadata used by [VerticalTimelinePainter] and
/// [TimelineViewingAxisPainter] to draw dots on the `0%` timeline axis and
/// graceful cubic Bézier leader threads to right-hand cards.
class TimelineLeaderLink {
  const TimelineLeaderLink({
    required this.id,
    required this.trueAnchorY,
    required this.cardAttachY,
    required this.colors,
    required this.timeLabel,
    this.showTimeLabel = true,
    this.targetX,
    this.strokeAlpha = 0.42,
  });

  final String id;
  final double trueAnchorY;
  final double cardAttachY;
  final List<Color> colors;
  final String timeLabel;
  final bool showTimeLabel;
  final double? targetX;
  final double strokeAlpha;
}

/// Paints the chronological top-to-bottom vertical PK/PD timeline:
/// - Left gutter (`leftPad .. railStartX - 6`): unobstructed right-aligned time
///   ticks, exact event timestamps, and the `• Now` pill.
/// - Curve lane (`railStartX .. railEndX`): clean `0%` axis offset from the
///   screen edge, normalized curves + area fills, reference bands, and lab dots.
/// - Right card zone (`cardLeftX .. size.width - rightPad`): horizontal grid
///   hairlines and cubic Bézier leader threads from anchor dots to cards.
class VerticalTimelinePainter extends CustomPainter {
  VerticalTimelinePainter({
    required this.tokens,
    required this.tracks,
    required this.links,
    required this.topEpochH,
    required this.bottomEpochH,
    required this.nowH,
    required this.pxPerHour,
    required this.topPad,
    required this.leftPad,
    required this.rightPad,
    required this.railStartX,
    required this.railEndX,
    required this.cardLeftX,
    required this.nowLabel,
    required this.yesterdayLabel,
    this.hiddenLinkIds,
    this.paintLinksInline = true,
    this.scrubEpochH,
    this.labDots = const [],
  }) : super(repaint: paintLinksInline ? hiddenLinkIds : null);

  final VlThemeTokens tokens;
  final List<VerticalCurveTrack> tracks;
  final List<TimelineLeaderLink> links;
  final double topEpochH;
  final double bottomEpochH;
  final double nowH;
  final double pxPerHour;
  final double topPad;
  final double leftPad;
  final double rightPad;
  final double railStartX;
  final double railEndX;
  final double cardLeftX;
  final String nowLabel;
  final String yesterdayLabel;
  final ValueListenable<Set<String>>? hiddenLinkIds;
  final bool paintLinksInline;
  final double? scrubEpochH;
  final List<({double epochH, Color color})> labDots;

  /// Chronological mapping: earlier (past) is ABOVE (`smaller y`), later
  /// (future) is BELOW (`larger y`).
  double yForEpochH(double epochH) => topPad + (epochH - topEpochH) * pxPerHour;

  double _xForNorm(double norm) {
    final span = math.max(24.0, railEndX - railStartX - 4.0);
    return railStartX + 1.5 + norm.clamp(0.0, 1.0) * span;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final nowY = yForEpochH(nowH);
    final gridRightX = math.max(railEndX, size.width - rightPad);

    // 1. Subtle backdrop strictly inside the curve rail (never in the time gutter!)
    canvas.drawRect(
      Rect.fromLTRB(railStartX, 0, railEndX, size.height),
      Paint()..color = tokens.bgSurface.withValues(alpha: 0.42),
    );
    // Clean 0% vertical baseline axis, 50% guide, and 100% right lane border
    canvas.drawLine(
      Offset(railStartX, 0),
      Offset(railStartX, size.height),
      Paint()
        ..color = tokens.dividerStrong.withValues(alpha: 0.48)
        ..strokeWidth = 1.0,
    );
    final midX = _xForNorm(0.5);
    final midGuidePaint = Paint()
      ..color = tokens.dividerHairline.withValues(alpha: 0.42)
      ..strokeWidth = 0.8;
    for (var y = 0.0; y < size.height; y += 10.0) {
      canvas.drawLine(
        Offset(midX, y),
        Offset(midX, math.min(y + 4.0, size.height)),
        midGuidePaint,
      );
    }
    canvas.drawLine(
      Offset(railEndX, 0),
      Offset(railEndX, size.height),
      Paint()
        ..color = tokens.dividerHairline.withValues(alpha: 0.55)
        ..strokeWidth = 1.0,
    );

    // 2. Reference therapeutic / target band or 85% caution line inside curve lane
    _paintReferenceBands(canvas, size);

    // 3. Collect occupied Y coordinates in the left time gutter (`Now` + event links)
    //    so regular hour ticks NEVER collide with Now or event timestamps.
    final occupiedLabelYs = <double>[];
    if (nowY >= 0 && nowY <= size.height) {
      occupiedLabelYs.add(nowY);
    }
    for (final link in links) {
      if (link.showTimeLabel &&
          link.timeLabel.isNotEmpty &&
          link.trueAnchorY >= 0 &&
          link.trueAnchorY <= size.height) {
        occupiedLabelYs.add(link.trueAnchorY);
      }
    }

    // 4. Horizontal gridlines (starting cleanly at railStartX) + unobstructed
    //    time gutter labels (strictly to the left of railStartX)
    _paintTimeGridAndLabels(canvas, size, gridRightX, occupiedLabelYs);

    // 5. Smooth filled vertical curves strictly within [railStartX .. railEndX]
    for (final track in tracks) {
      _paintTrack(canvas, size, track);
    }

    // 6. Lab calibration markers along the 0% axis
    for (final lab in labDots) {
      final ly = yForEpochH(lab.epochH);
      if (ly < 0 || ly > size.height) continue;
      canvas.drawCircle(
        Offset(railStartX, ly),
        4.2,
        Paint()..color = tokens.bgBase,
      );
      canvas.drawCircle(
        Offset(railStartX, ly),
        3.2,
        Paint()
          ..color = lab.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // 7. Cubic Bézier leader threads (skipped here when offloaded to the
    //    featherweight TimelineStaticLinksPainter layer so toggling a moving
    //    card NEVER repaints the heavy full-canvas curves & hour grid!)
    if (paintLinksInline) {
      _paintLeaderLinks(canvas, size, nowY);
    }

    // 8. Crisp `• Now` marker line + active dots on curves
    //    (The interactive `• Now` pill itself is rendered by the viewport
    //    overlay at the exact same Y — clamping to top/bottom when off-screen!)
    if (nowY >= 0 && nowY <= size.height) {
      final nowColor = tokens.primary.base;
      canvas.drawLine(
        Offset(railStartX, nowY),
        Offset(gridRightX, nowY),
        Paint()
          ..color = nowColor.withValues(alpha: 0.62)
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(
        Offset(railStartX, nowY),
        3.2,
        Paint()..color = nowColor,
      );
      for (final track in tracks) {
        if (track.currentNorm <= 0.005) continue;
        final cx = _xForNorm(track.currentNorm);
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
    }

    // 9. Interactive scrub crosshair when long-pressing the curve rail
    if (scrubEpochH != null) {
      final sy = yForEpochH(scrubEpochH!);
      if (sy >= 0 && sy <= size.height) {
        final scrubColor = tokens.secondary.base;
        canvas.drawLine(
          Offset(railStartX, sy),
          Offset(gridRightX, sy),
          Paint()
            ..color = scrubColor.withValues(alpha: 0.80)
            ..strokeWidth = 1.5,
        );
        for (final track in tracks) {
          final norm = track.normAt(scrubEpochH!);
          if (norm <= 0.005) continue;
          final sx = _xForNorm(norm);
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

  void _paintReferenceBands(Canvas canvas, Size size) {
    for (final track in tracks) {
      if (track.bandMinNorm != null && track.bandMaxNorm != null) {
        final x1 = _xForNorm(track.bandMinNorm!);
        final x2 = _xForNorm(track.bandMaxNorm!);
        canvas.drawRect(
          Rect.fromLTRB(x1, 0, x2, size.height),
          Paint()..color = tokens.secondary.base.withValues(alpha: 0.09),
        );
        break;
      }
    }
    for (final track in tracks) {
      final neutral = track.neutralGuideNorm;
      if (neutral != null) {
        final nx = _xForNorm(neutral);
        final paint = Paint()
          ..color = tokens.dividerStrong.withValues(alpha: 0.55)
          ..strokeWidth = 1.0;
        for (var y = 0.0; y < size.height; y += 8.0) {
          canvas.drawLine(
            Offset(nx, y),
            Offset(nx, math.min(y + 3.5, size.height)),
            paint,
          );
        }
        break;
      }
    }
    for (final track in tracks) {
      final c = track.cautionLineNorm;
      if (c != null) {
        final cx = _xForNorm(c);
        final paint = Paint()
          ..color = tokens.danger.base.withValues(alpha: 0.36)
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

  void _paintTrack(Canvas canvas, Size size, VerticalCurveTrack track) {
    final pts = track.points;
    if (pts.length < 2) return;

    final path = Path();
    final fillPath = Path();
    var started = false;
    var firstY = 0.0;
    var lastY = 0.0;
    var lastSampledY = double.negativeInfinity;

    // Points are chronologically ascending -> Y increases monotonically downward
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      final y = yForEpochH(p.epochH);
      if (y < -40 || y > size.height + 40) continue;
      if (started && (y - lastSampledY).abs() < 2.2 && i < pts.length - 1) {
        continue;
      }
      final x = _xForNorm(p.normValue);
      if (!started) {
        path.moveTo(x, y);
        fillPath.moveTo(railStartX, y);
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

    fillPath.lineTo(railStartX, lastY);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          track.color.withValues(alpha: 0.22),
          track.color.withValues(alpha: 0.05),
        ],
      ).createShader(
        Rect.fromLTRB(railStartX, firstY, railEndX, lastY),
      )
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    // Pre-tolerance naive baseline rendered as a faint dashed curve alongside
    // the solid tolerance-attenuated curve, matching EffectChartPainter.
    if (track.rawPoints.length >= 2) {
      final rawPath = Path();
      var rawStarted = false;
      var rawFirstY = 0.0;
      var rawLastY = 0.0;
      var rawLastSampledY = double.negativeInfinity;
      for (var i = 0; i < track.rawPoints.length; i++) {
        final p = track.rawPoints[i];
        final y = yForEpochH(p.epochH);
        if (y < -40 || y > size.height + 40) continue;
        if (rawStarted &&
            (y - rawLastSampledY).abs() < 2.2 &&
            i < track.rawPoints.length - 1) {
          continue;
        }
        final x = _xForNorm(p.normValue);
        if (!rawStarted) {
          rawPath.moveTo(x, y);
          rawFirstY = y;
          rawStarted = true;
        } else {
          rawPath.lineTo(x, y);
        }
        rawLastY = y;
        rawLastSampledY = y;
      }
      if (rawStarted && (rawLastY - rawFirstY).abs() >= 1.0) {
        vlDrawDashedPath(
          canvas,
          rawPath,
          Paint()
            ..color = track.color.withValues(alpha: 0.44)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
          dash: 4.0,
          gap: 4.0,
        );
      }
    }

    final strokePaint = Paint()
      ..color = track.color.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    if (track.markerPoints.isNotEmpty) {
      final haloPaint = Paint()..color = tokens.bgBase;
      final dotPaint = Paint()..color = track.color;
      for (final m in track.markerPoints) {
        final my = yForEpochH(m.epochH);
        if (my < -12 || my > size.height + 12) continue;
        final mx = _xForNorm(m.normValue);
        canvas.drawCircle(Offset(mx, my), 3.6, haloPaint);
        canvas.drawCircle(Offset(mx, my), 2.4, dotPaint);
      }
    }
  }

  void _paintTimeGridAndLabels(
    Canvas canvas,
    Size size,
    double gridRightX,
    List<double> occupiedLabelYs,
  ) {
    final gridPaint = Paint()
      ..color = tokens.dividerHairline.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    final int stepHours;
    if (pxPerHour >= 42.0) {
      stepHours = 1;
    } else if (pxPerHour >= 16.0) {
      stepHours = 2;
    } else if (pxPerHour >= 9.0) {
      stepHours = 4;
    } else if (pxPerHour >= 5.5) {
      stepHours = 6;
    } else if (pxPerHour >= 3.0) {
      stepHours = 12;
    } else {
      stepHours = 24;
    }

    final topDt = DateTime.fromMillisecondsSinceEpoch(
      (topEpochH * 3600000).round(),
    );
    final nowDt = DateTime.fromMillisecondsSinceEpoch(
      (nowH * 3600000).round(),
    );
    final todayDate = DateTime(nowDt.year, nowDt.month, nowDt.day);
    final yesterdayDate = todayDate.subtract(const Duration(days: 1));

    // Align first tick to clean local boundary at or just before topEpochH
    DateTime cursor;
    if (stepHours >= 24) {
      cursor = DateTime(topDt.year, topDt.month, topDt.day);
    } else {
      final alignedHour = (topDt.hour ~/ stepHours) * stepHours;
      cursor = DateTime(topDt.year, topDt.month, topDt.day, alignedHour);
    }

    final paintedYs = List<double>.from(occupiedLabelYs);
    var guard = 0;
    while (guard++ < 600) {
      final epochH = cursor.millisecondsSinceEpoch / 3600000.0;
      if (epochH > bottomEpochH + stepHours) break;
      final y = yForEpochH(epochH);
      if (y >= 8.0 && y <= size.height - 12.0) {
        final isMidnight = cursor.hour == 0 && cursor.minute == 0;
        canvas.drawLine(
          Offset(railStartX, y),
          Offset(gridRightX, y),
          isMidnight
              ? (Paint()
                  ..color = tokens.dividerStrong.withValues(alpha: 0.48)
                  ..strokeWidth = 1.0)
              : gridPaint,
        );
        // Tiny crisp tick notch pointing left into the time gutter
        canvas.drawLine(
          Offset(railStartX - 3.5, y),
          Offset(railStartX, y),
          Paint()
            ..color = isMidnight
                ? tokens.dividerStrong.withValues(alpha: 0.7)
                : tokens.dividerHairline
            ..strokeWidth = 1.0,
        );

        final tooClose = paintedYs.any((oy) => (oy - y).abs() < 22.0);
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
          _paintRightAlignedText(
            canvas,
            text: label,
            rightEdge: railStartX - 8.0,
            minLeftEdge: leftPad,
            centerY: y,
            fg: isMidnight ? tokens.textPrimary : tokens.textMuted,
            bold: isMidnight,
          );
          paintedYs.add(y);
        }
      }
      cursor = cursor.add(Duration(hours: stepHours));
    }
  }

  void _paintLeaderLinks(Canvas canvas, Size size, double nowY) {
    final hidden = hiddenLinkIds?.value ?? const <String>{};
    final paintedLinkLabelYs = <double>[nowY];
    for (final link in links) {
      if (hidden.contains(link.id)) continue;
      if (link.trueAnchorY < -20 || link.trueAnchorY > size.height + 20) {
        continue;
      }
      final leadColor = link.colors.isNotEmpty
          ? link.colors.first
          : tokens.primary.base;

      // Soft cubic Bézier leader thread from 0% axis anchor dot to card left edge
      final start = Offset(railStartX + 4.0, link.trueAnchorY);
      final end = Offset(link.targetX ?? cardLeftX, link.cardAttachY);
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
          ..color = leadColor.withValues(alpha: link.strokeAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round,
      );

      // Up to 3 stacked colored anchor dots on the 0% axis
      final visibleColors = link.colors.take(3).toList();
      final totalDotsH = (visibleColors.length - 1) * 7.0;
      for (var i = 0; i < visibleColors.length; i++) {
        final dy = link.trueAnchorY - totalDotsH / 2 + i * 7.0;
        canvas.drawCircle(
          Offset(railStartX, dy),
          4.0,
          Paint()..color = tokens.bgBase,
        );
        canvas.drawCircle(
          Offset(railStartX, dy),
          2.8,
          Paint()..color = visibleColors[i],
        );
      }

      if (link.showTimeLabel &&
          link.timeLabel.isNotEmpty &&
          !paintedLinkLabelYs.any((oy) => (oy - link.trueAnchorY).abs() < 20)) {
        _paintRightAlignedPill(
          canvas,
          text: link.timeLabel,
          rightEdge: railStartX - 6.0,
          minLeftEdge: leftPad - 2.0,
          centerY: link.trueAnchorY,
          bg: tokens.bgSurface,
          border: leadColor.withValues(alpha: 0.42),
          fg: tokens.textPrimary,
          bold: true,
        );
        paintedLinkLabelYs.add(link.trueAnchorY);
      }
    }
  }

  void _paintRightAlignedText(
    Canvas canvas, {
    required String text,
    required double rightEdge,
    required double minLeftEdge,
    required double centerY,
    required Color fg,
    bool bold = false,
  }) {
    final maxW = math.max(20.0, rightEdge - minLeftEdge);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxW);

    final left = math.max(minLeftEdge, rightEdge - tp.width);
    tp.paint(canvas, Offset(left, centerY - tp.height / 2));
  }

  void _paintRightAlignedPill(
    Canvas canvas, {
    required String text,
    required double rightEdge,
    required double minLeftEdge,
    required double centerY,
    required Color bg,
    required Color border,
    required Color fg,
    bool bold = false,
  }) {
    final maxTextW = math.max(16.0, rightEdge - minLeftEdge - 10.0);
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
    )..layout(maxWidth: maxTextW);

    final pillW = tp.width + 10.0;
    final pillH = tp.height + 6.0;
    final left = math.max(minLeftEdge, rightEdge - pillW);
    final rect = Rect.fromLTWH(left, centerY - pillH / 2, pillW, pillH);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(rrect, Paint()..color = bg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    tp.paint(canvas, Offset(rect.left + 5.0, rect.top + 3.0));
  }

  static String _formatHourTick(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';

  @override
  bool shouldRepaint(covariant VerticalTimelinePainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.tracks != tracks ||
      (paintLinksInline && oldDelegate.links != links) ||
      oldDelegate.paintLinksInline != paintLinksInline ||
      oldDelegate.topEpochH != topEpochH ||
      oldDelegate.bottomEpochH != bottomEpochH ||
      oldDelegate.nowH != nowH ||
      oldDelegate.pxPerHour != pxPerHour ||
      oldDelegate.leftPad != leftPad ||
      oldDelegate.rightPad != rightPad ||
      oldDelegate.railStartX != railStartX ||
      oldDelegate.railEndX != railEndX ||
      oldDelegate.cardLeftX != cardLeftX ||
      oldDelegate.scrubEpochH != scrubEpochH ||
      oldDelegate.labDots != labDots;
}

/// Featherweight canvas-level painter dedicated strictly to static homed
/// leader links, anchor dots, and left-gutter event timestamp pills.
///
/// Isolating this from [VerticalTimelinePainter] inside its own
/// [RepaintBoundary] guarantees that toggling a moving card's hidden link ID
/// costs `< 0.15ms` instead of re-rasterizing 100+ hours of curves & text ticks.
class TimelineStaticLinksPainter extends CustomPainter {
  TimelineStaticLinksPainter({
    required this.tokens,
    required this.links,
    required this.nowY,
    required this.leftPad,
    required this.railStartX,
    required this.cardLeftX,
    this.hiddenLinkIds,
  }) : super(repaint: hiddenLinkIds);

  final VlThemeTokens tokens;
  final List<TimelineLeaderLink> links;
  final double nowY;
  final double leftPad;
  final double railStartX;
  final double cardLeftX;
  final ValueListenable<Set<String>>? hiddenLinkIds;

  @override
  void paint(Canvas canvas, Size size) {
    final hidden = hiddenLinkIds?.value ?? const <String>{};
    final paintedLinkLabelYs = <double>[nowY];
    for (final link in links) {
      if (hidden.contains(link.id)) continue;
      if (link.trueAnchorY < -20 || link.trueAnchorY > size.height + 20) {
        continue;
      }
      final leadColor = link.colors.isNotEmpty
          ? link.colors.first
          : tokens.primary.base;

      final start = Offset(railStartX + 4.0, link.trueAnchorY);
      final end = Offset(link.targetX ?? cardLeftX, link.cardAttachY);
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
          ..color = leadColor.withValues(alpha: link.strokeAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round,
      );

      final visibleColors = link.colors.take(3).toList();
      final totalDotsH = (visibleColors.length - 1) * 7.0;
      for (var i = 0; i < visibleColors.length; i++) {
        final dy = link.trueAnchorY - totalDotsH / 2 + i * 7.0;
        canvas.drawCircle(
          Offset(railStartX, dy),
          4.0,
          Paint()..color = tokens.bgBase,
        );
        canvas.drawCircle(
          Offset(railStartX, dy),
          2.8,
          Paint()..color = visibleColors[i],
        );
      }

      if (link.showTimeLabel &&
          link.timeLabel.isNotEmpty &&
          !paintedLinkLabelYs.any((oy) => (oy - link.trueAnchorY).abs() < 20)) {
        final rightEdge = railStartX - 6.0;
        final minLeftEdge = leftPad - 2.0;
        final maxTextW = math.max(16.0, rightEdge - minLeftEdge - 10.0);
        final tp = TextPainter(
          text: TextSpan(
            text: link.timeLabel,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 11.0,
              fontWeight: FontWeight.w700,
              height: 1.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: maxTextW);

        final pillW = tp.width + 10.0;
        final pillH = tp.height + 6.0;
        final left = math.max(minLeftEdge, rightEdge - pillW);
        final rect = Rect.fromLTWH(
          left,
          link.trueAnchorY - pillH / 2,
          pillW,
          pillH,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
        canvas.drawRRect(rrect, Paint()..color = tokens.bgSurface);
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = leadColor.withValues(alpha: 0.42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9,
        );
        tp.paint(canvas, Offset(rect.left + 5.0, rect.top + 3.0));
        paintedLinkLabelYs.add(link.trueAnchorY);
      }
    }
  }

  @override
  bool shouldRepaint(covariant TimelineStaticLinksPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.links != links ||
      (oldDelegate.nowY - nowY).abs() > 0.5 ||
      oldDelegate.leftPad != leftPad ||
      oldDelegate.railStartX != railStartX ||
      oldDelegate.cardLeftX != cardLeftX;
}

/// Live animated visual state for a card currently gliding on its own spring
/// ticker so [TimelineViewingAxisPainter] keeps its cubic Bézier leader thread
/// welded at 120Hz without widget rebuilds or listener-order races.
typedef TimelineLiveLinkState = ({
  double attachVpY,
  double anchorEpochH,
  List<Color> colors,
});

/// Lightweight viewport-level painter for the stationary "Currently Viewing"
/// reference axis centered at [viewLineY].
///
/// When [isAlignedWithNow] is `true`, the viewing axis coincides with the `Now`
/// line and merges silently into it (zero visual clutter); when scrolled away
/// from `Now`, it renders a crisp secondary dashed reference axis, live curve
/// intersection dots at [viewingEpochH], and a left-gutter timestamp pill.
class TimelineViewingAxisPainter extends CustomPainter {
  TimelineViewingAxisPainter({
    required this.tokens,
    required this.tracks,
    required this.viewingEpochH,
    required this.viewLineY,
    required this.leftPad,
    required this.rightPad,
    required this.railStartX,
    required this.railEndX,
    required this.cardLeftX,
    required this.isAlignedWithNow,
    required this.viewingTimeLabel,
    required this.nowPillCenterY,
    this.dockedLinks = const [],
    this.liveMovingLinks,
    this.topEpochH = 0.0,
    this.pxPerHour = 20.0,
    this.topPad = 16.0,
    this.scrollOffset = 0.0,
    super.repaint,
  });

  final VlThemeTokens tokens;
  final List<VerticalCurveTrack> tracks;
  final double viewingEpochH;
  final double viewLineY;
  final double leftPad;
  final double rightPad;
  final double railStartX;
  final double railEndX;
  final double cardLeftX;
  final bool isAlignedWithNow;
  final String viewingTimeLabel;
  final double nowPillCenterY;
  final List<TimelineLeaderLink> dockedLinks;
  final Map<String, TimelineLiveLinkState>? liveMovingLinks;
  final double topEpochH;
  final double pxPerHour;
  final double topPad;
  final double scrollOffset;

  double _xForNorm(double norm) {
    final span = math.max(24.0, railEndX - railStartX - 4.0);
    return railStartX + 1.5 + norm.clamp(0.0, 1.0) * span;
  }

  void _paintDynamicLeader(
    Canvas canvas,
    Size size, {
    required double trueAnchorY,
    required double attachY,
    required List<Color> colors,
  }) {
    if (attachY < -24 || attachY > size.height + 24) {
      return;
    }
    final leadColor = colors.isNotEmpty ? colors.first : tokens.secondary.base;
    final anchorY = trueAnchorY.clamp(2.0, size.height);
    final start = Offset(railStartX + 4.0, anchorY);
    final end = Offset(cardLeftX, attachY);
    final ctrlSpan = (end.dx - start.dx) * 0.52;
    final path = Path()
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
      path,
      Paint()
        ..color = leadColor.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(railStartX, anchorY),
      3.4,
      Paint()..color = tokens.bgBase,
    );
    canvas.drawCircle(
      Offset(railStartX, anchorY),
      2.4,
      Paint()..color = leadColor,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Live cubic Bézier leader threads welded to each docked or mid-glide
    //    card's exact visual Y coordinate at 120Hz.
    final paintedIds = <String>{};
    for (final link in dockedLinks) {
      paintedIds.add(link.id);
      final live = liveMovingLinks?[link.id];
      _paintDynamicLeader(
        canvas,
        size,
        trueAnchorY: link.trueAnchorY,
        attachY: live?.attachVpY ?? link.cardAttachY,
        colors: link.colors,
      );
    }
    final moving = liveMovingLinks;
    if (moving != null && moving.isNotEmpty) {
      for (final entry in moving.entries) {
        if (!paintedIds.add(entry.key)) continue;
        final state = entry.value;
        final trueAnchorY =
            topPad + (state.anchorEpochH - topEpochH) * pxPerHour - scrollOffset;
        _paintDynamicLeader(
          canvas,
          size,
          trueAnchorY: trueAnchorY,
          attachY: state.attachVpY,
          colors: state.colors,
        );
      }
    }

    if (viewLineY < 0 || viewLineY > size.height) return;
    if (isAlignedWithNow) {
      // Viewing axis coincides with `Now`: show a subtle locking ring on the
      // 0% axis dot so users feel the alignment without double-drawing lines.
      canvas.drawCircle(
        Offset(railStartX, viewLineY),
        6.0,
        Paint()
          ..color = tokens.primary.base.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      return;
    }

    final axisColor = tokens.secondary.base;
    final gridRightX = math.max(railEndX, size.width - rightPad);

    // Crisp dashed horizontal viewing axis across curve rail + card area
    final dashPaint = Paint()
      ..color = axisColor.withValues(alpha: 0.68)
      ..strokeWidth = 1.3;
    for (var x = railStartX; x < gridRightX; x += 8.0) {
      canvas.drawLine(
        Offset(x, viewLineY),
        Offset(math.min(x + 4.5, gridRightX), viewLineY),
        dashPaint,
      );
    }

    // Small diamond anchor on 0% axis
    final diamond = Path()
      ..moveTo(railStartX, viewLineY - 3.6)
      ..lineTo(railStartX + 3.6, viewLineY)
      ..lineTo(railStartX, viewLineY + 3.6)
      ..lineTo(railStartX - 3.6, viewLineY)
      ..close();
    canvas.drawPath(diamond, Paint()..color = axisColor);

    // Live intersection dots on every active curve at viewingEpochH
    for (final track in tracks) {
      final norm = track.normAt(viewingEpochH);
      if (norm <= 0.005) continue;
      final cx = _xForNorm(norm);
      canvas.drawCircle(
        Offset(cx, viewLineY),
        4.2,
        Paint()..color = tokens.bgBase,
      );
      canvas.drawCircle(
        Offset(cx, viewLineY),
        2.8,
        Paint()..color = track.color,
      );
    }

    // Left-gutter viewing timestamp pill (skip if colliding with sticky Now pill)
    if ((nowPillCenterY - viewLineY).abs() >= 26.0) {
      final rightEdge = railStartX - 6.0;
      final minLeft = leftPad - 2.0;
      final maxTextW = math.max(16.0, rightEdge - minLeft - 10.0);
      final tp = TextPainter(
        text: TextSpan(
          text: viewingTimeLabel,
          style: TextStyle(
            color: tokens.secondary.text,
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            height: 1.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: maxTextW);

      final pillW = tp.width + 10.0;
      final pillH = tp.height + 6.0;
      final left = math.max(minLeft, rightEdge - pillW);
      final rect = Rect.fromLTWH(left, viewLineY - pillH / 2, pillW, pillH);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      canvas.drawRRect(rrect, Paint()..color = tokens.secondary.soft);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = axisColor.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
      tp.paint(canvas, Offset(rect.left + 5.0, rect.top + 3.0));
    }
  }

  @override
  bool shouldRepaint(covariant TimelineViewingAxisPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.tracks != tracks ||
      (oldDelegate.viewingEpochH - viewingEpochH).abs() > 1e-4 ||
      (oldDelegate.viewLineY - viewLineY).abs() > 0.25 ||
      (oldDelegate.scrollOffset - scrollOffset).abs() > 0.25 ||
      (oldDelegate.topEpochH - topEpochH).abs() > 1e-4 ||
      (oldDelegate.pxPerHour - pxPerHour).abs() > 0.05 ||
      oldDelegate.isAlignedWithNow != isAlignedWithNow ||
      oldDelegate.viewingTimeLabel != viewingTimeLabel ||
      (oldDelegate.nowPillCenterY - nowPillCenterY).abs() > 0.5 ||
      oldDelegate.railStartX != railStartX ||
      oldDelegate.railEndX != railEndX ||
      oldDelegate.cardLeftX != cardLeftX ||
      oldDelegate.dockedLinks.length != dockedLinks.length ||
      _linksMoved(oldDelegate.dockedLinks, dockedLinks);

  static bool _linksMoved(
    List<TimelineLeaderLink> a,
    List<TimelineLeaderLink> b,
  ) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          (a[i].trueAnchorY - b[i].trueAnchorY).abs() > 0.5 ||
          (a[i].cardAttachY - b[i].cardAttachY).abs() > 0.5) {
        return true;
      }
    }
    return false;
  }
}
