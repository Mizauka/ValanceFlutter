import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import 'chart_export.dart';
import 'pk_chart_painter.dart';

enum PkTimeWindow { day, h48, week, month, all }

class _PkTelemetryItem {
  const _PkTelemetryItem({
    required this.name,
    required this.color,
    required this.unit,
    required this.displayVal,
    required this.y,
  });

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
    this.onWindowChanged,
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
  final ValueChanged<PkTimeWindow>? onWindowChanged;

  @override
  State<ValencePkChart> createState() => _ValencePkChartState();
}

class _ValencePkChartState extends State<ValencePkChart> {
  static const List<PkTimeWindow> _defaultWindows = [
    PkTimeWindow.day,
    PkTimeWindow.week,
    PkTimeWindow.month,
    PkTimeWindow.all,
  ];

  late PkTimeWindow _timeWindow;
  (double, double)? _customRange;
  int _lastRawCount = 0;

  List<SimulationOutput>? _cachedRawResults;
  Map<String, CalibrationBand>? _cachedBandsMap;
  List<LabResult>? _cachedLabs;
  List<Color>? _cachedColors;
  VlLocale? _cachedLocale;
  (double, double)? _cachedFixedRange;
  ({List<PkPreparedSeries> series, double yMax, String anchorUnit})?
  _cachedPrepared;

  @override
  void initState() {
    super.initState();
    final opts = widget.windowOptions ?? _defaultWindows;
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
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.feelings,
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
            final cb = widget.onWindowChanged;
            if (cb != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) cb(PkTimeWindow.all);
              });
            }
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
        final allowedWindows = widget.windowOptions ?? _defaultWindows;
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
                VlChartToolbarBar<PkTimeWindow>(
                  value: activeWindow,
                  options: [
                    for (final w in allowedWindows)
                      VlSegmentOption(value: w, label: _windowLabel(w, msg)),
                  ],
                  onWindowChanged: (w) {
                    setState(() {
                      _timeWindow = w;
                      _customRange = null;
                    });
                    widget.onWindowChanged?.call(w);
                  },
                  actionTone: VlIconButtonTone.primary,
                  isZoomed: isZoomed && seriesList.isNotEmpty,
                  hasSeries: seriesList.isNotEmpty,
                  resetTooltip: msg.valenceChart.resetViewTitle,
                  refreshTooltip: msg.valenceChart.refreshTitle,
                  exportTooltip: msg.valenceChart.exportTitle,
                  exportItems: [
                    VlMenuAction(id: 'csv', label: msg.valenceChart.exportCsv),
                    VlMenuAction(
                      id: 'json',
                      label: msg.valenceChart.exportJson,
                    ),
                    VlMenuAction(id: 'txt', label: msg.valenceChart.exportTxt),
                  ],
                  onReset: () => setState(() => _customRange = null),
                  onRefresh: () {
                    ctrl.engine.refreshSimulation();
                    ctrl.toast.show(
                      msg.valenceChart.refreshedToast,
                      tone: VlToastTone.success,
                    );
                  },
                  onExport: (fmt) => _exportData(ctrl, fmt),
                )
              else if (widget.compactTitle != null ||
                  (isZoomed && seriesList.isNotEmpty))
                VlChartCompactHeader(
                  compactTitle: widget.compactTitle,
                  showReset: isZoomed && seriesList.isNotEmpty,
                  resetTooltip: msg.valenceChart.resetViewTitle,
                  resetTone: VlIconButtonTone.primary,
                  onReset: () => setState(() => _customRange = null),
                ),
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
                Semantics(
                  container: true,
                  label: _buildSemanticsLabel(
                    seriesList,
                    activeWindow,
                    nowH,
                    msg,
                  ),
                  child: VlChartInteractiveStage(
                  stageH: stageH,
                  minPlotH: 110.0,
                  padLeft: isMobile ? 48.0 : 58.0,
                  padRight: isMobile ? 12.0 : 18.0,
                  padTop: 26.0,
                  padBottom: isMobile ? 24.0 : 26.0,
                  isMobile: isMobile,
                  viewRange: viewRange,
                  maxZoomSpanHours: 24.0 * 365.0,
                  onCustomRangeChanged: (next) =>
                      setState(() => _customRange = next),
                  onResetZoom: () => setState(() => _customRange = null),
                  painterBuilder: (m) => PkChartPainter(
                    tokens: t,
                    series: seriesList,
                    yMax: yMax,
                    anchorUnit: anchorUnit,
                    viewRange: m.viewRange,
                    nowH: nowH,
                    nowLabel: msg.valenceChart.nowLabel,
                    padLeft: m.padLeft,
                    padRight: m.padRight,
                    padTop: m.padTop,
                    padBottom: m.padBottom,
                    isMobile: m.isNarrowChart,
                    monthTick: msg.valenceChart.monthTick,
                    hrtBands: _resolveHrtBands(ctrl: ctrl, series: seriesList),
                    doseTicksX: _collectDoseTicks(
                      ctrl: ctrl,
                      viewRange: m.viewRange,
                      mapX: m.mapX,
                    ),
                    feelingMarkers: _collectFeelingMarkers(
                      ctrl: ctrl,
                      tokens: t,
                      viewRange: m.viewRange,
                      mapX: m.mapX,
                    ),
                  ),
                  hoverOverlayBuilder: (m, hoverT) =>
                      _buildHoverOverlay(ctrl, t, m, hoverT, seriesList, yMax),
                ),
                ),
                if (widget.showScrubber)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                    child: VlTooltip(
                      message: msg.valenceChart.scrubberTitle,
                      child: VlChartOverviewScrubber(
                        tokens: t,
                        accent: t.primary,
                        fullExtent: extent,
                        viewRange: viewRange,
                        previewTimes: seriesList.first.timeH,
                        previewValues: seriesList.first.raw,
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

  String _buildSemanticsLabel(
    List<PkPreparedSeries> seriesList,
    PkTimeWindow window,
    double nowH,
    TvpMessages msg,
  ) {
    final parts = <String>[];
    for (final s in seriesList.take(4)) {
      final values = s.calibrated ?? s.raw;
      final inv = s.factor > 0 ? (1.0 / s.factor) : 1.0;
      var peak = 0.0;
      for (final v in values) {
        if (v > peak) peak = v;
      }
      final cur = (interpolateConcentration(s.timeH, values, nowH) ?? 0.0) * inv;
      parts.add(
        '${s.displayName} ${formatConcentration(cur, s.nativeUnit)} '
        '(max ${formatConcentration(peak * inv, s.nativeUnit)})',
      );
    }
    return msg.workflow.pkChartLabel(
      _windowLabel(window, msg),
      parts.join('; '),
    );
  }

  Widget _buildHoverOverlay(
    ValenceAppController ctrl,
    VlThemeTokens t,
    VlChartStageMetrics m,
    double hoverT,
    List<PkPreparedSeries> seriesList,
    double yMax,
  ) {
    final hoverX = m.mapX(hoverT);
    double mapY(double val) {
      final ratio = (val / math.max(1e-9, yMax)).clamp(0.0, 1.08);
      return m.padTop + m.plotH * (1.0 - ratio);
    }

    final telemetry = <_PkTelemetryItem>[];
    for (final s in seriesList) {
      final rawVal = interpolateConcentration(s.timeH, s.raw, hoverT) ?? 0.0;
      final calVal = s.calibrated != null
          ? interpolateConcentration(s.timeH, s.calibrated!, hoverT)
          : null;
      final disp = calVal ?? rawVal;
      telemetry.add(
        _PkTelemetryItem(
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
              for (final item in telemetry)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VlChartTooltipDot(color: item.color),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        vlFormatChartValue(item.displayVal),
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (item.unit.isNotEmpty) ...[
                        const SizedBox(width: 3),
                        Text(
                          item.unit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.textMuted, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                ),
              ..._buildNearbyFeelingTooltipRows(ctrl, t, m, hoverT),
            ],
          ),
      ],
    );
  }

  String _windowLabel(PkTimeWindow w, TvpMessages msg) => switch (w) {
    PkTimeWindow.day => msg.valenceChart.winDay,
    PkTimeWindow.h48 => msg.effectChart.win48h,
    PkTimeWindow.week => msg.valenceChart.winWeek,
    PkTimeWindow.month => msg.valenceChart.winMonth,
    PkTimeWindow.all => msg.valenceChart.winAll,
  };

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

  double _peakInRange(
    List<double> timeH,
    List<double> values,
    (double, double)? range,
  ) {
    if (range == null) return vlArrayMax(values);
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

  ({List<PkPreparedSeries> series, double yMax, String anchorUnit})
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
        vlChartColorsEqual(_cachedColors, nextColors)) {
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
        series: const <PkPreparedSeries>[],
        yMax: 100.0,
        anchorUnit: '',
      );
      _saveCache(results, bands, labs, nextColors, locale, fixedRange, empty);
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
    var yMax = vlNiceCeil(anchorPeak * anchorPick.factor * 1.14);
    final list = <PkPreparedSeries>[];

    for (var idx = 0; idx < activeResults.length; idx++) {
      final r = activeResults[idx];
      final color = ctrl.colors.getSubstanceFlutterColor(
        resolveSubstanceColorKey(groupId: r.groupId, name: r.drugName),
      );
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
      final hasCi =
          band != null &&
          List.generate(
            band.ci95High.length,
            (j) => (band.ci95High[j] - band.ci95Low[j]).abs() > 1e-6,
          ).any((v) => v);

      final seriesMax = math.max(
        _peakInRange(r.timeH, raw, fixedRange),
        math.max(
          calibrated != null
              ? _peakInRange(r.timeH, calibrated, fixedRange)
              : 0.0,
          hasCi
              ? _peakInRange(r.timeH, band.ci68High, fixedRange) * f
              : 0.0,
        ),
      );
      if (seriesMax * 1.14 > yMax) {
        yMax = vlNiceCeil(seriesMax * 1.14);
      }

      final matchedLabs = <PkPreparedLabDot>[];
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
          PkPreparedLabDot(id: lab.id, timeH: lab.timeH, value: nativeVal * f),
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
        PkPreparedSeries(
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
          ci68Low: hasCi
              ? [for (final v in band.ci68Low) math.max(0.0, v * f)]
              : null,
          ci68High: hasCi
              ? [for (final v in band.ci68High) math.max(0.0, v * f)]
              : null,
          ci95Low: hasCi
              ? [for (final v in band.ci95Low) math.max(0.0, v * f)]
              : null,
          ci95High: hasCi
              ? [for (final v in band.ci95High) math.max(0.0, v * f)]
              : null,
          labs: matchedLabs,
        ),
      );
    }

    final anchorUnit = list.length == 1 ? list.first.unit : '';
    final out = (series: list, yMax: yMax, anchorUnit: anchorUnit);
    _saveCache(results, bands, labs, nextColors, locale, fixedRange, out);
    return out;
  }

  void _saveCache(
    List<SimulationOutput> results,
    Map<String, CalibrationBand> bands,
    List<LabResult> labs,
    List<Color> colors,
    VlLocale locale,
    (double, double)? fixedRange,
    ({List<PkPreparedSeries> series, double yMax, String anchorUnit}) out,
  ) {
    _cachedRawResults = results;
    _cachedBandsMap = bands;
    _cachedLabs = labs;
    _cachedColors = colors;
    _cachedLocale = locale;
    _cachedFixedRange = fixedRange;
    _cachedPrepared = out;
  }

  List<PkHrtBandRect> _resolveHrtBands({
    required ValenceAppController ctrl,
    required List<PkPreparedSeries> series,
  }) {
    final target = ctrl.prefs.activeHrtTarget;
    if (target == null) return const [];
    PkPreparedSeries? matched;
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
      PkHrtBandRect(
        label: msg.bandLow,
        minVal: conv(b.lowMin),
        maxVal: conv(b.lowMax),
        fill: const Color(0xFF0EA5E9),
      ),
      PkHrtBandRect(
        label: msg.bandMid,
        minVal: conv(b.midMin),
        maxVal: conv(b.midMax),
        fill: const Color(0xFF16A34A),
      ),
      PkHrtBandRect(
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

  List<PkFeelingMarker> _collectFeelingMarkers({
    required ValenceAppController ctrl,
    required VlThemeTokens tokens,
    required (double, double) viewRange,
    required double Function(double timeH) mapX,
  }) {
    if (ctrl.feelings.isEmpty) return const [];
    final out = <PkFeelingMarker>[];
    for (final entry in ctrl.feelings.entries) {
      if (entry.timeH < viewRange.$1 || entry.timeH > viewRange.$2) continue;
      out.add(
        PkFeelingMarker(
          x: mapX(entry.timeH),
          timeH: entry.timeH,
          color: vlQuadrantColor(entry.valence, entry.arousal, tokens),
          spread: entry.spread,
        ),
      );
      if (out.length >= 120) break;
    }
    return out;
  }

  List<Widget> _buildNearbyFeelingTooltipRows(
    ValenceAppController ctrl,
    VlThemeTokens t,
    VlChartStageMetrics m,
    double hoverT,
  ) {
    if (ctrl.feelings.isEmpty) return const [];
    final spanH = math.max(1.0, m.viewRange.$2 - m.viewRange.$1);
    final tolH = math.max(0.5, spanH * 0.035);
    final fMsg = ctrl.messages.feelings;
    final matched = ctrl.feelings.entries
        .where((e) => (e.timeH - hoverT).abs() <= tolH)
        .take(2)
        .toList();
    if (matched.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Container(height: 1, color: t.dividerHairline),
      ),
      for (final e in matched)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VlChartTooltipDot(
                color: vlQuadrantColor(e.valence, e.arousal, t),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${fMsg.zoneLabel(e.zone)}'
                  '${e.tags.isNotEmpty ? ' · ${e.tags.take(2).map(fMsg.tagLabel).join(', ')}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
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
    await saveOrCopyChartExport(
      filename: 'valence-pk-$date.$fmt',
      content: buf.toString(),
      toast: ctrl.toast,
      successMessage: msg.exportedToast(fmt.toUpperCase()),
    );
  }
}
