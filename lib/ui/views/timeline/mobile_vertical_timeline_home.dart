import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';
import '../../../state/workbench_store.dart';
import '../../widgets/plan_apply_time_dialog.dart';
import '../curve/curve_kpi_widgets.dart';
import '../dose_form_widgets.dart';
import 'vertical_timeline_cards.dart';
import 'vertical_timeline_model.dart';
import 'vertical_timeline_painter.dart';

/// Piru-inspired mobile Vertical Timeline Home view built in Valence's design
/// system:
/// - Chronological top-to-bottom axis (scroll UP for past, DOWN for future),
///   seamlessly auto-extending in both directions with zero "Load more" button.
/// - Default `1D` density auto-fits 24h (`now - 12h .. • Now .. now + 12h`)
///   inside the unobstructed viewport with `• Now` aligned to the center
///   Viewing Axis.
/// - Horizontal scale legend aligned above the time gutter, curve rail
///   (`0% · 50% · 100%` or peak conc), and card area.
/// - Stationary center Viewing Axis that merges cleanly into `• Now` when
///   aligned, plus an edge-docking `• Now` pill button that tracks `Now`'s
///   exact Y and clamps to the top (`↑ Now`) or bottom (`↓ Now`) when off-screen.
/// - Sticky previous dose card that docks at the viewport top whenever no
///   natural dose card occupies the screen, streaming live PK/PD readouts for
///   the Viewing Axis timestamp until scrolled up to its true timestamp where
///   it hands off seamlessly (`0px` jump) back onto the timeline.
class MobileVerticalTimelineHome extends StatefulWidget {
  const MobileVerticalTimelineHome({
    super.key,
    required this.dockBottomPad,
    this.nowProvider,
  });

  final double dockBottomPad;
  final DateTime Function()? nowProvider;

  @override
  State<MobileVerticalTimelineHome> createState() =>
      _MobileVerticalTimelineHomeState();
}

class _MobileVerticalTimelineHomeState
    extends State<MobileVerticalTimelineHome> {
  static const double _canvasTopPad = 16.0;
  static const double _canvasBottomPad = 24.0;
  static const double _axisBarHeight = 26.0;
  static const double _stickyCardTopPad = 8.0;
  static const double _edgeExtendThresholdPx = 360.0;
  static const double _maxFutureSpanH = 30.0 * 24.0;
  static const double _nowAlignTolerancePx = 8.0;

  TimelineTrackMode _mode = TimelineTrackMode.combined;
  TimelineZoomPreset _selectedPreset = TimelineZoomPreset.day;
  double? _customPxPerHour;
  double _pinchStartPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double? _pinchStartDist;
  final Map<int, Offset> _activePointers = <int, Offset>{};

  double _pastSpanH = TimelineZoomPreset.day.initialPastH;
  double _futureSpanH = TimelineZoomPreset.day.initialFutureH;
  double? _scrubEpochH;

  ScrollController? _scrollCtrl;
  bool _didInitialCenter = false;
  bool _initialCenterScheduled = false;
  bool _extendingEdge = false;

  // High-frequency scroll-driven notifiers (zero full-tree rebuilds on scroll!)
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(
    0.0,
  );
  final ValueNotifier<String?> _dockedSessionIdNotifier =
      ValueNotifier<String?>(null);

  // Latest layout snapshot for pinch/zoom anchor preservation & overlay sync
  double _lastNowH = 0.0;
  double _lastTopEpochH = 0.0;
  double _lastPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double _lastUnobstructedH = 500.0;
  bool _lastCompact = false;
  List<TimelineSessionGroup> _lastAllSessions = const [];
  Map<String, double> _lastPlacedTopYById = const {};

  @override
  void dispose() {
    _scrollOffsetNotifier.dispose();
    _dockedSessionIdNotifier.dispose();
    super.dispose();
  }

  double _effectivePxPerHour(double unobstructedH) =>
      _customPxPerHour ?? zoomPresetPxPerHour(_selectedPreset, unobstructedH);

  double _naturalCanvasTopYOf(TimelineSessionGroup s) {
    final placed = _lastPlacedTopYById[s.id];
    if (placed != null) return placed;
    return _canvasTopPad +
        (s.anchorEpochH - _lastTopEpochH) * _lastPxPerHour -
        22.0;
  }

  void _syncDockedSessionId(double scrollOffset) {
    if (_lastCompact || _lastAllSessions.isEmpty) {
      if (_dockedSessionIdNotifier.value != null) {
        _dockedSessionIdNotifier.value = null;
      }
      return;
    }
    final docked = selectDockedPreviousSession(
      allSessions: _lastAllSessions,
      naturalViewportYOf: (s) => _naturalCanvasTopYOf(s) - scrollOffset,
      estimateHeightOf: (s) =>
          TimelineSessionCard.estimateHeight(s.doses.length),
      unobstructedH: _lastUnobstructedH,
      stickyTopPad: _stickyCardTopPad,
    );
    final nextId = docked?.session.id;
    if (_dockedSessionIdNotifier.value != nextId) {
      _dockedSessionIdNotifier.value = nextId;
    }
  }

  double _currentCenterEpochH() {
    final sc = _scrollCtrl;
    final offset = (sc != null && sc.hasClients)
        ? sc.offset
        : _scrollOffsetNotifier.value;
    return _lastTopEpochH +
        (offset + _lastUnobstructedH * 0.5 - _canvasTopPad) /
            math.max(_lastPxPerHour, 0.5);
  }

  void _applyScaleAroundAnchor({
    required double nextPxPerHour,
    TimelineZoomPreset? nextPreset,
    bool clearCustom = false,
  }) {
    final sc = _scrollCtrl;
    final anchorH = _currentCenterEpochH();
    final preset =
        nextPreset ??
        nearestZoomPreset(
          nextPxPerHour,
          unobstructedViewportH: _lastUnobstructedH,
        );
    final nextPastSpan = math.max(_pastSpanH, preset.initialPastH);
    final nextFutureSpan = math.max(_futureSpanH, preset.initialFutureH);
    final nextTopEpochH = _lastNowH - nextPastSpan;
    final nextCenterY =
        _canvasTopPad + (anchorH - nextTopEpochH) * nextPxPerHour;
    final nextPixels = math.max(0.0, nextCenterY - _lastUnobstructedH * 0.5);

    if (sc != null && sc.hasClients) {
      sc.position.correctPixels(nextPixels);
      _scrollOffsetNotifier.value = nextPixels;
    }

    setState(() {
      _selectedPreset = preset;
      _customPxPerHour = clearCustom ? null : nextPxPerHour;
      _pastSpanH = nextPastSpan;
      _futureSpanH = nextFutureSpan;
      _scrubEpochH = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cur = (_scrollCtrl?.hasClients ?? false)
          ? _scrollCtrl!.offset
          : _scrollOffsetNotifier.value;
      _scrollOffsetNotifier.value = cur;
      _syncDockedSessionId(cur);
    });
  }

  void _selectZoomPreset(TimelineZoomPreset preset) {
    final nextPx = zoomPresetPxPerHour(preset, _lastUnobstructedH);
    _applyScaleAroundAnchor(
      nextPxPerHour: nextPx,
      nextPreset: preset,
      clearCustom: true,
    );
  }

  void _cycleZoomPreset() {
    final current = _customPxPerHour == null
        ? _selectedPreset
        : nearestZoomPreset(
            _customPxPerHour!,
            unobstructedViewportH: _lastUnobstructedH,
          );
    final all = TimelineZoomPreset.values;
    final next = all[(all.indexOf(current) + 1) % all.length];
    _selectZoomPreset(next);
  }

  void _jumpToNow() {
    final sc = _scrollCtrl;
    if (sc == null || !sc.hasClients) return;
    final nowY = _canvasTopPad + (_lastNowH - _lastTopEpochH) * _lastPxPerHour;
    final target = (nowY - _lastUnobstructedH * 0.5).clamp(
      0.0,
      sc.position.maxScrollExtent,
    );
    unawaited(
      sc.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: VlMotion.decel,
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.position;
    if (_activePointers.length == 2) {
      final pts = _activePointers.values.toList(growable: false);
      _pinchStartDist = (pts[0] - pts[1]).distance;
      _pinchStartPxPerHour = _lastPxPerHour;
      setState(() {});
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.position;
    final startDist = _pinchStartDist;
    if (_activePointers.length >= 2 && startDist != null && startDist > 12.0) {
      final pts = _activePointers.values.toList(growable: false);
      final dist = (pts[0] - pts[1]).distance;
      final next = (_pinchStartPxPerHour * (dist / startDist)).clamp(
        kTimelineMinPxPerHour,
        kTimelineMaxPxPerHour,
      );
      if ((next - _lastPxPerHour).abs() > 0.25) {
        _applyScaleAroundAnchor(nextPxPerHour: next);
      }
    }
  }

  void _handlePointerEnd(int pointer) {
    final wasPinching = _activePointers.length >= 2;
    _activePointers.remove(pointer);
    if (_activePointers.length < 2) {
      _pinchStartDist = null;
      if (wasPinching) {
        setState(() {});
      }
    }
  }

  void _handleTimelineScrollNotification(
    ScrollNotification n, {
    required double pxPerHour,
    required double maxPastSpanH,
    required TimelineZoomPreset zoomPreset,
  }) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    final pixels = n.metrics.pixels;
    final maxExtent = n.metrics.maxScrollExtent;

    if (_scrollOffsetNotifier.value != pixels) {
      _scrollOffsetNotifier.value = pixels;
    }
    _syncDockedSessionId(pixels);

    if (!_didInitialCenter || n is! ScrollUpdateNotification || _extendingEdge) {
      return;
    }

    // Seamless upward auto-load (past): prepend past span and shift pixels
    // synchronously BEFORE next layout so the visible timeline never jumps.
    if (pixels < _edgeExtendThresholdPx && _pastSpanH < maxPastSpanH) {
      final addH = math.min(zoomPreset.pastChunkH, maxPastSpanH - _pastSpanH);
      if (addH > 1.0) {
        final addPx = addH * pxPerHour;
        _extendingEdge = true;
        final sc = _scrollCtrl;
        if (sc != null && sc.hasClients) {
          sc.position.correctPixels(pixels + addPx);
        }
        _scrollOffsetNotifier.value = pixels + addPx;
        setState(() => _pastSpanH += addH);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _extendingEdge = false;
          if (!mounted) return;
          final cur = (_scrollCtrl?.hasClients ?? false)
              ? _scrollCtrl!.offset
              : _scrollOffsetNotifier.value;
          _scrollOffsetNotifier.value = cur;
          _syncDockedSessionId(cur);
        });
        return;
      }
    }

    // Seamless downward auto-load (future decay prediction)
    if (maxExtent - pixels < _edgeExtendThresholdPx &&
        _futureSpanH < _maxFutureSpanH) {
      final addH = math.min(
        zoomPreset.futureChunkH,
        _maxFutureSpanH - _futureSpanH,
      );
      if (addH > 1.0) {
        _extendingEdge = true;
        setState(() => _futureSpanH += addH);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _extendingEdge = false;
        });
      }
    }
  }

  String _zoomLabel(TimelineZoomPreset preset, TimelineHomeMessages tl) =>
      switch (preset) {
        TimelineZoomPreset.day => tl.zoomDay,
        TimelineZoomPreset.threeDays => tl.zoom3Days,
        TimelineZoomPreset.week => tl.zoomWeek,
        TimelineZoomPreset.month => tl.zoomMonth,
      };

  Future<void> _quickApplyPlanSlot(
    BuildContext context,
    ValenceAppController ctrl,
    Plan plan,
    PlanScheduleSlot slot,
    DateTime now,
  ) async {
    final msg = ctrl.messages;
    PlanScheduleSlot chosenSlot = slot;
    DateTime chosenTime = now;

    if (planSlotMinutesDelta(slot, now) > kPlanOnTimeToleranceMinutes) {
      final picked = await showPlanApplyTimeDialog(
        context: context,
        ctrl: ctrl,
        plan: plan,
        referenceTime: now,
      );
      if (picked == null || !context.mounted) return;
      chosenSlot = picked.slot;
      chosenTime = picked.takenAt;
    }

    final drug = ctrl.engine.getDrug(plan.drugId);
    if (drug != null) {
      final slotRoute = plan.routeForSlot(chosenSlot);
      final slotUnit = plan.doseUnitForSlot(chosenSlot);
      final density = drug.parameters['density_g_per_ml'] ?? 1.0;
      final candMg = slotRoute.toLowerCase() == 'patchremove'
          ? 0.0
          : doseToMg(
              chosenSlot.doseAmount,
              slotUnit.isNotEmpty ? slotUnit : 'mg',
              densityGPerMl: density,
              weightKg: ctrl.engine.weight,
            );
      final alerts = evaluateCandidateDdiAlerts(
        ctrl: ctrl,
        candidateDrug: drug,
        candidateTimeH: dateTimeToEpochHours(chosenTime),
        candidateRoute: slotRoute,
        candidateDoseMg: candMg,
      );
      if (!context.mounted) return;
      final proceed = await confirmHighRiskDdiIfNeeded(
        context: context,
        ctrl: ctrl,
        alerts: alerts,
      );
      if (!proceed || !context.mounted) return;
    }

    final count = await ctrl.engine.applyPlan(
      plan.id,
      slot: chosenSlot,
      startTimeMs: chosenTime.millisecondsSinceEpoch.toDouble(),
    );
    final pName = plan.name.isNotEmpty ? plan.name : msg.plans.unnamed;
    if (count > 0) {
      ctrl.toast.show(
        msg.plans.appliedToast(pName, count),
        tone: VlToastTone.success,
      );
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
        final tl = msg.timelineHome;
        final loc = ctrl.locale.locale;
        final now = widget.nowProvider?.call() ?? DateTime.now();
        final nowH = now.millisecondsSinceEpoch / 3600000.0;

        final allDoses = ctrl.engine.doses;
        final allFeelings = ctrl.feelings.entries;
        final hasAnyRecords = allDoses.isNotEmpty || allFeelings.isNotEmpty;

        final todayPlanItems = buildTodayPlanItems(
          ctrl.engine.plans,
          allDoses,
          now,
        );
        final nextDose = findNextScheduledDose(
          ctrl.engine.plans,
          allDoses,
          now,
        );
        final activeDdi = ctrl.engine.activeDdiWarnings;
        final headerTop = VlExpandableHeaderTopInset.of(context);

        var earliestDataH = nowH - 30.0 * 24.0;
        for (final d in allDoses) {
          if (d.timeH < earliestDataH) earliestDataH = d.timeH;
        }
        for (final f in allFeelings) {
          if (f.timeH < earliestDataH) earliestDataH = f.timeH;
        }
        final maxPastSpanH = math.max(
          365.0 * 24.0,
          (nowH - earliestDataH) + 30.0 * 24.0,
        );

        final bottomOverlayReserve =
            widget.dockBottomPad + (nextDose != null ? 58.0 : 12.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Standard-sized sticky polymorphic mode capsule + zoom chip,
                // seated cleanly below VlCollapsibleMobileBar.
                Container(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    headerTop + 6,
                    scale.panePad,
                    10,
                  ),
                  decoration: BoxDecoration(
                    color: t.bgBase,
                    border: Border(
                      bottom: BorderSide(
                        color: t.dividerHairline.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: VlSegmentedControl<TimelineTrackMode>(
                          key: const ValueKey('timeline-track-mode-capsule'),
                          value: _mode,
                          size: VlSegmentSize.md,
                          surface: VlSegmentSurface.activity,
                          fullWidth: true,
                          options: [
                            VlSegmentOption(
                              value: TimelineTrackMode.combined,
                              label: tl.modeCombined,
                            ),
                            VlSegmentOption(
                              value: TimelineTrackMode.concentration,
                              label: tl.modeConcentration,
                            ),
                            VlSegmentOption(
                              value: TimelineTrackMode.occupancy,
                              label: tl.modeOccupancy,
                            ),
                            VlSegmentOption(
                              value: TimelineTrackMode.effect,
                              label: tl.modeEffect,
                            ),
                          ],
                          onChanged: (next) => setState(() => _mode = next),
                        ),
                      ),
                      const SizedBox(width: 8),
                      VlButton(
                        key: const ValueKey('timeline-zoom-cycle-btn'),
                        size: VlButtonSize.md,
                        variant: VlButtonVariant.outline,
                        shape: VlButtonShape.pill,
                        onPressed: _cycleZoomPreset,
                        child: Text(
                          _zoomLabel(
                            _customPxPerHour == null
                                ? _selectedPreset
                                : nearestZoomPreset(
                                    _customPxPerHour!,
                                    unobstructedViewportH: _lastUnobstructedH,
                                  ),
                            tl,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (activeDdi.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      scale.panePad,
                      8,
                      scale.panePad,
                      0,
                    ),
                    child: ActiveDdiAlertPanel(
                      warnings: activeDdi,
                      allDrugs: ctrl.engine.allDrugs,
                      loc: loc,
                      msg: msg,
                    ),
                  ),
                if (todayPlanItems.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      scale.panePad,
                      8,
                      scale.panePad,
                      4,
                    ),
                    child: TimelineTodayPlanCard(
                      ctrl: ctrl,
                      items: todayPlanItems,
                      onTapSlot: (item) => unawaited(
                        _quickApplyPlanSlot(
                          context,
                          ctrl,
                          item.plan,
                          item.slot,
                          now,
                        ),
                      ),
                      onOpenPlans: () =>
                          ctrl.workbench.setMobileTab(MobileTab.help),
                    ),
                  ),
                // Main bidirectional timeline area (horizontal axis + viewport)
                Expanded(
                  child: VlExpandableHeaderTopInset.consume(
                    child: LayoutBuilder(
                      builder: (context, viewportConstraints) {
                        final viewportW = viewportConstraints.maxWidth.isFinite
                            ? viewportConstraints.maxWidth
                            : MediaQuery.sizeOf(context).width;
                        final totalViewportH =
                            viewportConstraints.maxHeight.isFinite
                            ? viewportConstraints.maxHeight
                            : MediaQuery.sizeOf(context).height * 0.65;
                        final scrollViewportH = math.max(
                          220.0,
                          totalViewportH - _axisBarHeight,
                        );
                        final unobstructedH = math.max(
                          200.0,
                          scrollViewportH - bottomOverlayReserve,
                        );
                        final pxPerHour = _effectivePxPerHour(unobstructedH);
                        final zoomPreset = nearestZoomPreset(
                          pxPerHour,
                          unobstructedViewportH: unobstructedH,
                        );
                        final compact = isCompactTimelineScale(pxPerHour);

                        final topEpochH = nowH - _pastSpanH;
                        final bottomEpochH = nowH + _futureSpanH;

                        // Shared horizontal column geometry
                        final leftPad = scale.panePad;
                        final rightPad = scale.panePad;
                        const timeColW = 50.0;
                        final railStartX = leftPad + timeColW + 8.0;
                        final railSpanW = (viewportW * 0.17).clamp(56.0, 82.0);
                        final railEndX = railStartX + railSpanW;
                        final cardLeftX = railEndX + 10.0;
                        final cardWidth = math.max(
                          150.0,
                          viewportW - cardLeftX - rightPad,
                        );

                        if (!hasAnyRecords) {
                          _lastNowH = nowH;
                          _lastTopEpochH = topEpochH;
                          _lastPxPerHour = pxPerHour;
                          _lastUnobstructedH = unobstructedH;
                          _lastCompact = compact;
                          _lastAllSessions = const [];
                          _lastPlacedTopYById = const {};
                          return VlScrollArea(
                            padding: EdgeInsets.fromLTRB(
                              scale.panePad,
                              32,
                              scale.panePad,
                              bottomOverlayReserve,
                            ),
                            child: VlEmptyState(
                              shape: M3ShapeName.flower,
                              icon: 'curve',
                              title: tl.emptyTitle,
                              description: tl.emptyDesc,
                            ),
                          );
                        }

                        final visibleDoses = [
                          for (final d in allDoses)
                            if (d.timeH >= topEpochH - 24.0 &&
                                d.timeH <= bottomEpochH + 24.0)
                              d,
                        ];
                        final visibleFeelings = [
                          for (final f in allFeelings)
                            if (f.timeH >= topEpochH - 24.0 &&
                                f.timeH <= bottomEpochH + 24.0)
                              f,
                        ];
                        final allSessions = groupDosesIntoSessions(allDoses);

                        final tracks = buildVerticalCurveTracks(
                          ctrl: ctrl,
                          mode: _mode,
                          nowH: nowH,
                          minEpochH: topEpochH,
                          maxEpochH: bottomEpochH,
                        );
                        final labDots = <({double epochH, Color color})>[
                          for (final lab in ctrl.engine.labResults)
                            if (lab.timeH >= topEpochH &&
                                lab.timeH <= bottomEpochH)
                              (
                                epochH: lab.timeH,
                                color: ctrl.colors.getSubstanceFlutterColor(
                                  lab.groupId,
                                ),
                              ),
                        ];

                        // Precompute placed cards once per state change (NOT per scroll pixel!)
                        final placedResult = _computePlacedCards(
                          t: t,
                          ctrl: ctrl,
                          visibleDoses: visibleDoses,
                          visibleFeelings: visibleFeelings,
                          topEpochH: topEpochH,
                          bottomEpochH: bottomEpochH,
                          pxPerHour: pxPerHour,
                          compact: compact,
                        );

                        _lastNowH = nowH;
                        _lastTopEpochH = topEpochH;
                        _lastPxPerHour = pxPerHour;
                        _lastUnobstructedH = unobstructedH;
                        _lastCompact = compact;
                        _lastAllSessions = allSessions;
                        _lastPlacedTopYById = placedResult.topYById;

                        final viewLineY = unobstructedH * 0.5;
                        final nowCanvasY =
                            _canvasTopPad + (nowH - topEpochH) * pxPerHour;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Horizontal axis scale header aligned above the 3 columns
                            ValueListenableBuilder<double>(
                              valueListenable: _scrollOffsetNotifier,
                              builder: (context, scrollOffset, _) {
                                final nowVpY = nowCanvasY - scrollOffset;
                                final aligned =
                                    (nowVpY - viewLineY).abs() <=
                                    _nowAlignTolerancePx;
                                final viewEpochH =
                                    topEpochH +
                                    (scrollOffset + viewLineY - _canvasTopPad) /
                                        pxPerHour;
                                final statusText = aligned
                                    ? tl.dockedNowTag
                                    : tl.dockedLiveTag(
                                        formatCompactDateTimeFromHours(
                                          viewEpochH,
                                        ),
                                      );
                                return TimelineHorizontalAxisBar(
                                  totalW: viewportW,
                                  leftPad: leftPad,
                                  rightPad: rightPad,
                                  railStartX: railStartX,
                                  railEndX: railEndX,
                                  cardLeftX: cardLeftX,
                                  mode: _mode,
                                  tracks: tracks,
                                  tl: tl,
                                  viewingStatusLabel: statusText,
                                  isAlignedWithNow: aligned,
                                );
                              },
                            ),
                            // 2. Scrollable timeline canvas + lightweight 120Hz viewport overlays
                            Expanded(
                              child: Stack(
                                children: [
                                  NotificationListener<ScrollNotification>(
                                    onNotification: (n) {
                                      _handleTimelineScrollNotification(
                                        n,
                                        pxPerHour: pxPerHour,
                                        maxPastSpanH: maxPastSpanH,
                                        zoomPreset: zoomPreset,
                                      );
                                      return false;
                                    },
                                    child: Listener(
                                      behavior: HitTestBehavior.translucent,
                                      onPointerDown: _handlePointerDown,
                                      onPointerMove: _handlePointerMove,
                                      onPointerUp: (e) =>
                                          _handlePointerEnd(e.pointer),
                                      onPointerCancel: (e) =>
                                          _handlePointerEnd(e.pointer),
                                      child: VlScrollArea.scrollable(
                                        builder: (context, scrollController) {
                                          _scrollCtrl = scrollController;
                                          if (!_didInitialCenter &&
                                              !_initialCenterScheduled) {
                                            _initialCenterScheduled = true;
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                                  _initialCenterScheduled =
                                                      false;
                                                  if (!mounted ||
                                                      !scrollController
                                                          .hasClients) {
                                                    return;
                                                  }
                                                  final target =
                                                      (nowCanvasY -
                                                              unobstructedH *
                                                                  0.5)
                                                          .clamp(
                                                            0.0,
                                                            scrollController
                                                                .position
                                                                .maxScrollExtent,
                                                          );
                                                  scrollController.jumpTo(
                                                    target,
                                                  );
                                                  _didInitialCenter = true;
                                                  _scrollOffsetNotifier.value =
                                                      target;
                                                  _syncDockedSessionId(target);
                                                });
                                          }

                                          return SingleChildScrollView(
                                            controller: scrollController,
                                            physics: _activePointers.length >= 2
                                                ? const NeverScrollableScrollPhysics()
                                                : null,
                                            padding: EdgeInsets.only(
                                              bottom: bottomOverlayReserve,
                                            ),
                                            child: _buildTimelineCanvas(
                                              context: context,
                                              ctrl: ctrl,
                                              totalW: viewportW,
                                              leftPad: leftPad,
                                              rightPad: rightPad,
                                              railStartX: railStartX,
                                              railEndX: railEndX,
                                              cardLeftX: cardLeftX,
                                              cardWidth: cardWidth,
                                              tracks: tracks,
                                              placedCards: placedResult.cards,
                                              canvasHeight:
                                                  placedResult.canvasHeight,
                                              labDots: labDots,
                                              topEpochH: topEpochH,
                                              bottomEpochH: bottomEpochH,
                                              nowH: nowH,
                                              pxPerHour: pxPerHour,
                                              compact: compact,
                                              tl: tl,
                                              loc: loc,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  // 3. Lightweight viewport overlay driven ONLY by _scrollOffsetNotifier:
                                  //    - Stationary Viewing Axis (merges into Now when aligned)
                                  //    - Edge-clamped interactive `• Now` pill button at exact Now Y
                                  //    - Sticky previous dose session card docked at top with live Viewing Axis data
                                  Positioned.fill(
                                    child: ValueListenableBuilder<double>(
                                      valueListenable: _scrollOffsetNotifier,
                                      builder: (context, scrollOffset, _) {
                                        final viewEpochH =
                                            topEpochH +
                                            (scrollOffset +
                                                    viewLineY -
                                                    _canvasTopPad) /
                                                pxPerHour;
                                        final nowVpY =
                                            nowCanvasY - scrollOffset;
                                        final alignedWithNow =
                                            (nowVpY - viewLineY).abs() <=
                                            _nowAlignTolerancePx;

                                        const pillH = 24.0;
                                        const topSafeY = 6.0;
                                        final bottomSafeY = math.max(
                                          topSafeY,
                                          unobstructedH - pillH - 6.0,
                                        );
                                        final rawNowTop = nowVpY - pillH / 2;
                                        final clampedNowTop = rawNowTop.clamp(
                                          topSafeY,
                                          bottomSafeY,
                                        );
                                        final pinnedTop = rawNowTop < topSafeY;
                                        final pinnedBottom =
                                            rawNowTop > bottomSafeY;
                                        final nowBtnText = pinnedTop
                                            ? '↑ ${tl.nowLabel}'
                                            : pinnedBottom
                                            ? '↓ ${tl.nowLabel}'
                                            : '• ${tl.nowLabel}';
                                        final nowPillCenterY =
                                            clampedNowTop + pillH / 2;

                                        final docked = compact
                                            ? null
                                            : selectDockedPreviousSession(
                                                allSessions: allSessions,
                                                naturalViewportYOf: (s) =>
                                                    _naturalCanvasTopYOf(s) -
                                                    scrollOffset,
                                                estimateHeightOf: (s) =>
                                                    TimelineSessionCard
                                                        .estimateHeight(
                                                          s.doses.length,
                                                        ),
                                                unobstructedH: unobstructedH,
                                                stickyTopPad: _stickyCardTopPad,
                                              );

                                        return Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Positioned.fill(
                                              child: IgnorePointer(
                                                child: CustomPaint(
                                                  painter:
                                                      TimelineViewingAxisPainter(
                                                        tokens: t,
                                                        tracks: tracks,
                                                        viewingEpochH:
                                                            viewEpochH,
                                                        viewLineY: viewLineY,
                                                        leftPad: leftPad,
                                                        rightPad: rightPad,
                                                        railStartX: railStartX,
                                                        railEndX: railEndX,
                                                        isAlignedWithNow:
                                                            alignedWithNow,
                                                        viewingTimeLabel:
                                                            formatTimeHM(
                                                              viewEpochH *
                                                                  3600.0,
                                                            ),
                                                        nowPillCenterY:
                                                            nowPillCenterY,
                                                      ),
                                                ),
                                              ),
                                            ),
                                            if (docked != null)
                                              Positioned(
                                                key: const ValueKey(
                                                  'timeline-docked-session-card',
                                                ),
                                                left: cardLeftX,
                                                top: docked.topY,
                                                width: cardWidth,
                                                child: TimelineSessionCard(
                                                  ctrl: ctrl,
                                                  session: docked.session,
                                                  mode: _mode,
                                                  evalEpochH: viewEpochH,
                                                  isDocked: true,
                                                  maxHeight: math.max(
                                                    96.0,
                                                    viewLineY -
                                                        _stickyCardTopPad -
                                                        10.0,
                                                  ),
                                                  dockedBannerLabel:
                                                      alignedWithNow
                                                      ? tl.dockedNowTag
                                                      : tl.dockedLiveTag(
                                                          formatCompactDateTimeFromHours(
                                                            viewEpochH,
                                                          ),
                                                        ),
                                                  onTapDose: (dose) => ctrl
                                                      .workbench
                                                      .openDoseInspector(
                                                        dose.doseId,
                                                        loc,
                                                      ),
                                                  onOpenDayDetail: () => ctrl
                                                      .workbench
                                                      .openDayDetail(
                                                        docked.session.dayDate,
                                                        loc,
                                                      ),
                                                ),
                                              ),
                                            Positioned(
                                              key: const ValueKey(
                                                'timeline-now-sticky-btn',
                                              ),
                                              left: leftPad - 2.0,
                                              width: math.max(
                                                44.0,
                                                railStartX - leftPad - 4.0,
                                              ),
                                              top: clampedNowTop,
                                              height: pillH,
                                              child: Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: _jumpToNow,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 3,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: alignedWithNow
                                                          ? t.primary.soft
                                                          : t.primary.base,
                                                      border: Border.all(
                                                        color: t.primary.base
                                                            .withValues(
                                                              alpha: 0.65,
                                                            ),
                                                        width: 0.9,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      nowBtnText,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: alignedWithNow
                                                            ? t.primary.text
                                                            : t.primary.ink,
                                                        fontSize: 11.0,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        height: 1.1,
                                                        fontFeatures: const [
                                                          FontFeature.tabularFigures(),
                                                        ],
                                                      ),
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
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (nextDose != null)
              Positioned(
                left: scale.panePad,
                right: scale.panePad,
                bottom: math.max(12.0, widget.dockBottomPad - 4.0),
                child: TimelineNextDoseBar(
                  ctrl: ctrl,
                  nextDose: nextDose,
                  onQuickApply: () => unawaited(
                    _quickApplyPlanSlot(
                      context,
                      ctrl,
                      nextDose.plan,
                      nextDose.slot,
                      now,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  ({
    List<TimelinePlacedCard<Object>> cards,
    Map<String, double> topYById,
    double canvasHeight,
  })
  _computePlacedCards({
    required VlThemeTokens t,
    required ValenceAppController ctrl,
    required List<DisplayDose> visibleDoses,
    required List<FeelingEntry> visibleFeelings,
    required double topEpochH,
    required double bottomEpochH,
    required double pxPerHour,
    required bool compact,
  }) {
    double yForEpochH(double epochH) =>
        _canvasTopPad + (epochH - topEpochH) * pxPerHour;

    final rawItems = <
      ({
        String id,
        double anchorEpochH,
        double trueAnchorY,
        double estimatedHeight,
        List<Color> anchorColors,
        Object payload,
      })
    >[];

    if (compact) {
      final summaries = buildTimelineDaySummaries(
        doses: visibleDoses,
        feelings: visibleFeelings,
        resolveDrug: ctrl.engine.getDrug,
      );
      for (final s in summaries) {
        final colors = [
          for (final ck in s.colorKeys)
            ctrl.colors.getSubstanceFlutterColor(ck),
          if (s.colorKeys.isEmpty && s.feelings.isNotEmpty)
            vlQuadrantColor(s.feelings.first.valence, s.feelings.first.arousal, t),
        ];
        rawItems.add((
          id: 'day-${s.dayKey}',
          anchorEpochH: s.anchorEpochH,
          trueAnchorY: yForEpochH(s.anchorEpochH),
          estimatedHeight: TimelineCompactDayCard.estimatedHeight,
          anchorColors: colors,
          payload: s,
        ));
      }
    } else {
      final sessions = groupDosesIntoSessions(visibleDoses);
      for (final s in sessions) {
        final colors = <Color>[];
        for (final d in s.doses) {
          final rec = ctrl.engine.getDrug(d.drugId);
          final ck = resolveSubstanceColorKey(
            groupId: rec?.groupId,
            drugId: d.drugId,
            name: d.drugName,
          );
          colors.add(ctrl.colors.getSubstanceFlutterColor(ck));
        }
        rawItems.add((
          id: s.id,
          anchorEpochH: s.anchorEpochH,
          trueAnchorY: yForEpochH(s.anchorEpochH),
          estimatedHeight: TimelineSessionCard.estimateHeight(s.doses.length),
          anchorColors: colors,
          payload: s,
        ));
      }
      for (final f in visibleFeelings) {
        rawItems.add((
          id: 'feeling-${f.id}',
          anchorEpochH: f.timeH,
          trueAnchorY: yForEpochH(f.timeH),
          estimatedHeight: TimelineFeelingCard.estimateHeight(f),
          anchorColors: [vlQuadrantColor(f.valence, f.arousal, t)],
          payload: f,
        ));
      }
    }

    final placedCards = resolveTimelineCardLayout<Object>(
      items: rawItems,
      minTopY: _canvasTopPad + 8.0,
      verticalGap: compact ? 8.0 : 12.0,
    );

    final timeSpanHeight =
        _canvasTopPad +
        (bottomEpochH - topEpochH) * pxPerHour +
        _canvasBottomPad;
    final cardsMaxBottom = placedCards.isEmpty
        ? 0.0
        : placedCards
              .map((c) => c.cardTopY + c.estimatedHeight + _canvasBottomPad)
              .reduce(math.max);
    final canvasHeight = math.max(
      420.0,
      math.max(timeSpanHeight, cardsMaxBottom),
    );
    final topYById = <String, double>{
      for (final c in placedCards) c.id: c.cardTopY,
    };
    return (cards: placedCards, topYById: topYById, canvasHeight: canvasHeight);
  }

  Widget _buildTimelineCanvas({
    required BuildContext context,
    required ValenceAppController ctrl,
    required double totalW,
    required double leftPad,
    required double rightPad,
    required double railStartX,
    required double railEndX,
    required double cardLeftX,
    required double cardWidth,
    required List<VerticalCurveTrack> tracks,
    required List<TimelinePlacedCard<Object>> placedCards,
    required double canvasHeight,
    required List<({double epochH, Color color})> labDots,
    required double topEpochH,
    required double bottomEpochH,
    required double nowH,
    required double pxPerHour,
    required bool compact,
    required TimelineHomeMessages tl,
    required VlLocale loc,
  }) {
    final t = context.vl;

    double yForEpochH(double epochH) =>
        _canvasTopPad + (epochH - topEpochH) * pxPerHour;

    final links = <TimelineLeaderLink>[
      for (final card in placedCards)
        TimelineLeaderLink(
          trueAnchorY: card.trueAnchorY,
          cardAttachY: card.cardAttachY,
          colors: card.anchorColors,
          timeLabel: compact ? '' : formatTimeHM(card.anchorEpochH * 3600.0),
          showTimeLabel: !compact,
        ),
    ];

    void updateScrub(Offset localPos) {
      if (localPos.dx < railStartX - 16 || localPos.dx > railEndX + 12) return;
      final epochH = topEpochH + (localPos.dy - _canvasTopPad) / pxPerHour;
      if (epochH >= topEpochH && epochH <= bottomEpochH) {
        setState(() => _scrubEpochH = epochH);
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (d) => updateScrub(d.localPosition),
      onLongPressMoveUpdate: (d) => updateScrub(d.localPosition),
      onLongPressEnd: (_) => setState(() => _scrubEpochH = null),
      child: SizedBox(
        width: totalW,
        height: canvasHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: VerticalTimelinePainter(
                  tokens: t,
                  tracks: tracks,
                  links: links,
                  topEpochH: topEpochH,
                  bottomEpochH: bottomEpochH,
                  nowH: nowH,
                  pxPerHour: pxPerHour,
                  topPad: _canvasTopPad,
                  leftPad: leftPad,
                  rightPad: rightPad,
                  railStartX: railStartX,
                  railEndX: railEndX,
                  cardLeftX: cardLeftX,
                  nowLabel: tl.nowLabel,
                  yesterdayLabel: tl.yesterdayLabel,
                  scrubEpochH: _scrubEpochH,
                  labDots: labDots,
                ),
              ),
            ),
            for (final card in placedCards)
              Positioned(
                key: ValueKey('tl-card-${card.id}'),
                left: cardLeftX,
                top: card.cardTopY,
                width: cardWidth,
                child: switch (card.payload) {
                  final TimelineSessionGroup session =>
                    ValueListenableBuilder<String?>(
                      valueListenable: _dockedSessionIdNotifier,
                      builder: (context, dockedId, child) {
                        final hidden = dockedId == session.id;
                        return IgnorePointer(
                          ignoring: hidden,
                          child: Opacity(
                            opacity: hidden ? 0.0 : 1.0,
                            child: child,
                          ),
                        );
                      },
                      child: TimelineSessionCard(
                        ctrl: ctrl,
                        session: session,
                        mode: _mode,
                        evalEpochH: session.anchorEpochH,
                        onTapDose: (dose) =>
                            ctrl.workbench.openDoseInspector(dose.doseId, loc),
                        onOpenDayDetail: () =>
                            ctrl.workbench.openDayDetail(session.dayDate, loc),
                      ),
                    ),
                  final FeelingEntry feeling => TimelineFeelingCard(
                    ctrl: ctrl,
                    feeling: feeling,
                    nowH: nowH,
                    onTap: () =>
                        ctrl.workbench.openFeelingInspector(feeling.id, loc),
                  ),
                  final TimelineDaySummary summary => TimelineCompactDayCard(
                    ctrl: ctrl,
                    summary: summary,
                    onTap: () =>
                        ctrl.workbench.openDayDetail(summary.dayDate, loc),
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            if (_scrubEpochH != null)
              Positioned(
                left: cardLeftX,
                top: (yForEpochH(_scrubEpochH!) - 20.0).clamp(
                  4.0,
                  math.max(4.0, canvasHeight - 72.0),
                ),
                right: rightPad,
                child: _ScrubReadoutBanner(
                  epochH: _scrubEpochH!,
                  tracks: tracks,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScrubReadoutBanner extends StatelessWidget {
  const _ScrubReadoutBanner({required this.epochH, required this.tracks});

  final double epochH;
  final List<VerticalCurveTrack> tracks;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final timeStr = formatCompactDateTimeFromHours(epochH);
    final active = [
      for (final tr in tracks)
        if (tr.normAt(epochH) > 0.01) tr,
    ];

    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: t.bgElevated.withValues(alpha: 0.96),
          border: Border.all(color: t.secondary.base),
        ),
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              timeStr,
              style: TextStyle(
                color: t.secondary.text,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            for (final tr in active.take(4))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: tr.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${tr.label} ${(tr.normAt(epochH) * 100).round()}%',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
