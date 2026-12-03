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

enum PkTimeWindow { day, h48, week, month, all }

class _PreparedLabDot {
  const _PreparedLabDot({
    required this.id,
    required this.timeH,
    required this.value,
  });

  final String id;
  final double timeH;
  final double value;
}

class _PreparedSeries {
  const _PreparedSeries({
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
  final List<_PreparedLabDot> labs;
}

class _HrtBandRect {
  const _HrtBandRect({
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

class _TelemetryItem {
  const _TelemetryItem({
    required this.key,
    required this.name,
    required this.color,
    required this.unit,
    required this.displayVal,
    required this.y,
  });

  final String key;
  final String name;
  final Color color;
  final String unit;
  final double displayVal;
  final double y;
}

class ValencePkChart extends StatefulWidget {
  const ValencePkChart({
    super.key,
    this.fixedRange,
    this.anchorDayStartH,
    this.windowOptions,
    this.initialWindow,
    this.showToolbar = true,
    this.showScrubber = true,
    this.compactTitle,
    this.borderless = false,
    this.compactStage = false,
  });

  /// Optional fixed time window `(startH, endH)` in epoch hours (e.g. a single
  /// calendar day `[00:00, 24:00]`). When provided, series are filtered and
  /// Y-scaled to this window.
  final (double, double)? fixedRange;

  /// Optional epoch-hour midnight anchor (`00:00`) for day-focused charts.
  /// When set, `day` frames `[d0, d0 + 24h]`, `h48` frames `[d0, d0 + 48h]`,
  /// and the overview scrubber spans a convenient 72h local window around the day.
  final double? anchorDayStartH;
  final List<PkTimeWindow>? windowOptions;
  final PkTimeWindow? initialWindow;
  final bool showToolbar;
  final bool showScrubber;
  final String? compactTitle;
  final bool borderless;
  final bool compactStage;

  @override
  State<ValencePkChart> createState() => _ValencePkChartState();
}

class _ValencePkChartState extends State<ValencePkChart> {
  late PkTimeWindow _timeWindow;
  (double, double)? _customRange;
  final ValueNotifier<double?> _hoverTimeH = ValueNotifier(null);
  bool _isPanning = false;

  double _panStartX = 0;
  (double, double) _panStartRange = (0, 1);
  double _pinchStartSpan = 1;
  (double, double) _pinchStartRange = (0, 1);
  int _lastRawCount = 0;

  List<SimulationOutput>? _cachedRawResults;
  Map<String, CalibrationBand>? _cachedBandsMap;
  List<LabResult>? _cachedLabs;
  List<Color>? _cachedColors;
  VlLocale? _cachedLocale;
  (double, double)? _cachedFixedRange;
  ({List<_PreparedSeries> series, double yMax, String anchorUnit})?
  _cachedPrepared;

  @override
  void initState() {
    super.initState();
    final opts =
        widget.windowOptions ??
        const [
          PkTimeWindow.day,
          PkTimeWindow.week,
          PkTimeWindow.month,
          PkTimeWindow.all,
        ];
    _timeWindow =
        widget.initialWindow ??
        (opts.contains(PkTimeWindow.week) ? PkTimeWindow.week : opts.first);
  }

  @override
  void didUpdateWidget(covariant ValencePkChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fixedRange != widget.fixedRange ||
        oldWidget.anchorDayStartH != widget.anchorDayStartH) {
      _customRange = null;
      _cachedPrepared = null;
    }
  }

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
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.prefs,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final isMobile = scale.isPhone;
        final stageH = isMobile
            ? 184.0
            : (widget.compactStage ? 204.0 : 240.0);
        final rawResults = ctrl.engine.rawResults;
        final bandsMap = ctrl.engine.calibrationBands;

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final localExtent = widget.anchorDayStartH != null
            ? (widget.anchorDayStartH! - 12.0, widget.anchorDayStartH! + 60.0)
            : null;
        final extent =
            widget.fixedRange ?? localExtent ?? _computeExtent(rawResults, nowH);
        final preset = widget.fixedRange ?? _computePreset(extent, nowH);
        if (widget.fixedRange == null &&
            widget.anchorDayStartH == null &&
            rawResults.isNotEmpty &&
            _lastRawCount == 0) {
          if (extent.$2 < preset.$1 || extent.$1 > preset.$2) {
            _timeWindow = PkTimeWindow.all;
          }
          _customRange = null;
        }
        _lastRawCount = rawResults.length;

        final viewRange =
            _customRange ?? widget.fixedRange ?? _computePreset(extent, nowH);
        final isZoomed = _customRange != null;
        final prepared = _prepareSeries(
          ctrl: ctrl,
          results: rawResults,
          bands: bandsMap,
          fixedRange: widget.fixedRange ??
              (widget.anchorDayStartH != null ? preset : null),
        );
        final seriesList = prepared.series;
        final yMax = prepared.yMax;
        final anchorUnit = prepared.anchorUnit;

        final padLeft = isMobile ? 48.0 : 58.0;
        final padRight = isMobile ? 12.0 : 18.0;
        const padTop = 26.0;
        final padBottom = isMobile ? 24.0 : 26.0;

        return Container(
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: widget.borderless
                ? null
                : Border.all(color: t.dividerHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showToolbar) ...[
                _buildToolbar(
                  context: context,
                  ctrl: ctrl,
                  msg: msg,
                  isZoomed: isZoomed && seriesList.isNotEmpty,
                  hasSeries: seriesList.isNotEmpty,
                ),
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
              ] else if (widget.compactTitle != null ||
                  (isZoomed && seriesList.isNotEmpty)) ...[
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: scale.panePad,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (widget.compactTitle != null)
                        Expanded(
                          child: Text(
                            widget.compactTitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (isZoomed && seriesList.isNotEmpty)
                        VlIconButton(
                          icon: 'reset',
                          size: VlIconButtonSize.sm,
                          tone: VlIconButtonTone.primary,
                          morphOnHover: true,
                          tooltip: msg.valenceChart.resetViewTitle,
                          onPressed: () => setState(() => _customRange = null),
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
              ],
              if (seriesList.isEmpty)
                Container(
                  color: t.bgBase,
                  constraints: const BoxConstraints(minHeight: 184),
                  child: VlEmptyState(
                    compact: true,
                    shape: M3ShapeName.clover4,
                    icon: 'curve',
                    title: ctrl.engine.error ?? msg.valenceChart.emptyTitle,
                    description: msg.valenceChart.emptyDesc,
                    ctaLabel: msg.valenceChart.emptyCta,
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
                    final isNarrowChart = isMobile || chartW < 460.0;
                    final effPadLeft = isNarrowChart ? 46.0 : padLeft;
                    final effPadRight = isNarrowChart ? 10.0 : padRight;
                    final plotW = math.max(
                      120.0,
                      chartW - effPadLeft - effPadRight,
                    );
                    final plotH = math.max(110.0, stageH - padTop - padBottom);

                    double mapX(double th) {
                      final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
                      return effPadLeft + ((th - viewRange.$1) / span) * plotW;
                    }

                    double mapY(double val) {
                      final ratio = (val / math.max(1e-9, yMax)).clamp(
                        0.0,
                        1.08,
                      );
                      return padTop + plotH * (1.0 - ratio);
                    }

                    final hrtBands = _resolveHrtBands(
                      ctrl: ctrl,
                      series: seriesList,
                    );
                    final doseTicks = _collectDoseTicks(
                      ctrl: ctrl,
                      viewRange: viewRange,
                      mapX: mapX,
                    );

                    return VlGestureIgnoreZone(
                      child: Listener(
                        onPointerUp: (event) {
                          if (event.kind != PointerDeviceKind.mouse) {
                            _hoverTimeH.value = null;
                          }
                        },
                        onPointerCancel: (event) {
                          if (event.kind != PointerDeviceKind.mouse) {
                            _hoverTimeH.value = null;
                          }
                        },
                        onPointerSignal: (event) {
                          if (event is PointerScrollEvent) {
                            _onWheelZoom(
                              deltaY: event.scrollDelta.dy,
                              localX: event.localPosition.dx,
                              padLeft: effPadLeft,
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
                              effPadLeft,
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
                            onTapUp: (_) {
                              if (isMobile) {
                                _hoverTimeH.value = null;
                              }
                            },
                            onTapCancel: () {
                              if (isMobile) {
                                _hoverTimeH.value = null;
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
                              if (isMobile) {
                                _hoverTimeH.value = null;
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
                                      painter: _PkChartPainter(
                                        tokens: t,
                                        series: seriesList,
                                        yMax: yMax,
                                        anchorUnit: anchorUnit,
                                        viewRange: viewRange,
                                        nowH: nowH,
                                        nowLabel: msg.valenceChart.nowLabel,
                                        padLeft: effPadLeft,
                                        padRight: effPadRight,
                                        padTop: padTop,
                                        padBottom: padBottom,
                                        isMobile: isNarrowChart,
                                        monthTick: msg.valenceChart.monthTick,
                                        hrtBands: hrtBands,
                                        doseTicksX: doseTicks,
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
                                      final telemetry = <_TelemetryItem>[];
                                      for (final s in seriesList) {
                                        final rawVal =
                                            interpolateConcentration(
                                              s.timeH,
                                              s.raw,
                                              hoverT,
                                            ) ??
                                            0.0;
                                        final calVal = s.calibrated != null
                                            ? interpolateConcentration(
                                                s.timeH,
                                                s.calibrated!,
                                                hoverT,
                                              )
                                            : null;
                                        final disp = calVal ?? rawVal;
                                        telemetry.add(
                                          _TelemetryItem(
                                            key: s.key,
                                            name: s.displayName,
                                            color: s.color,
                                            unit: s.unit,
                                            displayVal: disp,
                                            y: mapY(disp),
                                          ),
                                        );
                                      }
                                      return Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          RepaintBoundary(
                                            child: CustomPaint(
                                              size: Size(chartW, stageH),
                                              painter: _PkHoverPainter(
                                                tokens: t,
                                                padTop: padTop,
                                                baseY: padTop + plotH,
                                                hoverX: hoverX,
                                                telemetry: telemetry,
                                              ),
                                            ),
                                          ),
                                          if (telemetry.isNotEmpty)
                                            _FloatingTooltip(
                                              tokens: t,
                                              hoverX: hoverX,
                                              chartWidth: chartW,
                                              padLeft: effPadLeft,
                                              padTop: padTop,
                                              isMobile: isNarrowChart,
                                              timeLabel:
                                                  formatCompactDateTimeFromHours(
                                                    hoverT,
                                                  ),
                                              rows: [
                                                for (final item in telemetry)
                                                  _TooltipRowData(
                                                    color: item.color,
                                                    name: item.name,
                                                    valueText: fmtChartVal(
                                                      item.displayVal,
                                                    ),
                                                    unit: item.unit,
                                                  ),
                                              ],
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
                if (widget.showScrubber)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                    child: VlTooltip(
                      message: msg.valenceChart.scrubberTitle,
                      child: _OverviewScrubber(
                        tokens: t,
                        fullExtent: extent,
                        viewRange: viewRange,
                        previewValues: seriesList.first.raw,
                        previewTimes: seriesList.first.timeH,
                        yMax: yMax,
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
    final scale = context.vlScale;
    final allowed =
        widget.windowOptions ??
        const [
          PkTimeWindow.day,
          PkTimeWindow.week,
          PkTimeWindow.month,
          PkTimeWindow.all,
        ];
    final activeWindow = allowed.contains(_timeWindow)
        ? _timeWindow
        : allowed.first;

    String winLabel(PkTimeWindow w) => switch (w) {
      PkTimeWindow.day => msg.valenceChart.winDay,
      PkTimeWindow.h48 => msg.effectChart.win48h,
      PkTimeWindow.week => msg.valenceChart.winWeek,
      PkTimeWindow.month => msg.valenceChart.winMonth,
      PkTimeWindow.all => msg.valenceChart.winAll,
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: scale.panePad, vertical: 5),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          VlSegmentedControl<PkTimeWindow>(
            value: activeWindow,
            surface: VlSegmentSurface.activity,
            options: [
              for (final w in allowed)
                VlSegmentOption(value: w, label: winLabel(w)),
            ],
            onChanged: (w) => setState(() {
              _timeWindow = w;
              _customRange = null;
            }),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isZoomed) ...[
                VlIconButton(
                  icon: 'reset',
                  size: VlIconButtonSize.sm,
                  tone: VlIconButtonTone.primary,
                  morphOnHover: true,
                  tooltip: msg.valenceChart.resetViewTitle,
                  onPressed: () => setState(() => _customRange = null),
                ),
                const SizedBox(width: 6),
              ],
              VlIconButton(
                icon: 'refresh',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.primary,
                morphOnHover: true,
                tooltip: msg.valenceChart.refreshTitle,
                onPressed: () {
                  ctrl.engine.refreshSimulation();
                  ctrl.toast.show(
                    msg.valenceChart.refreshedToast,
                    tone: VlToastTone.success,
                  );
                },
              ),
              const SizedBox(width: 6),
              VlDropdown(
                align: VlFlyoutAlign.right,
                items: [
                  VlMenuAction(id: 'csv', label: msg.valenceChart.exportCsv),
                  VlMenuAction(id: 'json', label: msg.valenceChart.exportJson),
                  VlMenuAction(id: 'txt', label: msg.valenceChart.exportTxt),
                ],
                onSelected: (fmt) {
                  if (hasSeries) _exportData(ctrl, fmt);
                },
                child: VlTooltip(
                  message: msg.valenceChart.exportTitle,
                  child: AbsorbPointer(
                    child: VlIconButton(
                      icon: 'download',
                      size: VlIconButtonSize.sm,
                      tone: VlIconButtonTone.secondary,
                      active: false,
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

  (double, double) _computeExtent(List<SimulationOutput> results, double nowH) {
    if (results.isEmpty) return (nowH - 24, nowH + 48);
    var minH = double.infinity;
    var maxH = double.negativeInfinity;
    for (final r in results) {
      if (r.timeH.isNotEmpty) {
        if (r.timeH.first < minH) minH = r.timeH.first;
        if (r.timeH.last > maxH) maxH = r.timeH.last;
      }
    }
    if (!minH.isFinite || !maxH.isFinite || maxH <= minH) {
      return (nowH - 24, nowH + 48);
    }
    return (minH, maxH);
  }

  (double, double) _computePreset((double, double) extent, double nowH) {
    if (widget.anchorDayStartH != null) {
      final d0 = widget.anchorDayStartH!;
      return switch (_timeWindow) {
        PkTimeWindow.day => (d0, d0 + 24.0),
        PkTimeWindow.h48 => (d0, d0 + 48.0),
        PkTimeWindow.week => (d0 - 72.0, d0 + 96.0),
        PkTimeWindow.month => (d0 - 240.0, d0 + 480.0),
        PkTimeWindow.all => extent,
      };
    }
    return switch (_timeWindow) {
      PkTimeWindow.day => (nowH - 24, nowH + 48),
      PkTimeWindow.h48 => (nowH - 12, nowH + 36),
      PkTimeWindow.week => (nowH - 72, nowH + 168),
      PkTimeWindow.month => (nowH - 240, nowH + 480),
      PkTimeWindow.all => extent,
    };
  }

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
    final nextSpan = (span * factor).clamp(2.0, 24.0 * 365.0);
    final frac = (anchorH - viewRange.$1) / math.max(1e-6, span);
    final nextMin = anchorH - frac * nextSpan;
    setState(() => _customRange = (nextMin, nextMin + nextSpan));
  }

  double _peakInRange(
    List<double> timeH,
    List<double> values,
    (double, double)? range,
  ) {
    if (range == null) return arrayMax(values);
    var peak = 0.0;
    final lo = range.$1;
    final hi = range.$2;
    for (var i = 0; i < timeH.length && i < values.length; i++) {
      final t = timeH[i];
      if (t >= lo && t <= hi && values[i] > peak) {
        peak = values[i];
      }
    }
    for (final probe in [lo, (lo + hi) * 0.5, hi]) {
      final v = interpolateConcentration(timeH, values, probe);
      if (v != null && v > peak) peak = v;
    }
    return peak;
  }

  ({List<_PreparedSeries> series, double yMax, String anchorUnit})
  _prepareSeries({
    required ValenceAppController ctrl,
    required List<SimulationOutput> results,
    required Map<String, CalibrationBand> bands,
    (double, double)? fixedRange,
  }) {
    if (results.isEmpty) {
      return (series: const [], yMax: 100.0, anchorUnit: '');
    }

    final labs = ctrl.engine.labResults;
    final locale = ctrl.locale.locale;
    final nextColors = <Color>[
      for (final r in results)
        ctrl.colors.getSubstanceFlutterColor(
          resolveSubstanceColorKey(groupId: r.groupId, name: r.drugName),
        ),
    ];
    if (_cachedPrepared != null &&
        identical(results, _cachedRawResults) &&
        identical(bands, _cachedBandsMap) &&
        identical(labs, _cachedLabs) &&
        _cachedLocale == locale &&
        _cachedFixedRange == fixedRange &&
        _colorsEqual(_cachedColors, nextColors)) {
      return _cachedPrepared!;
    }

    final activeResults = fixedRange == null
        ? results
        : [
            for (final r in results)
              if (_peakInRange(r.timeH, r.concentrations, fixedRange) > 1e-6 ||
                  (bands[r.drugName] != null &&
                      _peakInRange(
                            r.timeH,
                            bands[r.drugName]!.calibrated,
                            fixedRange,
                          ) >
                          1e-6))
                r,
          ];
    if (activeResults.isEmpty) {
      final empty = (
        series: const <_PreparedSeries>[],
        yMax: 100.0,
        anchorUnit: '',
      );
      _cachedRawResults = results;
      _cachedBandsMap = bands;
      _cachedLabs = labs;
      _cachedColors = nextColors;
      _cachedLocale = locale;
      _cachedFixedRange = fixedRange;
      _cachedPrepared = empty;
      return empty;
    }

    var anchorIdx = 0;
    var anchorPeak = 0.0;
    for (var i = 0; i < activeResults.length; i++) {
      final r = activeResults[i];
      final b = bands[r.drugName];
      final maxRaw = _peakInRange(r.timeH, r.concentrations, fixedRange);
      final maxCi = b != null
          ? _peakInRange(r.timeH, b.ci68High, fixedRange)
          : 0.0;
      final peak = math.max(maxRaw, maxCi);
      if (peak > anchorPeak) {
        anchorPeak = peak;
        anchorIdx = i;
      }
    }

    final anchor = activeResults[anchorIdx];
    final anchorPick = autoPickConcentrationUnit(
      anchorPeak,
      anchor.displayUnit,
    );
    var yMax = niceCeil(anchorPeak * anchorPick.factor * 1.14);

    final list = <_PreparedSeries>[];

    for (var idx = 0; idx < activeResults.length; idx++) {
      final r = activeResults[idx];
      final colorKey = resolveSubstanceColorKey(
        groupId: r.groupId,
        name: r.drugName,
      );
      final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
      final band = bands[r.drugName];
      final nativePeak = math.max(
        _peakInRange(r.timeH, r.concentrations, fixedRange),
        band != null ? _peakInRange(r.timeH, band.ci68High, fixedRange) : 0.0,
      );
      final pick = r.drugName == anchor.drugName
          ? anchorPick
          : autoPickConcentrationUnit(
              nativePeak,
              r.displayUnit,
              targetMax: yMax,
            );
      final f = pick.factor;
      final raw = [for (final v in r.concentrations) v * f];
      final calibrated =
          band != null && band.calibrated.length == r.timeH.length
          ? [for (final v in band.calibrated) v * f]
          : null;
      var hasCi = false;
      if (band != null) {
        for (var j = 0; j < band.ci95High.length; j++) {
          if ((band.ci95High[j] - band.ci95Low[j]).abs() > 1e-6) {
            hasCi = true;
            break;
          }
        }
      }

      final seriesMax = math.max(
        _peakInRange(r.timeH, raw, fixedRange),
        math.max(
          calibrated != null ? _peakInRange(r.timeH, calibrated, fixedRange) : 0.0,
          hasCi && band != null
              ? _peakInRange(r.timeH, band.ci68High, fixedRange) * f
              : 0.0,
        ),
      );
      if (seriesMax * 1.14 > yMax) {
        yMax = niceCeil(seriesMax * 1.14);
      }

      final matchedLabs = <_PreparedLabDot>[];
      for (final lab in labs) {
        final match = lab.groupId.isEmpty
            ? idx == 0
            : (lab.groupId.trim().toLowerCase() == r.drugName.toLowerCase() ||
                  lab.groupId.trim().toLowerCase() == r.groupId.toLowerCase());
        if (!match) continue;
        final nativeVal = convertConcentration(
          lab.concValue,
          lab.unit,
          r.displayUnit,
          r.molecularWeight,
        );
        matchedLabs.add(
          _PreparedLabDot(id: lab.id, timeH: lab.timeH, value: nativeVal * f),
        );
      }

      DrugRecord? matchedDrug;
      for (final d in ctrl.engine.allDrugs) {
        if (d.name == r.drugName ||
            (r.zhName != null && d.zhName == r.zhName) ||
            d.groupId == r.groupId) {
          matchedDrug = d;
          break;
        }
      }
      final displayName = matchedDrug != null
          ? getDrugPrimaryName(matchedDrug, locale)
          : getDrugPrimaryNameFromParts(
              name: r.drugName,
              zhName: r.zhName,
              locale: locale,
            );

      list.add(
        _PreparedSeries(
          key: r.drugName,
          name: r.drugName,
          displayName: displayName,
          zhName: r.zhName,
          groupId: r.groupId,
          color: color,
          unit: pick.unit,
          factor: f,
          nativeUnit: r.displayUnit,
          molecularWeight: r.molecularWeight,
          hasCalibration: calibrated != null,
          timeH: r.timeH,
          raw: raw,
          calibrated: calibrated,
          ci68Low: hasCi && band != null
              ? [for (final v in band.ci68Low) math.max(0.0, v * f)]
              : null,
          ci68High: hasCi && band != null
              ? [for (final v in band.ci68High) math.max(0.0, v * f)]
              : null,
          ci95Low: hasCi && band != null
              ? [for (final v in band.ci95Low) math.max(0.0, v * f)]
              : null,
          ci95High: hasCi && band != null
              ? [for (final v in band.ci95High) math.max(0.0, v * f)]
              : null,
          labs: matchedLabs,
        ),
      );
    }

    final anchorUnit = list.length == 1 ? list.first.unit : '';
    final out = (series: list, yMax: yMax, anchorUnit: anchorUnit);
    _cachedRawResults = results;
    _cachedBandsMap = bands;
    _cachedLabs = labs;
    _cachedColors = nextColors;
    _cachedLocale = locale;
    _cachedFixedRange = fixedRange;
    _cachedPrepared = out;
    return out;
  }

  bool _colorsEqual(List<Color>? a, List<Color> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  List<_HrtBandRect> _resolveHrtBands({
    required ValenceAppController ctrl,
    required List<_PreparedSeries> series,
  }) {
    final target = ctrl.prefs.activeHrtTarget;
    if (target == null) return const [];
    _PreparedSeries? matched;
    for (final s in series) {
      if (s.groupId == target.groupId || s.name == target.groupId) {
        matched = s;
        break;
      }
    }
    if (matched == null) return const [];
    final m = matched;
    final msg = ctrl.messages.rightPanel;
    double conv(double v) =>
        convertConcentration(v, target.unit, m.unit, m.molecularWeight);
    final b = target.bands;
    return [
      _HrtBandRect(
        label: msg.bandLow,
        minVal: conv(b.lowMin),
        maxVal: conv(b.lowMax),
        fill: const Color(0xFF0EA5E9),
      ),
      _HrtBandRect(
        label: msg.bandMid,
        minVal: conv(b.midMin),
        maxVal: conv(b.midMax),
        fill: const Color(0xFF16A34A),
      ),
      _HrtBandRect(
        label: msg.bandHigh,
        minVal: conv(b.highMin),
        maxVal: conv(b.highMax),
        fill: const Color(0xFFD97706),
      ),
    ];
  }

  List<double> _collectDoseTicks({
    required ValenceAppController ctrl,
    required (double, double) viewRange,
    required double Function(double timeH) mapX,
  }) {
    final out = <double>[];
    var lastX = -1e9;
    for (final d in ctrl.engine.doses) {
      if (d.timeH < viewRange.$1 || d.timeH > viewRange.$2) continue;
      final drug = ctrl.engine.getDrug(d.drugId);
      if (drug != null &&
          (drug.trackedOnly || drug.modelType == ModelType.trackedOnly)) {
        continue;
      }
      final x = mapX(d.timeH);
      if (x - lastX < 3.0) continue;
      lastX = x;
      out.add(x);
      if (out.length >= 180) break;
    }
    return out;
  }

  Future<void> _exportData(ValenceAppController ctrl, String fmt) async {
    final msg = ctrl.messages.valenceChart;
    final results = ctrl.engine.rawResults;
    final bands = ctrl.engine.calibrationBands;
    if (results.isEmpty) {
      ctrl.toast.show(msg.noDataExportToast, tone: VlToastTone.warning);
      return;
    }

    final buf = StringBuffer();
    if (fmt == 'csv') {
      buf.writeln(
        'drug,unit,iso_time,time_h,predicted,calibrated,ci68_low,ci68_high,ci95_low,ci95_high',
      );
      for (final r in results) {
        final b = bands[r.drugName];
        for (var i = 0; i < r.timeH.length; i++) {
          final th = r.timeH[i];
          final iso = DateTime.fromMillisecondsSinceEpoch(
            (th * 3600000).round(),
          ).toUtc().toIso8601String();
          buf.writeln(
            '${r.drugName},${r.displayUnit},$iso,${th.toStringAsFixed(4)},'
            '${r.concentrations[i].toStringAsFixed(4)},'
            '${b != null ? b.calibrated[i].toStringAsFixed(4) : ''},'
            '${b != null ? b.ci68Low[i].toStringAsFixed(4) : ''},'
            '${b != null ? b.ci68High[i].toStringAsFixed(4) : ''},'
            '${b != null ? b.ci95Low[i].toStringAsFixed(4) : ''},'
            '${b != null ? b.ci95High[i].toStringAsFixed(4) : ''}',
          );
        }
      }
    } else if (fmt == 'json') {
      buf.write(ctrl.engine.exportAllDataJson());
    } else {
      buf.writeln(msg.txtHeader(DateTime.now().toIso8601String()));
      buf.writeln();
      for (final s in ctrl.engine.summaries) {
        final cal = s.calibratedCurrent?.toStringAsFixed(2);
        buf.writeln(
          msg.txtLine(
            s.zhName ?? s.name,
            s.current.toStringAsFixed(2),
            s.unit,
            s.peak.toStringAsFixed(2),
            formatCompactDateTimeFromHours(s.peakTimeH),
            cal,
          ),
        );
      }
    }

    final date = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await PlatformBridge.instance.saveTextFile(
      'valence-pk-$date.$fmt',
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

class _PkChartPainter extends CustomPainter {
  const _PkChartPainter({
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
  });

  final VlThemeTokens tokens;
  final List<_PreparedSeries> series;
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
  final List<_HrtBandRect> hrtBands;
  final List<double> doseTicksX;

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

    // Y unit label
    if (anchorUnit.isNotEmpty) {
      _drawText(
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

    // Y gridlines & ticks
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
      _drawText(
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

    // X ticks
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

    // Clip region for curves
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop - 4, plotW, plotH + 8));

    // HRT Target bands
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
      _drawDashedLine(
        canvas,
        Offset(padLeft, yTop),
        Offset(padLeft + plotW, yTop),
        Paint()
          ..color = band.fill.withValues(alpha: 0.45)
          ..strokeWidth = 1,
        dash: 4,
        gap: 3,
      );
      _drawText(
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

    // Dose baseline ticks
    final doseTickPaint = Paint()
      ..color = tokens.primary.base.withValues(alpha: 0.75)
      ..strokeWidth = 2;
    for (final dx in doseTicksX) {
      canvas.drawLine(Offset(dx, baseY - 6), Offset(dx, baseY), doseTickPaint);
    }

    // Curves
    for (final s in series) {
      final primaryVals = s.calibrated ?? s.raw;
      final areaIndices = decimateVisibleIndices(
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
          final py = mapY(primaryVals[i]);
          areaPath.lineTo(px, py);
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

      // Raw predicted curve
      final rawIndices = decimateVisibleIndices(
        s.timeH,
        s.raw,
        viewRange.$1,
        viewRange.$2,
        plotW,
      );
      if (rawIndices.length >= 2) {
        final path = _buildLinePath(s.timeH, s.raw, rawIndices, mapX, mapY);
        if (s.hasCalibration) {
          _drawDashedPath(
            canvas,
            path,
            Paint()
              ..color = s.color.withValues(alpha: 0.58)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
            dash: 5,
            gap: 4,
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
        final calIndices = decimateVisibleIndices(
          s.timeH,
          s.calibrated!,
          viewRange.$1,
          viewRange.$2,
          plotW,
        );
        if (calIndices.length >= 2) {
          final calPath = _buildLinePath(
            s.timeH,
            s.calibrated!,
            calIndices,
            mapX,
            mapY,
          );
          canvas.drawPath(
            calPath,
            Paint()
              ..color = s.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }

      // Lab dots
      for (final lab in s.labs) {
        final cx = mapX(lab.timeH);
        final cy = mapY(lab.value);
        canvas.drawCircle(Offset(cx, cy), 4.5, Paint()..color = tokens.bgBase);
        canvas.drawCircle(
          Offset(cx, cy),
          4.5,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
    }

    // "Now" dashed line
    final inWindow = nowH >= viewRange.$1 && nowH <= viewRange.$2;
    if (inWindow) {
      final nx = mapX(nowH);
      _drawDashedLine(
        canvas,
        Offset(nx, padTop),
        Offset(nx, baseY),
        Paint()
          ..color = tokens.secondary.base
          ..strokeWidth = 1.5,
        dash: 4,
        gap: 3,
      );
    }

    canvas.restore();

    // "Now" pill badge outside clip above top gridline
    if (inWindow) {
      final nx = mapX(nowH).clamp(padLeft + 24.0, padLeft + plotW - 24.0);
      final pillRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(nx, padTop - 10), width: 38, height: 17),
        const Radius.circular(8.5),
      );
      canvas.drawRRect(pillRect, Paint()..color = tokens.secondary.base);
      _drawText(
        canvas,
        nowLabel,
        Offset(nx, padTop - 16),
        TextStyle(
          color: tokens.secondary.ink,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
        alignCenter: true,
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
    final indices = decimateVisibleIndices(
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

  Path _buildLinePath(
    List<double> timeH,
    List<double> values,
    List<int> indices,
    double Function(double) mapX,
    double Function(double) mapY,
  ) {
    final p = Path();
    for (var k = 0; k < indices.length; k++) {
      final idx = indices[k];
      final x = mapX(timeH[idx]);
      final y = mapY(values[idx]);
      if (k == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    return p;
  }

  @override
  bool shouldRepaint(covariant _PkChartPainter old) =>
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
      !_hrtBandsEqual(old.hrtBands, hrtBands) ||
      !_doubleListEqual(old.doseTicksX, doseTicksX);

  static bool _hrtBandsEqual(List<_HrtBandRect> a, List<_HrtBandRect> b) {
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

class _PkHoverPainter extends CustomPainter {
  const _PkHoverPainter({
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
  final List<_TelemetryItem> telemetry;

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
  bool shouldRepaint(covariant _PkHoverPainter old) =>
      old.hoverX != hoverX ||
      old.padTop != padTop ||
      old.baseY != baseY ||
      old.tokens != tokens ||
      old.telemetry.length != telemetry.length;
}

class _TooltipRowData {
  const _TooltipRowData({
    required this.color,
    required this.name,
    required this.valueText,
    required this.unit,
  });

  final Color color;
  final String name;
  final String valueText;
  final String unit;
}

class _FloatingTooltip extends StatelessWidget {
  const _FloatingTooltip({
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
  final List<_TooltipRowData> rows;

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
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: r.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  r.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                r.valueText,
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (r.unit.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Text(
                                  r.unit,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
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

class _OverviewScrubber extends StatefulWidget {
  const _OverviewScrubber({
    required this.tokens,
    required this.fullExtent,
    required this.viewRange,
    required this.previewValues,
    required this.previewTimes,
    required this.yMax,
    required this.onRangeChanged,
  });

  final VlThemeTokens tokens;
  final (double, double) fullExtent;
  final (double, double) viewRange;
  final List<double> previewValues;
  final List<double> previewTimes;
  final double yMax;
  final ValueChanged<(double, double)> onRangeChanged;

  @override
  State<_OverviewScrubber> createState() => _OverviewScrubberState();
}

enum _ScrubMode { none, pan, left, right }

class _OverviewScrubberState extends State<_OverviewScrubber> {
  _ScrubMode _mode = _ScrubMode.none;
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
                      painter: _ScrubberPreviewPainter(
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
                          color: t.primary.soft.withValues(
                            alpha: _mode != _ScrubMode.none ? 0.9 : 0.72,
                          ),
                          border: Border(
                            top: BorderSide(color: t.primary.base, width: 2),
                            bottom: BorderSide(color: t.primary.base, width: 2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(width: 8, color: t.primary.base),
                            Container(width: 8, color: t.primary.base),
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

class _ScrubberPreviewPainter extends CustomPainter {
  const _ScrubberPreviewPainter({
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

    // Restrict sampling to the visible [minH, maxH] slice (with 1-point margin)
    // so local scrubbers retain sharp detail and never bleed outside bounds.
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
    final p = Path();
    var started = false;
    void addPoint(int idx) {
      final x = ((times[idx] - minH) / span) * size.width;
      final y =
          size.height -
          2 -
          (values[idx] / math.max(1e-9, yMax)).clamp(0.0, 1.0) *
              (size.height - 4);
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
  bool shouldRepaint(covariant _ScrubberPreviewPainter old) => true;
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
