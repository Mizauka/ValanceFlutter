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

enum EffectWindow { day, h48, week, month, all }

/// Distinguishes acute subjective pharmacodynamic curves ([subjective]) from
/// steady-state receptor/transporter occupancy curves ([occupancy]) so each
/// renders with its own semantically isolated Y-axis, reference bands, and
/// default time horizon.
enum EffectChartKind { subjective, occupancy }

class _ColoredEffectSeries {
  const _ColoredEffectSeries({required this.series, required this.color});

  final EffectSeries series;
  final Color color;
}

class _EffectBandRect {
  const _EffectBandRect({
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
      other is _EffectBandRect &&
      other.label == label &&
      other.minVal == minVal &&
      other.maxVal == maxVal &&
      other.fill == fill &&
      other.drawTopLine == drawTopLine;

  @override
  int get hashCode => Object.hash(label, minVal, maxVal, fill, drawTopLine);
}

class _EffectTelemetry {
  const _EffectTelemetry({
    required this.drugId,
    required this.name,
    required this.color,
    required this.pct,
    required this.receptorR,
    required this.phase,
    required this.phaseLabel,
    required this.y,
    this.highlightPrimary = false,
    this.highlightSecondary = false,
    this.netPct,
  });

  final String drugId;
  final String name;
  final Color color;
  final int pct;
  final double receptorR;
  final EffectPhase phase;
  final String phaseLabel;
  final double y;
  final bool highlightPrimary;
  final bool highlightSecondary;
  final int? netPct;
}

class ValenceEffectChart extends StatefulWidget {
  const ValenceEffectChart({
    super.key,
    this.kind = EffectChartKind.subjective,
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

  /// Determines which PD series and reference bands this chart displays:
  /// - [EffectChartKind.subjective]: acute psychoactive effects (`day`/`48h`,
  ///   naive vs tolerance dual lines, high-sedation caution line for BZDs).
  /// - [EffectChartKind.occupancy]: receptor/transporter occupancy (`week`/`month`,
  ///   compact height, therapeutic window bands e.g. `70%–85%` SERT / `60%–80%` D2).
  final EffectChartKind kind;
  final (double, double)? fixedRange;

  /// Optional epoch-hour midnight anchor (`00:00`) for day-focused charts.
  /// When set, `day` frames `[d0, d0 + 24h]`, `h48` frames `[d0, d0 + 48h]`,
  /// and the overview scrubber spans a convenient 72h local window around the day.
  final double? anchorDayStartH;
  final List<EffectWindow>? windowOptions;
  final EffectWindow? initialWindow;
  final bool showToolbar;
  final bool showScrubber;
  final String? compactTitle;
  final bool borderless;
  final bool compactStage;

  @override
  State<ValenceEffectChart> createState() => _ValenceEffectChartState();
}

class _ValenceEffectChartState extends State<ValenceEffectChart> {
  late EffectWindow _timeWindow;
  (double, double)? _customRange;
  final ValueNotifier<double?> _hoverTimeH = ValueNotifier(null);
  bool _isPanning = false;
  double _panStartX = 0;
  (double, double) _panStartRange = (0, 1);
  double _pinchStartSpan = 1;
  (double, double) _pinchStartRange = (0, 1);
  int _lastSeriesCount = 0;
  List<EffectSeries>? _cachedRawList;
  List<Color>? _cachedColors;
  (double, double)? _cachedFixedRange;
  List<_ColoredEffectSeries> _cachedColored = const [];

  List<EffectWindow> get _defaultWindowOptions =>
      widget.kind == EffectChartKind.occupancy
      ? const [
          EffectWindow.day,
          EffectWindow.week,
          EffectWindow.month,
          EffectWindow.all,
        ]
      : const [
          EffectWindow.day,
          EffectWindow.h48,
          EffectWindow.week,
          EffectWindow.all,
        ];

  bool _matchesKind(EffectSeries s) => widget.kind == EffectChartKind.occupancy
      ? s.pdMode == PdMode.occupancy
      : s.pdMode != PdMode.occupancy;

  @override
  void initState() {
    super.initState();
    final opts = widget.windowOptions ?? _defaultWindowOptions;
    final defaultWin = widget.kind == EffectChartKind.occupancy
        ? (opts.contains(EffectWindow.week) ? EffectWindow.week : opts.first)
        : opts.first;
    _timeWindow = widget.initialWindow ?? defaultWin;
  }

  @override
  void didUpdateWidget(covariant ValenceEffectChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fixedRange != widget.fixedRange ||
        oldWidget.anchorDayStartH != widget.anchorDayStartH ||
        oldWidget.kind != widget.kind) {
      _customRange = null;
      _cachedRawList = null;
      if (oldWidget.kind != widget.kind) {
        final opts = widget.windowOptions ?? _defaultWindowOptions;
        _timeWindow =
            widget.initialWindow ??
            (widget.kind == EffectChartKind.occupancy &&
                    opts.contains(EffectWindow.week)
                ? EffectWindow.week
                : opts.first);
      }
    }
  }

  bool _isEffectActiveInRange(EffectSeries s, (double, double) range) {
    final lo = range.$1;
    final hi = range.$2;
    for (final d in s.doses) {
      if (d.timeH <= hi && d.timeH + d.course.overH >= lo) {
        return true;
      }
    }
    for (var i = 0; i < s.timeH.length && i < s.intensity.length; i++) {
      final t = s.timeH[i];
      if (t >= lo && t <= hi && s.intensity[i] > 1e-4) {
        return true;
      }
    }
    return false;
  }

  Color _colorForSeries(ValenceAppController ctrl, EffectSeries s) {
    if (s.isMergedTarget) {
      return switch (s.targetGroup) {
        PdTargetGroup.sert => const Color(0xFF0D9488),
        PdTargetGroup.gabaBzd => const Color(0xFF4F46E5),
        PdTargetGroup.d2 => const Color(0xFF7C3AED),
        PdTargetGroup.nmda => const Color(0xFF059669),
        PdTargetGroup.ht2a => const Color(0xFFDB2777),
        PdTargetGroup.opioid => const Color(0xFFD97706),
        PdTargetGroup.stimulant => const Color(0xFFEA580C),
        PdTargetGroup.moodStabilizer || PdTargetGroup.individual =>
          ctrl.colors.getSubstanceFlutterColor(s.drugId),
      };
    }
    return ctrl.colors.getSubstanceFlutterColor(
      resolveSubstanceColorKey(
        groupId: ctrl.engine.getDrug(s.drugId)?.groupId,
        drugId: s.drugId,
        name: s.name,
      ),
    );
  }

  List<_ColoredEffectSeries> _resolveColored(
    ValenceAppController ctrl,
    List<EffectSeries> rawIndividual,
    List<EffectSeries> mergedHome,
    (double, double)? fixedRange,
  ) {
    final sourceKey = fixedRange == null ? mergedHome : rawIndividual;
    final chartSeries = fixedRange == null
        ? [
            for (final s in mergedHome)
              if (_matchesKind(s)) s,
          ]
        : buildTargetEffectChartSeries(
            [
              for (final s in rawIndividual)
                if (_matchesKind(s) && _isEffectActiveInRange(s, fixedRange)) s,
            ],
            toleranceStates: ctrl.engine.toleranceStates,
          );
    final nextColors = <Color>[
      for (final s in chartSeries) _colorForSeries(ctrl, s),
    ];
    if (identical(sourceKey, _cachedRawList) &&
        _cachedFixedRange == fixedRange &&
        _colorsEqual(_cachedColors, nextColors)) {
      return _cachedColored;
    }
    _cachedRawList = sourceKey;
    _cachedFixedRange = fixedRange;
    _cachedColors = nextColors;
    _cachedColored = [
      for (var i = 0; i < chartSeries.length; i++)
        _ColoredEffectSeries(series: chartSeries[i], color: nextColors[i]),
    ];
    return _cachedColored;
  }

  bool _colorsEqual(List<Color>? a, List<Color> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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
        final isOcc = widget.kind == EffectChartKind.occupancy;
        final stageH = isOcc
            ? (isMobile ? 148.0 : (widget.compactStage ? 168.0 : 184.0))
            : (isMobile ? 168.0 : (widget.compactStage ? 186.0 : 210.0));
        final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
        final rawList = ctrl.engine.effectSeries;
        final mergedHome = ctrl.engine.chartEffectSeries;
        final kindList = [
          for (final s in rawList)
            if (_matchesKind(s)) s,
        ];

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final localExtent = widget.anchorDayStartH != null
            ? (widget.anchorDayStartH! - 12.0, widget.anchorDayStartH! + 60.0)
            : null;
        final filterRange = widget.fixedRange ?? localExtent;
        final colored = _resolveColored(ctrl, rawList, mergedHome, filterRange);

        final extent =
            widget.fixedRange ?? localExtent ?? _computeExtent(kindList, nowH);
        final preset = widget.fixedRange ?? _computePreset(extent, nowH);
        if (widget.fixedRange == null &&
            widget.anchorDayStartH == null &&
            kindList.isNotEmpty &&
            _lastSeriesCount == 0) {
          if (extent.$2 < preset.$1 || extent.$1 > preset.$2) {
            _timeWindow = EffectWindow.all;
          }
          _customRange = null;
        }
        _lastSeriesCount = kindList.length;
        final yAxisLabel = isOcc
            ? switch (ctrl.locale.locale) {
                VlLocale.en => 'Occ.',
                VlLocale.zhTW => '佔有率',
                VlLocale.ja => '占有率',
                VlLocale.zhCN => '占有率',
              }
            : msg.effectChart.yAxisLabel;

        final viewRange =
            _customRange ?? widget.fixedRange ?? _computePreset(extent, nowH);
        final isZoomed = _customRange != null;

        final padLeft = isMobile ? 48.0 : 56.0;
        final padRight = isMobile ? 14.0 : 20.0;
        final padTop = isMobile ? 26.0 : 28.0;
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
                  isZoomed: isZoomed && colored.isNotEmpty,
                  hasSeries: colored.isNotEmpty,
                ),
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
              ] else if (widget.compactTitle != null ||
                  (isZoomed && colored.isNotEmpty)) ...[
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
                      if (isZoomed && colored.isNotEmpty)
                        VlIconButton(
                          icon: 'reset',
                          size: VlIconButtonSize.sm,
                          tone: VlIconButtonTone.secondary,
                          morphOnHover: true,
                          tooltip: msg.effectChart.resetViewTitle,
                          onPressed: () => setState(() => _customRange = null),
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
              ],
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
                    final isNarrowChart = isMobile || chartW < 460.0;
                    final effPadLeft = isNarrowChart ? 46.0 : padLeft;
                    final effPadRight = isNarrowChart ? 10.0 : padRight;
                    final plotW = math.max(
                      120.0,
                      chartW - effPadLeft - effPadRight,
                    );
                    final plotH = math.max(96.0, stageH - padTop - padBottom);

                    double mapX(double th) {
                      final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
                      return effPadLeft + ((th - viewRange.$1) / span) * plotW;
                    }

                    double mapY(double intensity) =>
                        padTop + plotH * (1.0 - intensity.clamp(0.0, 1.06));

                    final therapeuticBands = _resolveTherapeuticBands(
                      ctrl: ctrl,
                      series: colored,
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
                                      painter: _EffectChartPainter(
                                        tokens: t,
                                        series: colored,
                                        therapeuticBands: therapeuticBands,
                                        viewRange: viewRange,
                                        nowH: nowH,
                                        nowLabel: msg.effectChart.nowLabel,
                                        yAxisLabel: yAxisLabel,
                                        padLeft: effPadLeft,
                                        padRight: effPadRight,
                                        padTop: padTop,
                                        padBottom: padBottom,
                                        isMobile: isNarrowChart,
                                        applyTolerance: applyTolerance,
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
                                        final tolState = s.isMergedTarget
                                            ? (s.memberDrugIds.isNotEmpty
                                                  ? ctrl.engine
                                                        .toleranceStateFor(
                                                          s.memberDrugIds.first,
                                                        )
                                                  : null)
                                            : ctrl.engine.toleranceStateFor(
                                                s.drugId,
                                              );
                                        final rVal = tolState != null
                                            ? tolState.interpolateReceptorR(
                                                hoverT,
                                              )
                                            : s.interpolateReceptorR(hoverT);
                                        final intensity = s
                                            .interpolateIntensity(
                                              hoverT,
                                              applyTolerance: applyTolerance,
                                            );
                                        final netOcc =
                                            s.secondaryOccupancy.isNotEmpty
                                            ? s.interpolateSecondaryOccupancy(
                                                hoverT,
                                              )
                                            : 0.0;
                                        final phase = s.phaseAt(
                                          hoverT,
                                          applyTolerance: applyTolerance,
                                        );
                                        String phaseLabel;
                                        var highlightPrimary =
                                            phase == EffectPhase.peak;
                                        var highlightSecondary = false;
                                        if (s.pdMode == PdMode.occupancy &&
                                            phase != EffectPhase.over &&
                                            phase != EffectPhase.upcoming) {
                                          final zone =
                                              evaluateMaintenanceEffectZone(
                                                intensity,
                                                low:
                                                    s.therapeuticLow ??
                                                    kSertTherapeuticLow,
                                                high:
                                                    s.therapeuticHigh ??
                                                    kSertTherapeuticHigh,
                                              );
                                          highlightPrimary =
                                              zone ==
                                              TherapeuticZoneStatus.above;
                                          highlightSecondary =
                                              zone ==
                                              TherapeuticZoneStatus.inRange;
                                          phaseLabel = _maintenanceZoneLabel(
                                            zone,
                                            ctrl.locale.locale,
                                          );
                                        } else if (s.cautionLevel != null &&
                                            intensity >= s.cautionLevel!) {
                                          highlightPrimary = true;
                                          phaseLabel = _cautionShortLabel(
                                            ctrl.locale.locale,
                                          );
                                        } else {
                                          phaseLabel =
                                              getLocalizedEffectPhaseLabel(
                                                phase,
                                                ctrl.locale.locale,
                                              );
                                        }
                                        final displayName = s.isMergedTarget
                                            ? targetGroupDisplayName(
                                                s.targetGroup,
                                                isZh:
                                                    ctrl.locale.locale ==
                                                        VlLocale.zhCN ||
                                                    ctrl.locale.locale ==
                                                        VlLocale.zhTW,
                                              )
                                            : getDrugPrimaryNameFromParts(
                                                drugId: s.drugId,
                                                name: s.name,
                                                zhName: s.zhName,
                                                locale: ctrl.locale.locale,
                                              );
                                        telemetry.add(
                                          _EffectTelemetry(
                                            drugId: s.drugId,
                                            name: displayName,
                                            color: cs.color,
                                            pct: (intensity * 100).round(),
                                            receptorR:
                                                (applyTolerance &&
                                                    s.pdMode !=
                                                        PdMode.occupancy)
                                                ? rVal
                                                : 1.0,
                                            phase: phase,
                                            phaseLabel: phaseLabel,
                                            y: mapY(intensity),
                                            highlightPrimary: highlightPrimary,
                                            highlightSecondary:
                                                highlightSecondary,
                                            netPct: netOcc >= 0.20
                                                ? (netOcc * 100).round()
                                                : null,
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
                                              padLeft: effPadLeft,
                                              padTop: padTop,
                                              isMobile: isNarrowChart,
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
                if (widget.showScrubber)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                    child: VlTooltip(
                      message: msg.effectChart.scrubberTitle,
                      child: _EffectScrubber(
                        tokens: t,
                        fullExtent: extent,
                        viewRange: viewRange,
                        times: colored.first.series.timeH,
                        intensities: applyTolerance
                            ? colored.first.series.intensity
                            : (colored.first.series.rawIntensity.isNotEmpty
                                  ? colored.first.series.rawIntensity
                                  : colored.first.series.intensity),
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
    final allowed = widget.windowOptions ?? _defaultWindowOptions;
    final activeWindow = allowed.contains(_timeWindow)
        ? _timeWindow
        : allowed.first;

    String winLabel(EffectWindow w) => switch (w) {
      EffectWindow.day => msg.effectChart.winDay,
      EffectWindow.h48 => msg.effectChart.win48h,
      EffectWindow.week => msg.effectChart.winWeek,
      EffectWindow.month => msg.valenceChart.winMonth,
      EffectWindow.all => msg.effectChart.winAll,
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: scale.panePad, vertical: 5),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          VlSegmentedControl<EffectWindow>(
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
                  tone: VlIconButtonTone.secondary,
                  morphOnHover: true,
                  tooltip: msg.effectChart.resetViewTitle,
                  onPressed: () => setState(() => _customRange = null),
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

  (double, double) _computePreset((double, double) extent, double nowH) {
    if (widget.anchorDayStartH != null) {
      final d0 = widget.anchorDayStartH!;
      return switch (_timeWindow) {
        EffectWindow.day => (d0, d0 + 24.0),
        EffectWindow.h48 => (d0, d0 + 48.0),
        EffectWindow.week => (d0 - 72.0, d0 + 96.0),
        EffectWindow.month => (d0 - 240.0, d0 + 480.0),
        EffectWindow.all => extent,
      };
    }
    if (widget.kind == EffectChartKind.occupancy) {
      return switch (_timeWindow) {
        EffectWindow.day => (nowH - 12, nowH + 12),
        EffectWindow.h48 => (nowH - 24, nowH + 24),
        EffectWindow.week => (nowH - 144, nowH + 72),
        EffectWindow.month => (nowH - 21 * 24.0, nowH + 7 * 24.0),
        EffectWindow.all => extent,
      };
    }
    return switch (_timeWindow) {
      EffectWindow.day => (nowH - 6, nowH + 18),
      EffectWindow.h48 => (nowH - 12, nowH + 36),
      EffectWindow.week => (nowH - 72, nowH + 168),
      EffectWindow.month => (nowH - 240, nowH + 480),
      EffectWindow.all => extent,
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
    final maxSpan = widget.kind == EffectChartKind.occupancy
        ? 24.0 * 180.0
        : 24.0 * 60.0;
    final nextSpan = (span * factor).clamp(2.0, maxSpan);
    final frac = (anchorH - viewRange.$1) / math.max(1e-6, span);
    final nextMin = anchorH - frac * nextSpan;
    setState(() => _customRange = (nextMin, nextMin + nextSpan));
  }

  List<_EffectBandRect> _resolveTherapeuticBands({
    required ValenceAppController ctrl,
    required List<_ColoredEffectSeries> series,
  }) {
    final msg = ctrl.messages.rightPanel;
    final loc = ctrl.locale.locale;
    if (widget.kind == EffectChartKind.occupancy) {
      EffectSeries? occ;
      for (final cs in series) {
        final s = cs.series;
        if (s.pdMode == PdMode.occupancy &&
            s.therapeuticLow != null &&
            s.therapeuticHigh != null) {
          occ = s;
          break;
        }
      }
      if (occ == null) return const [];
      final low = occ.therapeuticLow!.clamp(0.15, 0.78);
      final high = occ.therapeuticHigh!.clamp(low + 0.10, 0.92);
      final txLabel = switch (loc) {
        VlLocale.en => 'Therapeutic',
        VlLocale.zhTW => '治療窗',
        VlLocale.ja => '治療域',
        VlLocale.zhCN => '治疗窗',
      };
      return [
        _EffectBandRect(
          label: msg.bandLow,
          minVal: 0.0,
          maxVal: low,
          fill: const Color(0xFF0EA5E9),
        ),
        _EffectBandRect(
          label: txLabel,
          minVal: low,
          maxVal: high,
          fill: const Color(0xFF16A34A),
        ),
        _EffectBandRect(
          label: msg.bandHigh,
          minVal: high,
          maxVal: 1.0,
          fill: const Color(0xFFD97706),
          drawTopLine: false,
        ),
      ];
    }

    // Subjective acute chart: never show green therapeutic window bands; only
    // render the red high-sedation caution band when a BZD series is visible.
    double? cautionLevel;
    for (final cs in series) {
      if (cs.series.cautionLevel != null) {
        cautionLevel = cs.series.cautionLevel;
        break;
      }
    }
    if (cautionLevel != null) {
      final pct = (cautionLevel * 100).round();
      final cautionLabel = switch (loc) {
        VlLocale.en => 'Caution $pct%',
        VlLocale.zhTW => '高風險警戒 $pct%',
        VlLocale.ja => '過鎮静警戒 $pct%',
        VlLocale.zhCN => '高风险警戒 $pct%',
      };
      return [
        _EffectBandRect(
          label: cautionLabel,
          minVal: cautionLevel,
          maxVal: 1.0,
          fill: const Color(0xFFDC2626),
          drawTopLine: false,
        ),
        _EffectBandRect(
          label: '',
          minVal: 0.0,
          maxVal: cautionLevel,
          fill: const Color(0xFFDC2626),
          drawTopLine: true,
        ),
      ];
    }
    return const [];
  }

  String _cautionShortLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'High Risk',
    VlLocale.zhTW => '過度鎮靜',
    VlLocale.ja => '過鎮静警戒',
    VlLocale.zhCN => '过度镇静',
  };

  String _maintenanceZoneLabel(TherapeuticZoneStatus zone, VlLocale loc) =>
      switch ((zone, loc)) {
        (TherapeuticZoneStatus.inRange, VlLocale.en) => 'In Window',
        (TherapeuticZoneStatus.inRange, VlLocale.zhTW) => '治療窗內',
        (TherapeuticZoneStatus.inRange, VlLocale.ja) => '治療域内',
        (TherapeuticZoneStatus.inRange, VlLocale.zhCN) => '治疗窗内',
        (TherapeuticZoneStatus.below, VlLocale.en) => 'Below Window',
        (TherapeuticZoneStatus.below, VlLocale.zhTW) => '低於治療窗',
        (TherapeuticZoneStatus.below, VlLocale.ja) => '治療域未満',
        (TherapeuticZoneStatus.below, VlLocale.zhCN) => '低于治疗窗',
        (TherapeuticZoneStatus.above, VlLocale.en) => 'Above Window',
        (TherapeuticZoneStatus.above, VlLocale.zhTW) => '高於治療窗',
        (TherapeuticZoneStatus.above, VlLocale.ja) => '治療域超過',
        (TherapeuticZoneStatus.above, VlLocale.zhCN) => '高于治疗窗',
      };

  Future<void> _exportEffects(ValenceAppController ctrl, String fmt) async {
    final msg = ctrl.messages.effectChart;
    final list = [
      for (final s in ctrl.engine.effectSeries)
        if (_matchesKind(s)) s,
    ];
    if (list.isEmpty) {
      ctrl.toast.show(msg.noDataExportToast, tone: VlToastTone.warning);
      return;
    }
    final buf = StringBuffer();
    if (fmt == 'csv') {
      final col = widget.kind == EffectChartKind.occupancy
          ? 'occupancy'
          : 'intensity';
      buf.writeln('drug_id,drug_name,time_h,$col');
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
    final prefix = widget.kind == EffectChartKind.occupancy
        ? 'valence-occupancy'
        : 'valence-effect';
    final saved = await PlatformBridge.instance.saveTextFile(
      '$prefix-$date.$fmt',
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
  final List<_ColoredEffectSeries> series;
  final List<_EffectBandRect> therapeuticBands;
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

    // Therapeutic window / caution reference bands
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
        _drawDashedLine(
          canvas,
          Offset(padLeft, yTop),
          Offset(padLeft + plotW, yTop),
          Paint()
            ..color = band.fill.withValues(alpha: 0.5)
            ..strokeWidth = 1,
          dash: 4,
          gap: 3,
        );
      }
      if (h >= 12 && band.label.isNotEmpty) {
        _drawText(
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
      final showWaves = visibleDoses.length <= 60;

      // Draw dose anchor dots on baseline
      if (showWaves) {
        for (final d in visibleDoses) {
          if (useLegacyBezier) {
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
          }
          final cx = mapX(d.timeH);
          final cy = mapY(0);
          final dotR = s.isMaintenance ? 3.0 : 4.0;
          canvas.drawCircle(
            Offset(cx, cy),
            dotR,
            Paint()..color = tokens.bgBase,
          );
          canvas.drawCircle(
            Offset(cx, cy),
            dotR,
            Paint()
              ..color = cs.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = s.isMaintenance ? 1.6 : 2.0,
          );
        }
      }

      // Draw slow 14-28d clinical steady-state onset progression underneath
      // live occupancy curve (for SSRI/SNRI/D2) when still ramping up.
      if (s.pdMode == PdMode.occupancy &&
          s.clinicalOnset.length == s.timeH.length) {
        var hasOnsetGap = false;
        for (var i = 0; i < s.clinicalOnset.length; i++) {
          if ((activeVals[i] - s.clinicalOnset[i]).abs() > 0.05) {
            hasOnsetGap = true;
            break;
          }
        }
        if (hasOnsetGap) {
          final onsetIdx = decimateVisibleIndices(
            s.timeH,
            s.clinicalOnset,
            viewRange.$1,
            viewRange.$2,
            plotW,
          );
          if (onsetIdx.length >= 2) {
            final onsetPath = Path();
            for (var k = 0; k < onsetIdx.length; k++) {
              final idx = onsetIdx[k];
              final x = mapX(s.timeH[idx]);
              final y = mapY(s.clinicalOnset[idx]);
              if (k == 0) {
                onsetPath.moveTo(x, y);
              } else {
                onsetPath.lineTo(x, y);
              }
            }
            _drawDashedPath(
              canvas,
              onsetPath,
              Paint()
                ..color = cs.color.withValues(alpha: 0.44)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.35,
              dash: 3,
              gap: 4,
            );
          }
        }
      }

      // Draw subtle secondary NET occupancy dashed overlay for SNRIs/TCAs when >= 15%
      if (s.pdMode == PdMode.occupancy &&
          s.secondaryOccupancy.length == s.timeH.length) {
        var peakNet = 0.0;
        for (final v in s.secondaryOccupancy) {
          if (v > peakNet) peakNet = v;
        }
        if (peakNet >= 0.15) {
          final netIdx = decimateVisibleIndices(
            s.timeH,
            s.secondaryOccupancy,
            viewRange.$1,
            viewRange.$2,
            plotW,
          );
          if (netIdx.length >= 2) {
            final netPath = Path();
            for (var k = 0; k < netIdx.length; k++) {
              final idx = netIdx[k];
              final x = mapX(s.timeH[idx]);
              final y = mapY(s.secondaryOccupancy[idx]);
              if (k == 0) {
                netPath.moveTo(x, y);
              } else {
                netPath.lineTo(x, y);
              }
            }
            _drawDashedPath(
              canvas,
              netPath,
              Paint()
                ..color = const Color(0xFF0284C7).withValues(alpha: 0.78)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5,
              dash: 5,
              gap: 3,
            );
          }
        }
      }

      // Draw faint dashed naive baseline curve above when tolerance shifts EC50
      if (hasAttenuation) {
        final rawIdx = decimateVisibleIndices(
          s.timeH,
          rawVals,
          viewRange.$1,
          viewRange.$2,
          plotW,
        );
        if (rawIdx.length >= 2) {
          final ghostPath = Path();
          for (var k = 0; k < rawIdx.length; k++) {
            final idx = rawIdx[k];
            final x = mapX(s.timeH[idx]);
            final y = mapY(rawVals[idx]);
            if (k == 0) {
              ghostPath.moveTo(x, y);
            } else {
              ghostPath.lineTo(x, y);
            }
          }
          _drawDashedPath(
            canvas,
            ghostPath,
            Paint()
              ..color = cs.color.withValues(alpha: 0.42)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
            dash: 4,
            gap: 4,
          );
        }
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
      } else {
        final indices = decimateVisibleIndices(
          s.timeH,
          activeVals,
          viewRange.$1,
          viewRange.$2,
          plotW,
        );
        if (indices.length >= 2) {
          final combPath = Path();
          final areaPath = Path();
          for (var k = 0; k < indices.length; k++) {
            final idx = indices[k];
            final x = mapX(s.timeH[idx]);
            final y = mapY(activeVals[idx]);
            if (k == 0) {
              combPath.moveTo(x, y);
              areaPath.moveTo(x, baseY);
              areaPath.lineTo(x, y);
            } else {
              combPath.lineTo(x, y);
              areaPath.lineTo(x, y);
            }
          }
          if (hasAttenuation || s.isPkCoupled) {
            areaPath.lineTo(mapX(s.timeH[indices.last]), baseY);
            areaPath.close();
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
      !_bandsEqual(old.therapeuticBands, therapeuticBands) ||
      old.viewRange != viewRange ||
      (old.nowH - nowH).abs() > (1.0 / 60.0) ||
      old.nowLabel != nowLabel ||
      old.yAxisLabel != yAxisLabel ||
      old.isMobile != isMobile ||
      old.applyTolerance != applyTolerance ||
      old.tokens != tokens;

  static bool _bandsEqual(List<_EffectBandRect> a, List<_EffectBandRect> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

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
    required this.isMobile,
    required this.timeLabel,
    required this.items,
  });

  final VlThemeTokens tokens;
  final double hoverX;
  final double chartWidth;
  final double padLeft;
  final double padTop;
  final bool isMobile;
  final String timeLabel;
  final List<_EffectTelemetry> items;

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
                      for (final it in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: it.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  it.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: it.highlightPrimary
                                      ? tokens.primary.soft
                                      : it.highlightSecondary
                                      ? tokens.secondary.soft
                                      : tokens.bgChip,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  it.phaseLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: it.highlightPrimary
                                        ? tokens.primary.text
                                        : it.highlightSecondary
                                        ? tokens.secondary.text
                                        : tokens.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                it.netPct != null
                                    ? '${it.pct}% · NE ${it.netPct}%'
                                    : (it.receptorR < 0.98
                                          ? '${it.pct}% · R${(it.receptorR * 100).round()}%'
                                          : '${it.pct}%'),
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 12.5,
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
              child: ClipRect(
                child: Stack(
                  clipBehavior: Clip.hardEdge,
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
                            bottom: BorderSide(
                              color: t.secondary.base,
                              width: 2,
                            ),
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
    final n = math.min(times.length, intensities.length);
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
    final p = Path();
    var started = false;
    void addPoint(int idx) {
      final x = ((times[idx] - minH) / span) * size.width;
      final y =
          size.height - 2 - intensities[idx].clamp(0.0, 1.0) * (size.height - 4);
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
