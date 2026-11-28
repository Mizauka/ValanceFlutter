import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import 'chart_math.dart';

enum EffectWindow { day, h48, week, all }

class _ColoredEffectSeries {
  const _ColoredEffectSeries({required this.series, required this.color});

  final EffectSeries series;
  final Color color;
}

class _EffectTelemetry {
  const _EffectTelemetry({
    required this.drugId,
    required this.name,
    required this.color,
    required this.pct,
    required this.phase,
    required this.phaseLabel,
    required this.y,
  });

  final String drugId;
  final String name;
  final Color color;
  final int pct;
  final EffectPhase phase;
  final String phaseLabel;
  final double y;
}

class ValenceEffectChart extends StatefulWidget {
  const ValenceEffectChart({super.key});

  @override
  State<ValenceEffectChart> createState() => _ValenceEffectChartState();
}

class _ValenceEffectChartState extends State<ValenceEffectChart> {
  EffectWindow _timeWindow = EffectWindow.day;
  (double, double)? _customRange;
  final ValueNotifier<double?> _hoverTimeH = ValueNotifier(null);
  bool _isPanning = false;
  double _panStartX = 0;
  (double, double) _panStartRange = (0, 1);
  double _pinchStartSpan = 1;
  (double, double) _pinchStartRange = (0, 1);
  int _lastSeriesCount = 0;

  @override
  void dispose() {
    _hoverTimeH.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final isMobile = scale.isPhone;
        final stageH = isMobile ? 168.0 : 210.0;
        final rawList = ctrl.engine.effectSeries;

        final colored = <_ColoredEffectSeries>[
          for (final s in rawList)
            _ColoredEffectSeries(
              series: s,
              color: ctrl.colors.getSubstanceFlutterColor(
                resolveSubstanceColorKey(
                  groupId: ctrl.engine.getDrug(s.drugId)?.groupId,
                  drugId: s.drugId,
                  name: s.name,
                ),
              ),
            ),
        ];

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final extent = _computeExtent(rawList, nowH);
        final preset = _computePreset(extent, nowH);
        if (rawList.isNotEmpty && _lastSeriesCount == 0) {
          if (extent.$2 < preset.$1 || extent.$1 > preset.$2) {
            _timeWindow = EffectWindow.all;
          }
          _customRange = null;
        }
        _lastSeriesCount = rawList.length;

        final viewRange = _customRange ?? _computePreset(extent, nowH);
        final isZoomed = _customRange != null;

        final padLeft = isMobile ? 48.0 : 56.0;
        final padRight = isMobile ? 14.0 : 20.0;
        final padTop = isMobile ? 26.0 : 28.0;
        final padBottom = isMobile ? 24.0 : 26.0;

        return Container(
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: Border.all(color: t.dividerHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildToolbar(
                context: context,
                ctrl: ctrl,
                msg: msg,
                isZoomed: isZoomed && colored.isNotEmpty,
                hasSeries: colored.isNotEmpty,
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              if (colored.isEmpty)
                Container(
                  color: t.bgBase,
                  constraints: const BoxConstraints(minHeight: 168),
                  child: VlEmptyState(
                    compact: true,
                    shape: M3ShapeName.flower,
                    icon: 'sparkles',
                    title: msg.effectChart.emptyTitle,
                    description: msg.effectChart.emptyDesc,
                    ctaLabel: msg.effectChart.emptyCta,
                    ctaIcon: 'plus',
                    onAction: () => ctrl.workbench.openAddDoseTab(
                      locale: ctrl.locale.locale,
                    ),
                  ),
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final chartW = constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : 720.0;
                    final plotW = math.max(120.0, chartW - padLeft - padRight);
                    final plotH = math.max(96.0, stageH - padTop - padBottom);

                    double mapX(double th) {
                      final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
                      return padLeft + ((th - viewRange.$1) / span) * plotW;
                    }

                    double mapY(double intensity) =>
                        padTop + plotH * (1.0 - intensity.clamp(0.0, 1.06));

                    return VlGestureIgnoreZone(
                      child: Listener(
                        onPointerSignal: (event) {
                          if (event is PointerScrollEvent) {
                            _onWheelZoom(
                              deltaY: event.scrollDelta.dy,
                              localX: event.localPosition.dx,
                              padLeft: padLeft,
                              plotW: plotW,
                              viewRange: viewRange,
                            );
                          }
                        },
                        child: MouseRegion(
                          cursor: _isPanning
                              ? SystemMouseCursors.grabbing
                              : SystemMouseCursors.precise,
                          onHover: (e) {
                            if (_isPanning) return;
                            _hoverTimeH.value = _xToTimeH(
                              e.localPosition.dx,
                              padLeft,
                              plotW,
                              viewRange,
                            );
                          },
                          onExit: (_) {
                            if (!_isPanning) {
                              _hoverTimeH.value = null;
                            }
                          },
                          child: GestureDetector(
                            onDoubleTap: () =>
                                setState(() => _customRange = null),
                            onTapDown: (d) {
                              if (isMobile) {
                                _hoverTimeH.value = _xToTimeH(
                                  d.localPosition.dx,
                                  padLeft,
                                  plotW,
                                  viewRange,
                                );
                              }
                            },
                            onScaleStart: (d) {
                              if (d.pointerCount >= 2) {
                                _pinchStartSpan = viewRange.$2 - viewRange.$1;
                                _pinchStartRange = viewRange;
                              } else if (isMobile) {
                                _hoverTimeH.value = _xToTimeH(
                                  d.localFocalPoint.dx,
                                  padLeft,
                                  plotW,
                                  viewRange,
                                );
                              } else {
                                setState(() {
                                  _isPanning = true;
                                  _panStartX = d.localFocalPoint.dx;
                                  _panStartRange = viewRange;
                                });
                              }
                            },
                            onScaleUpdate: (d) {
                              if (d.pointerCount >= 2) {
                                final scaleVal = d.horizontalScale.abs() > 0.05
                                    ? d.horizontalScale
                                    : d.scale;
                                final nextSpan =
                                    (_pinchStartSpan / math.max(0.2, scaleVal))
                                        .clamp(2.0, 24.0 * 365.0);
                                final mid =
                                    (_pinchStartRange.$1 +
                                        _pinchStartRange.$2) /
                                    2.0;
                                setState(() {
                                  _customRange = (
                                    mid - nextSpan / 2.0,
                                    mid + nextSpan / 2.0,
                                  );
                                });
                              } else if (isMobile) {
                                _hoverTimeH.value = _xToTimeH(
                                  d.localFocalPoint.dx,
                                  padLeft,
                                  plotW,
                                  viewRange,
                                );
                              } else if (_isPanning) {
                                final dx = d.localFocalPoint.dx - _panStartX;
                                final span =
                                    _panStartRange.$2 - _panStartRange.$1;
                                final shiftH = -(dx / plotW) * span;
                                setState(() {
                                  _customRange = (
                                    _panStartRange.$1 + shiftH,
                                    _panStartRange.$2 + shiftH,
                                  );
                                });
                              }
                            },
                            onScaleEnd: (_) {
                              if (_isPanning) {
                                setState(() => _isPanning = false);
                              }
                            },
                            child: Container(
                              width: chartW,
                              height: stageH,
                              color: t.bgBase,
                              child: Stack(
                                clipBehavior: Clip.hardEdge,
                                children: [
                                  RepaintBoundary(
                                    child: CustomPaint(
                                      size: Size(chartW, stageH),
                                      painter: _EffectChartPainter(
                                        tokens: t,
                                        series: colored,
                                        viewRange: viewRange,
                                        nowH: nowH,
                                        nowLabel: msg.effectChart.nowLabel,
                                        yAxisLabel: msg.effectChart.yAxisLabel,
                                        padLeft: padLeft,
                                        padRight: padRight,
                                        padTop: padTop,
                                        padBottom: padBottom,
                                        isMobile: isMobile,
                                        monthTick: msg.valenceChart.monthTick,
                                      ),
                                    ),
                                  ),
                                  ValueListenableBuilder<double?>(
                                    valueListenable: _hoverTimeH,
                                    builder: (context, hoverT, _) {
                                      if (hoverT == null ||
                                          hoverT < viewRange.$1 ||
                                          hoverT > viewRange.$2) {
                                        return const SizedBox.shrink();
                                      }
                                      final hoverX = mapX(hoverT);
                                      final telemetry = <_EffectTelemetry>[];
                                      for (final cs in colored) {
                                        final s = cs.series;
                                        var survival = 1.0;
                                        EffectDoseEvent? activeDose;
                                        for (final d in s.doses) {
                                          final tau = hoverT - d.timeH;
                                          if (tau >= 0 &&
                                              tau <= d.course.overH) {
                                            final v = evalEffectCourseAt(
                                              tau,
                                              d.course,
                                            );
                                            survival *=
                                                1.0 - (v > 1.0 ? 1.0 : v);
                                            activeDose = d;
                                          }
                                        }
                                        final intensity = (1.0 - survival)
                                            .clamp(0.0, 1.0);
                                        final ref =
                                            activeDose ??
                                            (s.doses.isNotEmpty
                                                ? s.doses.last
                                                : null);
                                        final phase = ref != null
                                            ? getEffectPhase(
                                                hoverT - ref.timeH,
                                                ref.course,
                                              )
                                            : EffectPhase.over;
                                        telemetry.add(
                                          _EffectTelemetry(
                                            drugId: s.drugId,
                                            name: getDrugPrimaryNameFromParts(
                                              drugId: s.drugId,
                                              name: s.name,
                                              zhName: s.zhName,
                                              locale: ctrl.locale.locale,
                                            ),
                                            color: cs.color,
                                            pct: (intensity * 100).round(),
                                            phase: phase,
                                            phaseLabel:
                                                getLocalizedEffectPhaseLabel(
                                                  phase,
                                                  ctrl.locale.locale,
                                                ),
                                            y: mapY(intensity),
                                          ),
                                        );
                                      }
                                      return Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          RepaintBoundary(
                                            child: CustomPaint(
                                              size: Size(chartW, stageH),
                                              painter: _EffectHoverPainter(
                                                tokens: t,
                                                padTop: padTop,
                                                baseY: padTop + plotH,
                                                hoverX: hoverX,
                                                telemetry: telemetry,
                                              ),
                                            ),
                                          ),
                                          if (telemetry.isNotEmpty)
                                            _EffectTooltip(
                                              tokens: t,
                                              hoverX: hoverX,
                                              chartWidth: chartW,
                                              padLeft: padLeft,
                                              padTop: padTop,
                                              timeLabel:
                                                  formatCompactDateTimeFromHours(
                                                    hoverT,
                                                  ),
                                              items: telemetry,
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                  child: VlTooltip(
                    message: msg.effectChart.scrubberTitle,
                    child: _EffectScrubber(
                      tokens: t,
                      fullExtent: extent,
                      viewRange: viewRange,
                      times: colored.first.series.timeH,
                      intensities: colored.first.series.intensity,
                      onRangeChanged: (next) =>
                          setState(() => _customRange = next),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildToolbar({
    required BuildContext context,
    required ValenceAppController ctrl,
    required TvpMessages msg,
    required bool isZoomed,
    required bool hasSeries,
  }) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: scale.panePad, vertical: 5),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: t.secondary.soft,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  msg.effectChart.chip,
                  style: TextStyle(
                    color: t.secondary.text,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              VlSegmentedControl<EffectWindow>(
                value: _timeWindow,
                surface: VlSegmentSurface.activity,
                options: [
                  VlSegmentOption(
                    value: EffectWindow.day,
                    label: msg.effectChart.winDay,
                  ),
                  VlSegmentOption(
                    value: EffectWindow.h48,
                    label: msg.effectChart.win48h,
                  ),
                  VlSegmentOption(
                    value: EffectWindow.week,
                    label: msg.effectChart.winWeek,
                  ),
                  VlSegmentOption(
                    value: EffectWindow.all,
                    label: msg.effectChart.winAll,
                  ),
                ],
                onChanged: (w) => setState(() {
                  _timeWindow = w;
                  _customRange = null;
                }),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isZoomed) ...[
                VlTooltip(
                  message: msg.effectChart.resetViewTitle,
                  child: VlButton(
                    size: VlButtonSize.xs,
                    variant: VlButtonVariant.secondary,
                    shape: VlButtonShape.pill,
                    icon: 'reset',
                    onPressed: () => setState(() => _customRange = null),
                    child: Text(msg.effectChart.resetView),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              VlIconButton(
                icon: 'refresh',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.secondary,
                morphOnHover: true,
                onPressed: () {
                  ctrl.engine.refreshSimulation();
                  ctrl.toast.show(
                    msg.effectChart.refreshedToast,
                    tone: VlToastTone.success,
                  );
                },
              ),
              const SizedBox(width: 6),
              VlDropdown(
                align: VlFlyoutAlign.right,
                items: [
                  VlMenuAction(id: 'csv', label: msg.effectChart.exportCsv),
                  VlMenuAction(id: 'json', label: msg.effectChart.exportJson),
                ],
                onSelected: (fmt) {
                  if (hasSeries) _exportEffects(ctrl, fmt);
                },
                child: VlTooltip(
                  message: msg.effectChart.exportTitle,
                  child: AbsorbPointer(
                    child: VlIconButton(
                      icon: 'download',
                      size: VlIconButtonSize.sm,
                      tone: VlIconButtonTone.secondary,
                      disabled: !hasSeries,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  (double, double) _computeExtent(List<EffectSeries> list, double nowH) {
    if (list.isEmpty) return (nowH - 6, nowH + 18);
    var minH = double.infinity;
    var maxH = double.negativeInfinity;
    for (final s in list) {
      if (s.timeH.isNotEmpty) {
        if (s.timeH.first < minH) minH = s.timeH.first;
        if (s.timeH.last > maxH) maxH = s.timeH.last;
      }
    }
    if (!minH.isFinite || !maxH.isFinite || maxH <= minH) {
      return (nowH - 6, nowH + 18);
    }
    return (minH, maxH);
  }

  (double, double) _computePreset((double, double) extent, double nowH) =>
      switch (_timeWindow) {
        EffectWindow.day => (nowH - 6, nowH + 18),
        EffectWindow.h48 => (nowH - 12, nowH + 36),
        EffectWindow.week => (nowH - 72, nowH + 168),
        EffectWindow.all => extent,
      };

  double _xToTimeH(
    double localX,
    double padLeft,
    double plotW,
    (double, double) viewRange,
  ) {
    final frac = ((localX - padLeft) / plotW).clamp(0.0, 1.0);
    return viewRange.$1 + frac * (viewRange.$2 - viewRange.$1);
  }

  void _onWheelZoom({
    required double deltaY,
    required double localX,
    required double padLeft,
    required double plotW,
    required (double, double) viewRange,
  }) {
    final anchorH = _xToTimeH(localX, padLeft, plotW, viewRange);
    final span = viewRange.$2 - viewRange.$1;
    final factor = deltaY > 0 ? 1.18 : 1.0 / 1.18;
    final nextSpan = (span * factor).clamp(2.0, 24.0 * 60.0);
    final frac = (anchorH - viewRange.$1) / math.max(1e-6, span);
    final nextMin = anchorH - frac * nextSpan;
    setState(() => _customRange = (nextMin, nextMin + nextSpan));
  }

  Future<void> _exportEffects(ValenceAppController ctrl, String fmt) async {
    final msg = ctrl.messages.effectChart;
    final list = ctrl.engine.effectSeries;
    if (list.isEmpty) {
      ctrl.toast.show(msg.noDataExportToast, tone: VlToastTone.warning);
      return;
    }
    final buf = StringBuffer();
    if (fmt == 'csv') {
      buf.writeln('drug_id,drug_name,time_h,intensity');
      for (final s in list) {
        for (var i = 0; i < s.timeH.length; i++) {
          buf.writeln(
            '${s.drugId},${s.name},${s.timeH[i].toStringAsFixed(4)},${s.intensity[i].toStringAsFixed(4)}',
          );
        }
      }
    } else {
      buf.write(ctrl.engine.exportAllDataJson());
    }
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await PlatformBridge.instance.saveTextFile(
      'valence-effect-$date.$fmt',
      buf.toString(),
    );
    if (!saved) {
      await Clipboard.setData(ClipboardData(text: buf.toString()));
    }
    ctrl.toast.show(
      msg.exportedToast(fmt.toUpperCase()),
      tone: VlToastTone.success,
    );
  }
}

class _EffectChartPainter extends CustomPainter {
  const _EffectChartPainter({
    required this.tokens,
    required this.series,
    required this.viewRange,
    required this.nowH,
    required this.nowLabel,
    required this.yAxisLabel,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.isMobile,
    required this.monthTick,
  });

  final VlThemeTokens tokens;
  final List<_ColoredEffectSeries> series;
  final (double, double) viewRange;
  final double nowH;
  final String nowLabel;
  final String yAxisLabel;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final bool isMobile;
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

    _drawText(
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
      _drawText(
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
      _drawText(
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

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop - 4, plotW, plotH + 8));

    final margin = (viewRange.$2 - viewRange.$1) * 0.15;
    for (final cs in series) {
      final s = cs.series;
      final visibleDoses = s.doses
          .where(
            (d) =>
                d.timeH + d.course.overH >= viewRange.$1 - margin &&
                d.timeH <= viewRange.$2 + margin,
          )
          .toList();
      final showWaves = visibleDoses.length <= 60;

      if (showWaves) {
        for (final d in visibleDoses) {
          final bezPath = _buildBezierPath(d, mapX, mapY);
          final areaPath = Path.from(bezPath)..close();
          canvas.drawPath(
            areaPath,
            Paint()..color = cs.color.withValues(alpha: 0.12),
          );
          if (s.doses.length > 1) {
            _drawDashedPath(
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
          final cx = mapX(d.timeH);
          final cy = mapY(0);
          canvas.drawCircle(Offset(cx, cy), 4, Paint()..color = tokens.bgBase);
          canvas.drawCircle(
            Offset(cx, cy),
            4,
            Paint()
              ..color = cs.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      }

      if (s.doses.length == 1 && visibleDoses.length == 1) {
        canvas.drawPath(
          _buildBezierPath(s.doses.first, mapX, mapY),
          Paint()
            ..color = cs.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      } else {
        final indices = decimateVisibleIndices(
          s.timeH,
          s.intensity,
          viewRange.$1,
          viewRange.$2,
          plotW,
        );
        if (indices.length >= 2) {
          final combPath = Path();
          for (var k = 0; k < indices.length; k++) {
            final idx = indices[k];
            final x = mapX(s.timeH[idx]);
            final y = mapY(s.intensity[idx]);
            if (k == 0) {
              combPath.moveTo(x, y);
            } else {
              combPath.lineTo(x, y);
            }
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
      }
    }

    final inWindow = nowH >= viewRange.$1 && nowH <= viewRange.$2;
    if (inWindow) {
      final nx = mapX(nowH);
      _drawDashedLine(
        canvas,
        Offset(nx, padTop),
        Offset(nx, baseY),
        Paint()
          ..color = tokens.primary.base
          ..strokeWidth = 1.5,
        dash: 4,
        gap: 3,
      );
    }

    canvas.restore();

    if (inWindow) {
      final nx = mapX(nowH).clamp(padLeft + 24.0, padLeft + plotW - 24.0);
      final pillRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(nx, padTop - 10), width: 38, height: 17),
        const Radius.circular(8.5),
      );
      canvas.drawRRect(pillRect, Paint()..color = tokens.primary.base);
      _drawText(
        canvas,
        nowLabel,
        Offset(nx, padTop - 16),
        TextStyle(
          color: tokens.primary.ink,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
        alignCenter: true,
      );
    }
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
  bool shouldRepaint(covariant _EffectChartPainter old) =>
      !_seriesColorsEqual(old.series, series) ||
      old.viewRange != viewRange ||
      (old.nowH - nowH).abs() > (1.0 / 60.0) ||
      old.nowLabel != nowLabel ||
      old.yAxisLabel != yAxisLabel ||
      old.isMobile != isMobile ||
      old.tokens != tokens;

  static bool _seriesColorsEqual(
    List<_ColoredEffectSeries> a,
    List<_ColoredEffectSeries> b,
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

class _EffectHoverPainter extends CustomPainter {
  const _EffectHoverPainter({
    required this.tokens,
    required this.padTop,
    required this.baseY,
    required this.hoverX,
    required this.telemetry,
  });

  final VlThemeTokens tokens;
  final double padTop;
  final double baseY;
  final double hoverX;
  final List<_EffectTelemetry> telemetry;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(hoverX, padTop),
      Offset(hoverX, baseY),
      Paint()
        ..color = tokens.textSecondary.withValues(alpha: 0.65)
        ..strokeWidth = 1,
    );
    for (final item in telemetry) {
      canvas.drawCircle(
        Offset(hoverX, item.y),
        4.5,
        Paint()..color = item.color,
      );
      canvas.drawCircle(
        Offset(hoverX, item.y),
        4.5,
        Paint()
          ..color = tokens.bgBase
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EffectHoverPainter old) =>
      old.hoverX != hoverX ||
      old.padTop != padTop ||
      old.baseY != baseY ||
      old.tokens != tokens ||
      old.telemetry.length != telemetry.length;
}

class _EffectTooltip extends StatelessWidget {
  const _EffectTooltip({
    required this.tokens,
    required this.hoverX,
    required this.chartWidth,
    required this.padLeft,
    required this.padTop,
    required this.timeLabel,
    required this.items,
  });

  final VlThemeTokens tokens;
  final double hoverX;
  final double chartWidth;
  final double padLeft;
  final double padTop;
  final String timeLabel;
  final List<_EffectTelemetry> items;

  @override
  Widget build(BuildContext context) {
    final placeLeft = hoverX > chartWidth * 0.54;
    return Positioned(
      left: placeLeft ? null : math.max(padLeft + 6, hoverX + 10),
      right: placeLeft ? math.max(8, chartWidth - hoverX + 10) : null,
      top: padTop + 4,
      child: IgnorePointer(
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              constraints: const BoxConstraints(minWidth: 146, maxWidth: 240),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: tokens.bgBase.withValues(alpha: 0.78),
                border: Border.all(color: tokens.dividerStrong),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.only(bottom: 3),
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: tokens.dividerHairline),
                      ),
                    ),
                    child: Text(
                      timeLabel,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  for (final it in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1.5),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: it.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              it.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            flex: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: it.phase == EffectPhase.peak
                                    ? tokens.primary.soft
                                    : tokens.bgChip,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                it.phaseLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: it.phase == EffectPhase.peak
                                      ? tokens.primary.text
                                      : tokens.textSecondary,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${it.pct}%',
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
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
      ),
    );
  }
}

class _EffectScrubber extends StatefulWidget {
  const _EffectScrubber({
    required this.tokens,
    required this.fullExtent,
    required this.viewRange,
    required this.times,
    required this.intensities,
    required this.onRangeChanged,
  });

  final VlThemeTokens tokens;
  final (double, double) fullExtent;
  final (double, double) viewRange;
  final List<double> times;
  final List<double> intensities;
  final ValueChanged<(double, double)> onRangeChanged;

  @override
  State<_EffectScrubber> createState() => _EffectScrubberState();
}

enum _EffScrubMode { none, pan, left, right }

class _EffectScrubberState extends State<_EffectScrubber> {
  _EffScrubMode _mode = _EffScrubMode.none;
  double _startX = 0;
  (double, double) _startRange = (0, 1);

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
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
            if (_mode == _EffScrubMode.none) return;
            final deltaH = ((x - _startX) / math.max(1.0, w)) * fullSpan;
            final sMin = _startRange.$1;
            final sMax = _startRange.$2;
            final fMin = widget.fullExtent.$1;
            final fMax = widget.fullExtent.$2;
            if (_mode == _EffScrubMode.pan) {
              final widthH = sMax - sMin;
              final nextMin = (sMin + deltaH)
                  .clamp(fMin, math.max(fMin, fMax - widthH))
                  .toDouble();
              widget.onRangeChanged((nextMin, nextMin + widthH));
            } else if (_mode == _EffScrubMode.left) {
              final nextMin = (sMin + deltaH)
                  .clamp(fMin, math.max(fMin, sMax - 2.0))
                  .toDouble();
              widget.onRangeChanged((nextMin, sMax));
            } else if (_mode == _EffScrubMode.right) {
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
                  _mode = _EffScrubMode.left;
                } else if ((lx - boxR).abs() <= 10) {
                  _mode = _EffScrubMode.right;
                } else {
                  _mode = _EffScrubMode.pan;
                }
                _startX = lx;
                _startRange = widget.viewRange;
                setState(() {});
              },
              onHorizontalDragUpdate: (d) => handleUpdate(d.localPosition.dx),
              onHorizontalDragEnd: (_) =>
                  setState(() => _mode = _EffScrubMode.none),
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size(w, 20),
                    painter: _EffScrubberPainter(
                      color: t.textMuted.withValues(alpha: 0.45),
                      fullExtent: widget.fullExtent,
                      times: widget.times,
                      intensities: widget.intensities,
                    ),
                  ),
                  Positioned(
                    left: boxL,
                    width: boxW,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.secondary.soft.withValues(
                          alpha: _mode != _EffScrubMode.none ? 0.9 : 0.72,
                        ),
                        border: Border(
                          top: BorderSide(color: t.secondary.base, width: 2),
                          bottom: BorderSide(color: t.secondary.base, width: 2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(width: 8, color: t.secondary.base),
                          Container(width: 8, color: t.secondary.base),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EffScrubberPainter extends CustomPainter {
  const _EffScrubberPainter({
    required this.color,
    required this.fullExtent,
    required this.times,
    required this.intensities,
  });

  final Color color;
  final (double, double) fullExtent;
  final List<double> times;
  final List<double> intensities;

  @override
  void paint(Canvas canvas, Size size) {
    if (times.length < 2) return;
    final span = math.max(1e-6, fullExtent.$2 - fullExtent.$1);
    final stride = math.max(1, times.length ~/ 180);
    final p = Path();
    for (var i = 0; i < times.length; i += stride) {
      final x = ((times[i] - fullExtent.$1) / span) * size.width;
      final y =
          size.height - 2 - intensities[i].clamp(0.0, 1.0) * (size.height - 4);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
  }

  @override
  bool shouldRepaint(covariant _EffScrubberPainter old) => true;
}

const String kChartFontFamily = 'Microsoft YaHei UI';
const List<String> kChartFontFallback = <String>[
  'PingFang SC',
  'Noto Sans SC',
  'Segoe UI',
  'Roboto',
];

TextStyle _chartTextStyle(TextStyle style) => style.copyWith(
  fontFamily: style.fontFamily ?? kChartFontFamily,
  fontFamilyFallback: style.fontFamilyFallback ?? kChartFontFallback,
);

void _drawText(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style, {
  bool alignRight = false,
  bool alignCenter = false,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: _chartTextStyle(style)),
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

void _drawDashedLine(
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

void _drawDashedPath(
  Canvas canvas,
  Path path,
  Paint paint, {
  double dash = 3,
  double gap = 3,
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
