import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import 'chart_canvas_utils.dart';

/// Resolved layout metrics handed to chart painters & hover overlay builders.
class ChartStageMetrics {
  const ChartStageMetrics({
    required this.chartW,
    required this.stageH,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.plotW,
    required this.plotH,
    required this.isNarrowChart,
    required this.viewRange,
  });

  final double chartW;
  final double stageH;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final double plotW;
  final double plotH;
  final bool isNarrowChart;
  final (double, double) viewRange;

  double get baseY => padTop + plotH;

  double mapX(double timeH) {
    final span = math.max(1e-6, viewRange.$2 - viewRange.$1);
    return padLeft + ((timeH - viewRange.$1) / span) * plotW;
  }
}

/// Compact header rendered when `showToolbar == false` and either a compact
/// title or reset-zoom button is visible.
class ChartCompactHeader extends StatelessWidget {
  const ChartCompactHeader({
    super.key,
    required this.compactTitle,
    required this.showReset,
    required this.resetTooltip,
    required this.resetTone,
    required this.onReset,
  });

  final String? compactTitle;
  final bool showReset;
  final String resetTooltip;
  final VlIconButtonTone resetTone;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: scale.panePad, vertical: 6),
          child: Row(
            children: [
              if (compactTitle != null)
                Expanded(
                  child: Text(
                    compactTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (showReset)
                VlIconButton(
                  icon: 'reset',
                  size: VlIconButtonSize.sm,
                  tone: resetTone,
                  morphOnHover: true,
                  tooltip: resetTooltip,
                  onPressed: onReset,
                ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: t.dividerHairline),
      ],
    );
  }
}

/// Shared toolbar bar with time-window segmented control + reset/refresh/export
/// buttons.
class ChartToolbarBar<T> extends StatelessWidget {
  const ChartToolbarBar({
    super.key,
    required this.value,
    required this.options,
    required this.onWindowChanged,
    required this.actionTone,
    required this.isZoomed,
    required this.hasSeries,
    required this.resetTooltip,
    this.refreshTooltip,
    required this.exportTooltip,
    required this.exportItems,
    required this.onReset,
    required this.onRefresh,
    required this.onExport,
  });

  final T value;
  final List<VlSegmentOption<T>> options;
  final ValueChanged<T> onWindowChanged;
  final VlIconButtonTone actionTone;
  final bool isZoomed;
  final bool hasSeries;
  final String resetTooltip;
  final String? refreshTooltip;
  final String exportTooltip;
  final List<VlMenuAction> exportItems;
  final VoidCallback onReset;
  final VoidCallback onRefresh;
  final ValueChanged<String> onExport;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: scale.panePad, vertical: 5),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VlSegmentedControl<T>(
                value: value,
                surface: VlSegmentSurface.activity,
                options: options,
                onChanged: onWindowChanged,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isZoomed) ...[
                    VlIconButton(
                      icon: 'reset',
                      size: VlIconButtonSize.sm,
                      tone: actionTone,
                      morphOnHover: true,
                      tooltip: resetTooltip,
                      onPressed: onReset,
                    ),
                    const SizedBox(width: 6),
                  ],
                  VlIconButton(
                    icon: 'refresh',
                    size: VlIconButtonSize.sm,
                    tone: actionTone,
                    morphOnHover: true,
                    tooltip: refreshTooltip,
                    onPressed: onRefresh,
                  ),
                  const SizedBox(width: 6),
                  VlDropdown(
                    align: VlFlyoutAlign.right,
                    items: exportItems,
                    onSelected: (fmt) {
                      if (hasSeries) onExport(fmt);
                    },
                    child: VlTooltip(
                      message: exportTooltip,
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
        ),
        Divider(height: 1, thickness: 1, color: t.dividerHairline),
      ],
    );
  }
}

/// Shared interactive time-series chart canvas container supporting wheel zoom,
/// pinch zoom, desktop drag pan, desktop mouse hover, mobile touch scrub, and
/// double-tap reset.
class ChartInteractiveStage extends StatefulWidget {
  const ChartInteractiveStage({
    super.key,
    required this.stageH,
    required this.minPlotH,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.isMobile,
    required this.viewRange,
    required this.maxZoomSpanHours,
    required this.onCustomRangeChanged,
    required this.onResetZoom,
    required this.painterBuilder,
    required this.hoverOverlayBuilder,
  });

  final double stageH;
  final double minPlotH;
  final double padLeft;
  final double padRight;
  final double padTop;
  final double padBottom;
  final bool isMobile;
  final (double, double) viewRange;
  final double maxZoomSpanHours;
  final ValueChanged<(double, double)> onCustomRangeChanged;
  final VoidCallback onResetZoom;
  final CustomPainter Function(ChartStageMetrics metrics) painterBuilder;
  final Widget Function(ChartStageMetrics metrics, double hoverT)
  hoverOverlayBuilder;

  @override
  State<ChartInteractiveStage> createState() => _ChartInteractiveStageState();
}

class _ChartInteractiveStageState extends State<ChartInteractiveStage> {
  final ValueNotifier<double?> _hoverTimeH = ValueNotifier(null);
  bool _isPanning = false;
  double _panStartX = 0;
  (double, double) _panStartRange = (0, 1);
  double _pinchStartSpan = 1;
  (double, double) _pinchStartRange = (0, 1);

  @override
  void dispose() {
    _hoverTimeH.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final chartW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 720.0;
        final isNarrowChart = widget.isMobile || chartW < 460.0;
        final effPadLeft = isNarrowChart ? 46.0 : widget.padLeft;
        final effPadRight = isNarrowChart ? 10.0 : widget.padRight;
        final plotW = math.max(120.0, chartW - effPadLeft - effPadRight);
        final plotH = math.max(
          widget.minPlotH,
          widget.stageH - widget.padTop - widget.padBottom,
        );
        final metrics = ChartStageMetrics(
          chartW: chartW,
          stageH: widget.stageH,
          padLeft: effPadLeft,
          padRight: effPadRight,
          padTop: widget.padTop,
          padBottom: widget.padBottom,
          plotW: plotW,
          plotH: plotH,
          isNarrowChart: isNarrowChart,
          viewRange: widget.viewRange,
        );

        void updateHover(double localX) {
          _hoverTimeH.value = chartXToTimeH(
            localX,
            effPadLeft,
            plotW,
            widget.viewRange,
          );
        }

        return VlGestureIgnoreZone(
          child: Listener(
            onPointerUp: (e) {
              if (e.kind != PointerDeviceKind.mouse) _hoverTimeH.value = null;
            },
            onPointerCancel: (e) {
              if (e.kind != PointerDeviceKind.mouse) _hoverTimeH.value = null;
            },
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) {
                widget.onCustomRangeChanged(
                  computeWheelZoomRange(
                    deltaY: e.scrollDelta.dy,
                    localX: e.localPosition.dx,
                    padLeft: effPadLeft,
                    plotW: plotW,
                    viewRange: widget.viewRange,
                    maxSpanHours: widget.maxZoomSpanHours,
                  ),
                );
              }
            },
            child: MouseRegion(
              cursor: _isPanning
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.precise,
              onHover: (e) {
                if (!_isPanning) updateHover(e.localPosition.dx);
              },
              onExit: (_) {
                if (!_isPanning) _hoverTimeH.value = null;
              },
              child: GestureDetector(
                onDoubleTap: widget.onResetZoom,
                onTapDown: (d) {
                  if (widget.isMobile) updateHover(d.localPosition.dx);
                },
                onTapUp: (_) {
                  if (widget.isMobile) _hoverTimeH.value = null;
                },
                onTapCancel: () {
                  if (widget.isMobile) _hoverTimeH.value = null;
                },
                onScaleStart: (d) {
                  if (d.pointerCount >= 2) {
                    _pinchStartSpan = widget.viewRange.$2 - widget.viewRange.$1;
                    _pinchStartRange = widget.viewRange;
                  } else if (widget.isMobile) {
                    updateHover(d.localFocalPoint.dx);
                  } else {
                    setState(() {
                      _isPanning = true;
                      _panStartX = d.localFocalPoint.dx;
                      _panStartRange = widget.viewRange;
                    });
                  }
                },
                onScaleUpdate: (d) {
                  if (d.pointerCount >= 2) {
                    final scaleVal = d.horizontalScale.abs() > 0.05
                        ? d.horizontalScale
                        : d.scale;
                    final nextSpan = (_pinchStartSpan / math.max(0.2, scaleVal))
                        .clamp(2.0, widget.maxZoomSpanHours);
                    final mid = (_pinchStartRange.$1 + _pinchStartRange.$2) / 2;
                    widget.onCustomRangeChanged((
                      mid - nextSpan / 2.0,
                      mid + nextSpan / 2.0,
                    ));
                  } else if (widget.isMobile) {
                    updateHover(d.localFocalPoint.dx);
                  } else if (_isPanning) {
                    final dx = d.localFocalPoint.dx - _panStartX;
                    final span = _panStartRange.$2 - _panStartRange.$1;
                    final shiftH = -(dx / plotW) * span;
                    widget.onCustomRangeChanged((
                      _panStartRange.$1 + shiftH,
                      _panStartRange.$2 + shiftH,
                    ));
                  }
                },
                onScaleEnd: (_) {
                  if (_isPanning) setState(() => _isPanning = false);
                  if (widget.isMobile) _hoverTimeH.value = null;
                },
                child: Container(
                  width: chartW,
                  height: widget.stageH,
                  color: t.bgBase,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          size: Size(chartW, widget.stageH),
                          painter: widget.painterBuilder(metrics),
                        ),
                      ),
                      ValueListenableBuilder<double?>(
                        valueListenable: _hoverTimeH,
                        builder: (context, hoverT, _) {
                          if (hoverT == null ||
                              hoverT < widget.viewRange.$1 ||
                              hoverT > widget.viewRange.$2) {
                            return const SizedBox.shrink();
                          }
                          return widget.hoverOverlayBuilder(metrics, hoverT);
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
    );
  }
}
