import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';

/// Shared localization helpers for tolerance profile metadata.
String formatToleranceBuildSpeed(ToleranceBuildSpeed speed, VlLocale loc) =>
    switch (loc) {
      VlLocale.en => switch (speed) {
        ToleranceBuildSpeed.immediate => 'Almost immediately after ingestion',
        ToleranceBuildSpeed.fewDays => 'Within a few days of continuous use',
        ToleranceBuildSpeed.oneWeek => 'Within a week of continuous use',
        ToleranceBuildSpeed.prolonged => 'Develops with prolonged repeated use',
        ToleranceBuildSpeed.rapidRepeated => 'Develops rapidly with redosing',
      },
      VlLocale.zhTW => switch (speed) {
        ToleranceBuildSpeed.immediate => '單次使用後幾乎立即形成',
        ToleranceBuildSpeed.fewDays => '連續使用數天內',
        ToleranceBuildSpeed.oneWeek => '連續使用一週內',
        ToleranceBuildSpeed.prolonged => '隨長期及反覆使用而形成',
        ToleranceBuildSpeed.rapidRepeated => '隨反覆使用迅速形成',
      },
      VlLocale.ja => switch (speed) {
        ToleranceBuildSpeed.immediate => '単回使用直後にほぼ完全に形成',
        ToleranceBuildSpeed.fewDays => '数日間の連続使用で形成',
        ToleranceBuildSpeed.oneWeek => '1週間の連続使用で形成',
        ToleranceBuildSpeed.prolonged => '長期・反復使用に伴い形成',
        ToleranceBuildSpeed.rapidRepeated => '反復使用で急速に形成',
      },
      VlLocale.zhCN => switch (speed) {
        ToleranceBuildSpeed.immediate => '单次使用后几乎立即形成',
        ToleranceBuildSpeed.fewDays => '连续使用数天内',
        ToleranceBuildSpeed.oneWeek => '连续使用一周内',
        ToleranceBuildSpeed.prolonged => '随长期及反复使用而形成',
        ToleranceBuildSpeed.rapidRepeated => '随反复使用迅速形成',
      },
    };

String formatToleranceDaysRange((double, double) range, VlLocale loc) {
  final lo = range.$1;
  final hi = range.$2;
  if (lo >= 7 && hi >= 7 && lo % 7 == 0 && hi % 7 == 0) {
    final wLo = (lo / 7).round();
    final wHi = (hi / 7).round();
    final unit = switch (loc) {
      VlLocale.en => wHi > 1 ? 'weeks' : 'week',
      VlLocale.zhTW => '週',
      VlLocale.ja => '週間',
      VlLocale.zhCN => '周',
    };
    return wLo == wHi ? '$wLo $unit' : '$wLo - $wHi $unit';
  }
  final dLo = lo.round();
  final dHi = hi.round();
  final unit = switch (loc) {
    VlLocale.en => 'days',
    VlLocale.zhTW => '天',
    VlLocale.ja => '日',
    VlLocale.zhCN => '天',
  };
  return dLo == dHi ? '$dLo $unit' : '$dLo - $dHi $unit';
}

String formatCrossToleranceGroupLabel(String group, VlLocale loc) =>
    switch (loc) {
      VlLocale.en => switch (group) {
        'dissociatives' => 'Dissociatives',
        'benzodiazepines' => 'Benzodiazepines',
        'psychedelics' => 'Psychedelics',
        'opioids' => 'Opioids',
        'stimulants' => 'Dopaminergic stimulants',
        'empathogens' => 'Empathogens / Serotonergics',
        'cannabinoids' => 'Cannabinoids',
        'gabapentinoids' => 'Gabapentinoids',
        'antipsychotics' => 'Antipsychotics',
        'antidepressants' => 'Antidepressants',
        'gabaergics' => 'GABAergic depressants',
        'xanthines' => 'Xanthines',
        'nicotinics' => 'Nicotinic agonists',
        'deliriants' => 'Deliriants',
        _ => group,
      },
      VlLocale.zhTW => switch (group) {
        'dissociatives' => '解離劑',
        'benzodiazepines' => '苯二氮平類',
        'psychedelics' => '致幻劑',
        'opioids' => '阿片類',
        'stimulants' => '興奮劑',
        'empathogens' => '共情劑',
        'cannabinoids' => '大麻素類',
        'gabapentinoids' => '加巴噴丁類',
        'antipsychotics' => '抗精神病藥',
        'antidepressants' => '抗憂鬱藥',
        'gabaergics' => 'GABA 能抑制劑',
        'xanthines' => '黃嘌呤類',
        'nicotinics' => '尼古丁受體激動劑',
        'deliriants' => '譫妄劑',
        _ => group,
      },
      VlLocale.ja => switch (group) {
        'dissociatives' => '解離性物質',
        'benzodiazepines' => 'ベンゾジアゼピン系',
        'psychedelics' => 'サイケデリックス',
        'opioids' => 'オピオイド',
        'stimulants' => '精神刺激薬',
        'empathogens' => 'エンパソゲン',
        'cannabinoids' => 'カンナビノイド',
        'gabapentinoids' => 'ガバペンチノイド',
        'antipsychotics' => '抗精神病薬',
        'antidepressants' => '抗うつ薬',
        'gabaergics' => 'GABA作動性抑制薬',
        'xanthines' => 'キサンチン系',
        'nicotinics' => 'ニコチン受容体作動薬',
        'deliriants' => 'せん妄誘発薬',
        _ => group,
      },
      VlLocale.zhCN => switch (group) {
        'dissociatives' => '解离剂',
        'benzodiazepines' => '苯二氮䓬类',
        'psychedelics' => '致幻剂',
        'opioids' => '阿片类',
        'stimulants' => '兴奋剂',
        'empathogens' => '共情剂',
        'cannabinoids' => '大麻素类',
        'gabapentinoids' => '加巴喷丁类',
        'antipsychotics' => '抗精神病药',
        'antidepressants' => '抗抑郁药',
        'gabaergics' => 'GABA 能抑制剂',
        'xanthines' => '黄嘌呤类',
        'nicotinics' => '尼古丁受体激动剂',
        'deliriants' => '谵妄剂',
        _ => group,
      },
    };

class _ToleranceLane {
  const _ToleranceLane({
    required this.label,
    required this.color,
    required this.segments,
  });

  final String label;
  final Color color;
  final List<ToleranceBarSegment> segments;
}

/// PsychonautWiki Journal-style horizontal tolerance bar timeline.
///
/// Renders each substance on its own lane with vivid solid bars for the full
/// tolerance phase and muted semi-transparent bars for the half-to-zero decay
/// phase, plus vertical `Now` (and optional `Here`) reference markers.
class ToleranceTimelineChart extends StatelessWidget {
  const ToleranceTimelineChart({
    super.key,
    required this.states,
    required this.windowStartH,
    required this.windowEndH,
    required this.nowH,
    this.hereTimeH,
    this.compact = false,
    this.compactHeight = 88.0,
  });

  final List<SubstanceToleranceState> states;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
  final double? hereTimeH;
  final bool compact;
  final double compactHeight;

  String _nowLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Now',
    VlLocale.zhTW => '現在',
    VlLocale.ja => '現在',
    VlLocale.zhCN => '现在',
  };

  String _hereLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Here',
    VlLocale.zhTW => '這裡',
    VlLocale.ja => 'ここ',
    VlLocale.zhCN => '这里',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final loc = ctrl.locale.locale;

    final maxLanes = compact ? math.min(states.length, 4) : states.length;
    final lanes = <_ToleranceLane>[
      for (var i = 0; i < maxLanes; i++)
        () {
          final s = states[i];
          final colorKey = resolveSubstanceColorKey(
            groupId: s.groupId,
            drugId: s.drugId,
            name: s.name,
          );
          final label = getDrugPrimaryNameFromParts(
            drugId: s.drugId,
            name: s.name,
            zhName: s.zhName,
            locale: loc,
          );
          return _ToleranceLane(
            label: label,
            color: ctrl.colors.getSubstanceFlutterColor(colorKey),
            segments: s.segments,
          );
        }(),
    ];

    final topPad = compact ? 4.0 : 28.0;
    final bottomPad = 26.0;
    final double chartH;
    final double laneH;
    if (compact) {
      chartH = compactHeight;
      final availPlotH = math.max(22.0, chartH - topPad - bottomPad);
      laneH = lanes.isEmpty
          ? 22.0
          : math.min(22.0, availPlotH / lanes.length);
    } else {
      laneH = 30.0;
      chartH = math.max(124.0, topPad + lanes.length * laneH + bottomPad);
    }

    return SizedBox(
      height: chartH,
      width: double.infinity,
      child: CustomPaint(
        painter: _ToleranceChartPainter(
          tokens: t,
          lanes: lanes,
          windowStartH: windowStartH,
          windowEndH: windowEndH,
          nowH: nowH,
          hereTimeH: hereTimeH,
          nowLabel: _nowLabel(loc),
          hereLabel: _hereLabel(loc),
          compact: compact,
          topPad: topPad,
          bottomPad: bottomPad,
          laneH: laneH,
          loc: loc,
        ),
      ),
    );
  }
}

class _ToleranceChartPainter extends CustomPainter {
  const _ToleranceChartPainter({
    required this.tokens,
    required this.lanes,
    required this.windowStartH,
    required this.windowEndH,
    required this.nowH,
    required this.hereTimeH,
    required this.nowLabel,
    required this.hereLabel,
    required this.compact,
    required this.topPad,
    required this.bottomPad,
    required this.laneH,
    required this.loc,
  });

  final VlThemeTokens tokens;
  final List<_ToleranceLane> lanes;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
  final double? hereTimeH;
  final String nowLabel;
  final String hereLabel;
  final bool compact;
  final double topPad;
  final double bottomPad;
  final double laneH;
  final VlLocale loc;

  @override
  void paint(Canvas canvas, Size size) {
    final leftPad = compact ? 4.0 : 62.0;
    final rightPad = compact ? 6.0 : 10.0;
    final plotW = math.max(40.0, size.width - leftPad - rightPad);
    final plotBottom = size.height - bottomPad;
    final spanH = math.max(24.0, windowEndH - windowStartH);

    double mapX(double th) => leftPad + ((th - windowStartH) / spanH) * plotW;

    // 1. Subtle dashed vertical date ticks + horizontal lane dividers (full mode)
    if (!compact) {
      final gridPaint = Paint()
        ..color = tokens.dividerHairline
        ..strokeWidth = 1.0;

      // Date grid ticks with collision avoidance so end labels never touch
      final tickCount = plotW < 240 ? 3 : 4;
      final useCompactDate = plotW < 340 || loc == VlLocale.en;
      final ticks = <({double x, double dx, TextPainter tp})>[];
      for (var i = 0; i <= tickCount; i++) {
        final frac = i / tickCount;
        final th = windowStartH + spanH * frac;
        final x = mapX(th);
        _drawDashedVLine(canvas, x, topPad, plotBottom, gridPaint);

        final dt = DateTime.fromMillisecondsSinceEpoch((th * 3600000.0).round());
        final label = useCompactDate
            ? '${dt.month}/${dt.day}'
            : '${dt.month}月${dt.day}日';
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        final dx = (x - tp.width / 2)
            .clamp(
              leftPad,
              math.max(leftPad, size.width - rightPad - tp.width),
            )
            .toDouble();
        ticks.add((x: x, dx: dx, tp: tp));
      }

      const minLabelGap = 12.0;
      if (ticks.isNotEmpty) {
        final last = ticks.last;
        var prevRight = double.negativeInfinity;
        for (var i = 0; i < ticks.length - 1; i++) {
          final tk = ticks[i];
          if (tk.dx < prevRight + minLabelGap) continue;
          if (tk.dx + tk.tp.width + minLabelGap > last.dx) continue;
          tk.tp.paint(canvas, Offset(tk.dx, plotBottom + 6));
          prevRight = tk.dx + tk.tp.width;
        }
        if (last.dx >= prevRight + minLabelGap || ticks.length == 1) {
          last.tp.paint(canvas, Offset(last.dx, plotBottom + 6));
        }
      }

      // Horizontal baseline
      canvas.drawLine(
        Offset(leftPad, plotBottom),
        Offset(size.width - rightPad, plotBottom),
        gridPaint,
      );
    }

    // 2. Lane labels and horizontal tolerance bars
    final barH = compact ? math.min(13.0, math.max(7.0, laneH * 0.62)) : 16.0;
    for (var i = 0; i < lanes.length; i++) {
      final lane = lanes[i];
      final cy = topPad + i * laneH + laneH * 0.5;

      if (!compact) {
        final laneLine = Paint()
          ..color = tokens.dividerHairline.withValues(alpha: 0.65)
          ..strokeWidth = 1.0;
        _drawDashedHLine(canvas, leftPad, size.width - rightPad, cy, laneLine);

        final tp = TextPainter(
          text: TextSpan(
            text: lane.label,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: leftPad - 8);
        tp.paint(canvas, Offset(0, cy - tp.height / 2));
      }

      for (final seg in lane.segments) {
        if (seg.endH <= windowStartH || seg.startH >= windowEndH) continue;
        final x1 = mapX(seg.startH.clamp(windowStartH, windowEndH));
        final x2 = mapX(seg.endH.clamp(windowStartH, windowEndH));
        final w = math.max(3.0, x2 - x1);
        final rect = Rect.fromLTWH(x1, cy - barH / 2, w, barH);
        final paint = Paint()
          ..color = seg.level == ToleranceBarLevel.full
              ? lane.color
              : lane.color.withValues(alpha: 0.36);
        canvas.drawRect(rect, paint);
      }
    }

    // 3. Reference markers: optional `Here` + `Now`
    final markers = <({double x, String label, bool isNow})>[];
    if (hereTimeH != null &&
        hereTimeH! >= windowStartH &&
        hereTimeH! <= windowEndH) {
      markers.add((x: mapX(hereTimeH!), label: hereLabel, isNow: false));
    }
    if (nowH >= windowStartH && nowH <= windowEndH) {
      markers.add((x: mapX(nowH), label: nowLabel, isNow: true));
    }

    // Prevent top badge collision when `Here` and `Now` are very close
    if (markers.length == 2 && (markers[1].x - markers[0].x).abs() < 44.0) {
      // Keep only `Now` when inspecting today so labels don't overlap
      markers.removeAt(0);
    }

    final markerColor = tokens.textPrimary;
    final linePaint = Paint()
      ..color = markerColor.withValues(alpha: 0.85)
      ..strokeWidth = 1.6;

    for (final m in markers) {
      final lineTop = compact ? topPad : topPad - 4;
      final lineBottom = plotBottom;
      canvas.drawLine(
        Offset(m.x, lineTop),
        Offset(m.x, lineBottom),
        linePaint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: m.label,
          style: TextStyle(
            color: tokens.bgBase,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final badgeW = tp.width + 10;
      final badgeH = tp.height + 4;
      final badgeX = (m.x - badgeW / 2)
          .clamp(
            leftPad,
            math.max(leftPad, size.width - rightPad - badgeW),
          )
          .toDouble();
      final badgeY = compact ? (plotBottom + 4) : 2.0;

      canvas.drawRect(
        Rect.fromLTWH(badgeX, badgeY, badgeW, badgeH),
        Paint()..color = markerColor,
      );
      tp.paint(canvas, Offset(badgeX + 5, badgeY + 2));
    }
  }

  void _drawDashedVLine(
    Canvas canvas,
    double x,
    double y1,
    double y2,
    Paint paint,
  ) {
    const dash = 3.0;
    const gap = 3.0;
    var y = y1;
    while (y < y2) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, math.min(y + dash, y2)),
        paint,
      );
      y += dash + gap;
    }
  }

  void _drawDashedHLine(
    Canvas canvas,
    double x1,
    double x2,
    double y,
    Paint paint,
  ) {
    const dash = 3.0;
    const gap = 3.0;
    var x = x1;
    while (x < x2) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, x2), y),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _ToleranceChartPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.lanes != lanes ||
      oldDelegate.windowStartH != windowStartH ||
      oldDelegate.windowEndH != windowEndH ||
      oldDelegate.nowH != nowH ||
      oldDelegate.hereTimeH != hereTimeH ||
      oldDelegate.compact != compact;
}

class _ReceptorSeriesView {
  const _ReceptorSeriesView({
    required this.state,
    required this.label,
    required this.color,
  });

  final SubstanceToleranceState state;
  final String label;
  final Color color;
}

/// Interactive 0%–100% PK/PD receptor downregulation tolerance curve chart
/// plotting `1 - R(t)` continuously across [windowStartH, windowEndH], with
/// hover/touch readout of `1 - R(t)`, receptor sensitivity `R(t)`, and dynamic
/// `EC50` multiplier `1 / R(t)`.
class ReceptorToleranceCurveChart extends StatefulWidget {
  const ReceptorToleranceCurveChart({
    super.key,
    required this.states,
    required this.windowStartH,
    required this.windowEndH,
    required this.nowH,
    this.height = 176.0,
  });

  final List<SubstanceToleranceState> states;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
  final double height;

  @override
  State<ReceptorToleranceCurveChart> createState() =>
      _ReceptorToleranceCurveChartState();
}

class _ReceptorToleranceCurveChartState
    extends State<ReceptorToleranceCurveChart> {
  final ValueNotifier<double?> _hoverTimeH = ValueNotifier(null);

  @override
  void dispose() {
    _hoverTimeH.dispose();
    super.dispose();
  }

  String _nowLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Now',
    VlLocale.zhTW => '現在',
    VlLocale.ja => '現在',
    VlLocale.zhCN => '现在',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final isMobile = scale.isPhone;

    final views = <_ReceptorSeriesView>[
      for (final s in widget.states)
        _ReceptorSeriesView(
          state: s,
          label: getDrugPrimaryNameFromParts(
            drugId: s.drugId,
            name: s.name,
            zhName: s.zhName,
            locale: loc,
          ),
          color: ctrl.colors.getSubstanceFlutterColor(
            resolveSubstanceColorKey(
              groupId: s.groupId,
              drugId: s.drugId,
              name: s.name,
            ),
          ),
        ),
    ];

    const padLeft = 36.0;
    const padRight = 10.0;
    const padTop = 22.0;
    const padBottom = 22.0;

    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final plotW = math.max(40.0, w - padLeft - padRight);
          final spanH = math.max(1.0, widget.windowEndH - widget.windowStartH);

          double xToTime(double localX) {
            final frac = ((localX - padLeft) / plotW).clamp(0.0, 1.0);
            return widget.windowStartH + frac * spanH;
          }

          double timeToX(double th) =>
              padLeft + ((th - widget.windowStartH) / spanH) * plotW;

          return VlGestureIgnoreZone(
            child: Listener(
              onPointerUp: (e) {
                if (e.kind != PointerDeviceKind.mouse) {
                  _hoverTimeH.value = null;
                }
              },
              onPointerCancel: (e) {
                if (e.kind != PointerDeviceKind.mouse) {
                  _hoverTimeH.value = null;
                }
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (e) => _hoverTimeH.value = xToTime(e.localPosition.dx),
                onExit: (_) => _hoverTimeH.value = null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    if (isMobile) {
                      _hoverTimeH.value = xToTime(d.localPosition.dx);
                    }
                  },
                  onHorizontalDragUpdate: (d) {
                    if (isMobile) {
                      _hoverTimeH.value = xToTime(d.localPosition.dx);
                    }
                  },
                  onHorizontalDragEnd: (_) {
                    if (isMobile) _hoverTimeH.value = null;
                  },
                  child: ValueListenableBuilder<double?>(
                    valueListenable: _hoverTimeH,
                    builder: (context, hoverT, _) {
                      final tipMaxW = math
                          .min(isMobile ? 174.0 : 196.0, plotW - 12.0)
                          .clamp(112.0, 210.0)
                          .toDouble();
                      double? tipLeft;
                      if (hoverT != null && views.isNotEmpty) {
                        final hx = timeToX(hoverT);
                        final placeLeft = hx > padLeft + plotW * 0.52;
                        final rawLeft = placeLeft
                            ? hx - tipMaxW - 8.0
                            : hx + 8.0;
                        tipLeft = rawLeft
                            .clamp(
                              padLeft + 4.0,
                              math.max(
                                padLeft + 4.0,
                                w - padRight - tipMaxW - 4.0,
                              ),
                            )
                            .toDouble();
                      }
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(
                            size: Size(w, widget.height),
                            painter: _ReceptorCurvePainter(
                              tokens: t,
                              views: views,
                              windowStartH: widget.windowStartH,
                              windowEndH: widget.windowEndH,
                              nowH: widget.nowH,
                              hoverTimeH: hoverT,
                              nowLabel: _nowLabel(loc),
                              padLeft: padLeft,
                              padRight: padRight,
                              padTop: padTop,
                              padBottom: padBottom,
                              loc: loc,
                            ),
                          ),
                          if (hoverT != null &&
                              views.isNotEmpty &&
                              tipLeft != null)
                            Positioned(
                              left: tipLeft,
                              top: padTop + 4,
                              child: IgnorePointer(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: tipMaxW,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.bgElevated.withValues(
                                        alpha: 0.96,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.14,
                                          ),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formatCompactDateTimeFromHours(
                                            hoverT,
                                          ),
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontSize: isMobile ? 11.5 : 11,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        for (final v in views.take(4))
                                          () {
                                            final r = v.state
                                                .interpolateReceptorR(hoverT);
                                            final tolPct = ((1.0 - r) * 100)
                                                .round();
                                            final ecMult =
                                                1.0 / math.max(0.05, r);
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                top: 2,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 7,
                                                    height: 7,
                                                    color: v.color,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Flexible(
                                                    child: Text(
                                                      v.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: t.textSecondary,
                                                        fontSize: isMobile
                                                            ? 11
                                                            : 10.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '$tolPct% · ×${ecMult.toStringAsFixed(2)}',
                                                    style: TextStyle(
                                                      color: t.textPrimary,
                                                      fontSize: isMobile
                                                          ? 11
                                                          : 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontFeatures: const [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReceptorCurvePainter extends CustomPainter {
  const _ReceptorCurvePainter({
    required this.tokens,
    required this.views,
    required this.windowStartH,
    required this.windowEndH,
    required this.nowH,
    required this.hoverTimeH,
    required this.nowLabel,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.loc,
  });

  final VlThemeTokens tokens;
  final List<_ReceptorSeriesView> views;
  final double windowStartH;
  final double windowEndH;
  final double nowH;
  final double? hoverTimeH;
  final String nowLabel;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final VlLocale loc;

  @override
  void paint(Canvas canvas, Size size) {
    final plotW = math.max(40.0, size.width - padLeft - padRight);
    final plotH = math.max(40.0, size.height - padTop - padBottom);
    final baseY = padTop + plotH;
    final spanH = math.max(1.0, windowEndH - windowStartH);

    double mapX(double th) => padLeft + ((th - windowStartH) / spanH) * plotW;
    double mapY(double tol) => padTop + plotH * (1.0 - tol.clamp(0.0, 1.0));

    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1.0;

    // Horizontal Y grid (0%, 25%, 50%, 75%, 100%)
    for (var i = 0; i <= 4; i++) {
      final frac = i / 4.0;
      final y = mapY(frac);
      canvas.drawLine(Offset(padLeft, y), Offset(padLeft + plotW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '${(frac * 100).round()}%',
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 10,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padLeft - tp.width - 5, y - tp.height / 2));
    }

    // X date ticks with collision avoidance
    final tickCount = plotW < 240 ? 3 : 4;
    final xTicks = <({double dx, TextPainter tp})>[];
    for (var i = 0; i <= tickCount; i++) {
      final th = windowStartH + spanH * (i / tickCount);
      final x = mapX(th);
      final dt = DateTime.fromMillisecondsSinceEpoch((th * 3600000.0).round());
      final label = '${dt.month}/${dt.day}';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 10,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (x - tp.width / 2)
          .clamp(padLeft, math.max(padLeft, padLeft + plotW - tp.width))
          .toDouble();
      xTicks.add((dx: dx, tp: tp));
    }
    const minXGap = 10.0;
    if (xTicks.isNotEmpty) {
      final last = xTicks.last;
      var prevRight = double.negativeInfinity;
      for (var i = 0; i < xTicks.length - 1; i++) {
        final tk = xTicks[i];
        if (tk.dx < prevRight + minXGap) continue;
        if (tk.dx + tk.tp.width + minXGap > last.dx) continue;
        tk.tp.paint(canvas, Offset(tk.dx, baseY + 5));
        prevRight = tk.dx + tk.tp.width;
      }
      if (last.dx >= prevRight + minXGap || xTicks.length == 1) {
        last.tp.paint(canvas, Offset(last.dx, baseY + 5));
      }
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop - 2, plotW, plotH + 4));

    // Plot smooth 1 - R(t) curves for each substance
    const samples = 140;
    for (final v in views) {
      final linePath = Path();
      final areaPath = Path();
      for (var i = 0; i <= samples; i++) {
        final th = windowStartH + spanH * (i / samples);
        final tol = v.state.interpolateTolerance(th);
        final x = mapX(th);
        final y = mapY(tol);
        if (i == 0) {
          linePath.moveTo(x, y);
          areaPath.moveTo(x, baseY);
          areaPath.lineTo(x, y);
        } else {
          linePath.lineTo(x, y);
          areaPath.lineTo(x, y);
        }
      }
      areaPath.lineTo(padLeft + plotW, baseY);
      areaPath.close();

      canvas.drawPath(
        areaPath,
        Paint()..color = v.color.withValues(alpha: 0.14),
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..color = v.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Vertical Now line
    if (nowH >= windowStartH && nowH <= windowEndH) {
      final nx = mapX(nowH);
      canvas.drawLine(
        Offset(nx, padTop),
        Offset(nx, baseY),
        Paint()
          ..color = tokens.primary.base.withValues(alpha: 0.85)
          ..strokeWidth = 1.4,
      );
    }

    // Hover crosshair & dots
    if (hoverTimeH != null &&
        hoverTimeH! >= windowStartH &&
        hoverTimeH! <= windowEndH) {
      final hx = mapX(hoverTimeH!);
      canvas.drawLine(
        Offset(hx, padTop),
        Offset(hx, baseY),
        Paint()
          ..color = tokens.textSecondary.withValues(alpha: 0.65)
          ..strokeWidth = 1.0,
      );
      for (final v in views) {
        final hy = mapY(v.state.interpolateTolerance(hoverTimeH!));
        canvas.drawCircle(Offset(hx, hy), 4.0, Paint()..color = v.color);
        canvas.drawCircle(
          Offset(hx, hy),
          4.0,
          Paint()
            ..color = tokens.bgBase
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }

    canvas.restore();

    // Now pill badge at top
    if (nowH >= windowStartH && nowH <= windowEndH) {
      final nx = mapX(nowH);
      final tp = TextPainter(
        text: TextSpan(
          text: nowLabel,
          style: TextStyle(
            color: tokens.primary.ink,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final bw = tp.width + 10;
      final bh = tp.height + 3;
      final bx = (nx - bw / 2)
          .clamp(padLeft, math.max(padLeft, padLeft + plotW - bw))
          .toDouble();
      canvas.drawRect(
        Rect.fromLTWH(bx, 2, bw, bh),
        Paint()..color = tokens.primary.base,
      );
      tp.paint(canvas, Offset(bx + 5, 3.5));
    }
  }

  @override
  bool shouldRepaint(covariant _ReceptorCurvePainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.views != views ||
      oldDelegate.windowStartH != windowStartH ||
      oldDelegate.windowEndH != windowEndH ||
      oldDelegate.nowH != nowH ||
      oldDelegate.hoverTimeH != hoverTimeH;
}
