import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import 'chart_export.dart';
import 'effect_chart_painter.dart';

enum EffectWindow { day, h48, week, month, all }

/// Distinguishes acute subjective pharmacodynamic curves ([subjective]) from
/// steady-state receptor/transporter occupancy curves ([occupancy]) so each
/// renders with its own semantically isolated Y-axis, reference bands, and
/// default time horizon.
enum EffectChartKind { subjective, occupancy }

class _EffectTelemetry {
  const _EffectTelemetry({
    required this.name,
    required this.color,
    required this.pct,
    required this.receptorR,
    required this.phaseLabel,
    required this.y,
    this.highlightPrimary = false,
    this.highlightSecondary = false,
    this.netPct,
  });

  final String name;
  final Color color;
  final int pct;
  final double receptorR;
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

  final EffectChartKind kind;
  final (double, double)? fixedRange;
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
  int _lastSeriesCount = 0;

  List<EffectSeries>? _cachedRawList;
  List<Color>? _cachedColors;
  (double, double)? _cachedFixedRange;
  List<ColoredEffectSeries> _cachedColored = const [];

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
            ? msg.clinical.occupancyShortLabel
            : msg.effectChart.yAxisLabel;
        final viewRange =
            _customRange ?? widget.fixedRange ?? _computePreset(extent, nowH);
        final isZoomed = _customRange != null;
        final allowedWindows = widget.windowOptions ?? _defaultWindowOptions;
        final activeWindow = allowedWindows.contains(_timeWindow)
            ? _timeWindow
            : allowedWindows.first;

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
              if (widget.showToolbar)
                VlChartToolbarBar<EffectWindow>(
                  value: activeWindow,
                  options: [
                    for (final w in allowedWindows)
                      VlSegmentOption(value: w, label: _windowLabel(w, msg)),
                  ],
                  onWindowChanged: (w) => setState(() {
                    _timeWindow = w;
                    _customRange = null;
                  }),
                  actionTone: VlIconButtonTone.secondary,
                  isZoomed: isZoomed && colored.isNotEmpty,
                  hasSeries: colored.isNotEmpty,
                  resetTooltip: msg.effectChart.resetViewTitle,
                  exportTooltip: msg.effectChart.exportTitle,
                  exportItems: [
                    VlMenuAction(id: 'csv', label: msg.effectChart.exportCsv),
                    VlMenuAction(id: 'json', label: msg.effectChart.exportJson),
                  ],
                  onReset: () => setState(() => _customRange = null),
                  onRefresh: () {
                    ctrl.engine.refreshSimulation();
                    ctrl.toast.show(
                      msg.effectChart.refreshedToast,
                      tone: VlToastTone.success,
                    );
                  },
                  onExport: (fmt) => _exportEffects(ctrl, fmt),
                )
              else if (widget.compactTitle != null ||
                  (isZoomed && colored.isNotEmpty))
                VlChartCompactHeader(
                  compactTitle: widget.compactTitle,
                  showReset: isZoomed && colored.isNotEmpty,
                  resetTooltip: msg.effectChart.resetViewTitle,
                  resetTone: VlIconButtonTone.secondary,
                  onReset: () => setState(() => _customRange = null),
                ),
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
                Semantics(
                  container: true,
                  label: _buildSemanticsLabel(
                    colored,
                    activeWindow,
                    nowH,
                    applyTolerance,
                    ctrl.locale.locale,
                    msg,
                  ),
                  child: VlChartInteractiveStage(
                  stageH: stageH,
                  minPlotH: 96.0,
                  padLeft: isMobile ? 48.0 : 56.0,
                  padRight: isMobile ? 14.0 : 20.0,
                  padTop: isMobile ? 26.0 : 28.0,
                  padBottom: isMobile ? 24.0 : 26.0,
                  isMobile: isMobile,
                  viewRange: viewRange,
                  maxZoomSpanHours: isOcc ? 24.0 * 180.0 : 24.0 * 60.0,
                  onCustomRangeChanged: (next) =>
                      setState(() => _customRange = next),
                  onResetZoom: () => setState(() => _customRange = null),
                  painterBuilder: (m) => EffectChartPainter(
                    tokens: t,
                    series: colored,
                    therapeuticBands: _resolveTherapeuticBands(
                      ctrl: ctrl,
                      series: colored,
                    ),
                    viewRange: m.viewRange,
                    nowH: nowH,
                    nowLabel: msg.effectChart.nowLabel,
                    yAxisLabel: yAxisLabel,
                    padLeft: m.padLeft,
                    padRight: m.padRight,
                    padTop: m.padTop,
                    padBottom: m.padBottom,
                    isMobile: m.isNarrowChart,
                    applyTolerance: applyTolerance,
                    monthTick: msg.valenceChart.monthTick,
                  ),
                  hoverOverlayBuilder: (m, hoverT) => _buildHoverOverlay(
                    t,
                    ctrl,
                    msg,
                    m,
                    hoverT,
                    colored,
                    applyTolerance: applyTolerance,
                  ),
                ),
                ),
                if (widget.showScrubber)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                    child: VlTooltip(
                      message: msg.effectChart.scrubberTitle,
                      child: VlChartOverviewScrubber(
                        tokens: t,
                        accent: t.secondary,
                        fullExtent: extent,
                        viewRange: viewRange,
                        previewTimes: colored.first.series.timeH,
                        previewValues: applyTolerance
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

  String _buildSemanticsLabel(
    List<ColoredEffectSeries> colored,
    EffectWindow window,
    double nowH,
    bool applyTolerance,
    VlLocale loc,
    TvpMessages msg,
  ) {
    final parts = <String>[];
    for (final item in colored.take(4)) {
      final s = item.series;
      final name = getDrugPrimaryNameFromParts(
        drugId: s.drugId,
        name: s.name,
        zhName: s.zhName,
        locale: loc,
      );
      final curPct =
          (s.interpolateIntensity(nowH, applyTolerance: applyTolerance) * 100)
              .round();
      final vals = applyTolerance
          ? s.intensity
          : (s.rawIntensity.isNotEmpty ? s.rawIntensity : s.intensity);
      var peak = 0.0;
      for (final v in vals) {
        if (v > peak) peak = v;
      }
      final peakPct = (peak * 100).round();
      parts.add('$name $curPct% (max $peakPct%)');
    }
    return msg.workflow.effectChartLabel(
      _windowLabel(window, msg),
      parts.join('; '),
    );
  }

  Widget _buildHoverOverlay(
    VlThemeTokens t,
    ValenceAppController ctrl,
    TvpMessages msg,
    VlChartStageMetrics m,
    double hoverT,
    List<ColoredEffectSeries> colored, {
    required bool applyTolerance,
  }) {
    final hoverX = m.mapX(hoverT);
    double mapY(double intensity) =>
        m.padTop + m.plotH * (1.0 - intensity.clamp(0.0, 1.06));
    final loc = ctrl.locale.locale;

    final telemetry = <_EffectTelemetry>[];
    for (final cs in colored) {
      final s = cs.series;
      final tolState = s.isMergedTarget
          ? (s.memberDrugIds.isNotEmpty
                ? ctrl.engine.toleranceStateFor(s.memberDrugIds.first)
                : null)
          : ctrl.engine.toleranceStateFor(s.drugId);
      final rVal = tolState != null
          ? tolState.interpolateReceptorR(hoverT)
          : s.interpolateReceptorR(hoverT);
      final intensity = s.interpolateIntensity(
        hoverT,
        applyTolerance: applyTolerance,
      );
      final netOcc = s.secondaryOccupancy.isNotEmpty
          ? s.interpolateSecondaryOccupancy(hoverT)
          : 0.0;
      final phase = s.phaseAt(hoverT, applyTolerance: applyTolerance);

      String phaseLabel;
      var highlightPrimary = phase == EffectPhase.peak;
      var highlightSecondary = false;
      if (s.pdMode == PdMode.occupancy &&
          phase != EffectPhase.over &&
          phase != EffectPhase.upcoming) {
        final zone = evaluateMaintenanceEffectZone(
          intensity,
          low: s.therapeuticLow ?? kSertTherapeuticLow,
          high: s.therapeuticHigh ?? kSertTherapeuticHigh,
        );
        highlightPrimary = zone == TherapeuticZoneStatus.above;
        highlightSecondary = zone == TherapeuticZoneStatus.inRange;
        phaseLabel = msg.clinical.therapeuticZoneLabel(zone);
      } else if (s.cautionLevel != null && intensity >= s.cautionLevel!) {
        highlightPrimary = true;
        phaseLabel = msg.clinical.highRiskBadgeLabel;
      } else {
        phaseLabel = getLocalizedEffectPhaseLabel(phase, loc);
      }

      final displayName = s.isMergedTarget
          ? msg.clinical.targetGroupLabel(s.targetGroup)
          : getDrugPrimaryNameFromParts(
              drugId: s.drugId,
              name: s.name,
              zhName: s.zhName,
              locale: loc,
            );
      telemetry.add(
        _EffectTelemetry(
          name: displayName,
          color: cs.color,
          pct: (intensity * 100).round(),
          receptorR: (applyTolerance && s.pdMode != PdMode.occupancy)
              ? rVal
              : 1.0,
          phaseLabel: phaseLabel,
          y: mapY(intensity),
          highlightPrimary: highlightPrimary,
          highlightSecondary: highlightSecondary,
          netPct: netOcc >= 0.20 ? (netOcc * 100).round() : null,
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            size: Size(m.chartW, m.stageH),
            painter: VlChartHoverCrosshairPainter(
              tokens: t,
              padTop: m.padTop,
              baseY: m.baseY,
              hoverX: hoverX,
              dots: [
                for (final item in telemetry)
                  VlChartHoverDot(color: item.color, y: item.y),
              ],
            ),
          ),
        ),
        if (telemetry.isNotEmpty)
          VlChartTooltipShell(
            tokens: t,
            hoverX: hoverX,
            chartWidth: m.chartW,
            padLeft: m.padLeft,
            padTop: m.padTop,
            isMobile: m.isNarrowChart,
            timeLabel: formatCompactDateTimeFromHours(hoverT),
            rows: [
              for (final it in telemetry)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VlChartTooltipDot(color: it.color),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          it.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          color: it.highlightPrimary
                              ? t.primary.soft
                              : it.highlightSecondary
                              ? t.secondary.soft
                              : t.bgChip,
                          child: Text(
                            it.phaseLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: it.highlightPrimary
                                  ? t.primary.text
                                  : it.highlightSecondary
                                  ? t.secondary.text
                                  : t.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          it.netPct != null
                              ? '${it.pct}% · NE ${it.netPct}%'
                              : (it.receptorR < 0.98
                                    ? '${it.pct}% · R${(it.receptorR * 100).round()}%'
                                    : '${it.pct}%'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  String _windowLabel(EffectWindow w, TvpMessages msg) => switch (w) {
    EffectWindow.day => msg.effectChart.winDay,
    EffectWindow.h48 => msg.effectChart.win48h,
    EffectWindow.week => msg.effectChart.winWeek,
    EffectWindow.month => msg.valenceChart.winMonth,
    EffectWindow.all => msg.effectChart.winAll,
  };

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

  List<ColoredEffectSeries> _resolveColored(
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
    final nextColors = [for (final s in chartSeries) _colorForSeries(ctrl, s)];
    if (identical(sourceKey, _cachedRawList) &&
        _cachedFixedRange == fixedRange &&
        vlChartColorsEqual(_cachedColors, nextColors)) {
      return _cachedColored;
    }
    _cachedRawList = sourceKey;
    _cachedFixedRange = fixedRange;
    _cachedColors = nextColors;
    _cachedColored = [
      for (var i = 0; i < chartSeries.length; i++)
        ColoredEffectSeries(series: chartSeries[i], color: nextColors[i]),
    ];
    return _cachedColored;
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

  List<EffectBandRect> _resolveTherapeuticBands({
    required ValenceAppController ctrl,
    required List<ColoredEffectSeries> series,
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
      return [
        EffectBandRect(
          label: msg.bandLow,
          minVal: 0.0,
          maxVal: low,
          fill: const Color(0xFF0EA5E9),
        ),
        EffectBandRect(
          label: getTvpMessages(loc).clinical.therapeuticWindowLabel,
          minVal: low,
          maxVal: high,
          fill: const Color(0xFF16A34A),
        ),
        EffectBandRect(
          label: msg.bandHigh,
          minVal: high,
          maxVal: 1.0,
          fill: const Color(0xFFD97706),
          drawTopLine: false,
        ),
      ];
    }

    double? cautionLevel;
    for (final cs in series) {
      if (cs.series.cautionLevel != null) {
        cautionLevel = cs.series.cautionLevel;
        break;
      }
    }
    if (cautionLevel == null) return const [];
    final pct = (cautionLevel * 100).round();
    return [
      EffectBandRect(
        label: getTvpMessages(loc).clinical.cautionThresholdLabel(pct),
        minVal: cautionLevel,
        maxVal: 1.0,
        fill: const Color(0xFFDC2626),
        drawTopLine: false,
      ),
      EffectBandRect(
        label: '',
        minVal: 0.0,
        maxVal: cautionLevel,
        fill: const Color(0xFFDC2626),
        drawTopLine: true,
      ),
    ];
  }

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
    await saveOrCopyChartExport(
      filename: '$prefix-$date.$fmt',
      content: buf.toString(),
      toast: ctrl.toast,
      successMessage: msg.exportedToast(fmt.toUpperCase()),
    );
  }
}
