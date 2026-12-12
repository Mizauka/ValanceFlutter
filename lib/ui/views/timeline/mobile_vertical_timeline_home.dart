import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart'
    show SchedulerBinding, SchedulerPhase, Ticker;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/domain/feeling_models.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';
import '../curve/curve_kpi_widgets.dart';
import 'vertical_timeline_cards.dart';
import 'vertical_timeline_model.dart';
import 'vertical_timeline_painter.dart';

part 'mobile_vertical_timeline_physics.dart';
part 'mobile_vertical_timeline_canvas.dart';
part 'mobile_vertical_timeline_card_hosts.dart';

const double _canvasTopPad = 16.0;
const double _canvasBottomPad = 24.0;
const double _axisBarHeight = 26.0;
const double _stickyCardTopPad = 8.0;
const double _stickyStackGap = 6.0;
const double _floatingStateNotesTopPad = 6.0;
const double _floatingAvoidGap = 8.0;
const double _doseAnchorTopOffset = 0.0;
const double _doseAttachOffsetY = 18.0;
const double _feelingAnchorTopOffset = 32.25;
const double _edgeExtendThresholdPx = 360.0;
const double _maxFutureSpanH = 30.0 * 24.0;
const double _nowAlignTolerancePx = 8.0;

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
///   aligned, plus an edge-docking `• Now` pill button at exact `Now` height
///   clamping to top (`↑ Now`) or bottom (`↓ Now`) when off-screen.
/// - Unified single-instance card kinematics with per-card independent async
///   spring followers (NO duplicate overlay, NO shadow, NO welded-slab drag):
///   every substance still holding active concentration at `viewingEpochH`
///   moves its own original card independently into its top slot with live
///   Viewing Axis data, gliding smoothly back onto its timeline anchor at 1:1
///   velocity when scrolled up to its dosing time.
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

  TimelineTrackMode _mode = TimelineTrackMode.combined;
  TimelineMoodTrackMode _moodMode = TimelineMoodTrackMode.both;
  TimelineZoomPreset _selectedPreset = TimelineZoomPreset.day;
  double? _customPxPerHour;
  double _pinchStartPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double? _pinchStartDist;
  final Map<int, Offset> _activePointers = <int, Offset>{};

  double _pastSpanH = TimelineZoomPreset.day.initialPastH;
  double _futureSpanH = TimelineZoomPreset.day.initialFutureH;
  double? _scrubEpochH;
  bool _stateNotesExpanded = false;

  ScrollController? _attachedScrollCtrl;
  bool _disposed = false;
  bool _didInitialCenter = false;
  bool _initialCenterScheduled = false;
  bool _extendingEdge = false;

  // Single precomputed frame snapshot notifier updated synchronously on every
  // scroll tick (< 0.05ms using O(log N) TimelinePkPdCache).
  final ValueNotifier<_TimelineFrameSnapshot> _frameNotifier =
      ValueNotifier<_TimelineFrameSnapshot>(_TimelineFrameSnapshot.empty);
  final ValueNotifier<Set<String>> _dockedSessionIdsNotifier =
      ValueNotifier<Set<String>>(const <String>{});
  // Docked sessions whose dosing timestamp falls outside the currently built
  // canvas window (e.g. long-acting depot doses > 5d ago); updated ONLY when
  // that exact ID list changes so scrolling incurs 0 Stack rebuilds. Exiting
  // off-canvas cards remain mounted briefly until their gentle fade-out ends.
  final ValueNotifier<List<TimelineSessionGroup>> _offCanvasDockedNotifier =
      ValueNotifier<List<TimelineSessionGroup>>(const []);
  final Set<String> _exitingOffCanvasIds = <String>{};
  final Map<String, TimelineSessionGroup> _exitingOffCanvasSessions =
      <String, TimelineSessionGroup>{};
  // Live animated visual attach-Y ONLY for cards whose spring ticker is
  // actively gliding so Bézier leader threads stay welded at 120Hz with zero
  // widget rebuilds and zero post-frame callback storms.
  final Map<String, TimelineLiveLinkState> _liveMovingLinks =
      <String, TimelineLiveLinkState>{};
  final ValueNotifier<int> _liveLinkRepaintTick = ValueNotifier<int>(0);
  bool _liveLinkFlushScheduled = false;

  // Cached O(log N) PK/PD lookup table rebuilt only on engine/prefs/locale/color change
  TimelinePkPdCache? _pkPdCache;
  int _cachedEngineRevision = -1;
  bool _cachedApplyTolerance = true;
  VlLocale? _cachedLocale;
  SubstanceColorsStore? _attachedColorsStore;
  int _colorsVersion = 0;
  int _cachedColorsVersion = -1;

  // Latest layout snapshot consumed synchronously by _onScrollTick
  ValenceAppController? _lastCtrl;
  double _lastNowH = 0.0;
  double _lastTopEpochH = 0.0;
  double _lastPastSpanH = TimelineZoomPreset.day.initialPastH;
  double _lastNowCanvasY = 0.0;
  double _lastPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double _lastUnobstructedH = 500.0;
  double _lastTopAvoidY = _stickyCardTopPad;
  double _lastBottomAvoidY = 500.0;
  double _lastMaxPastSpanH = 365.0 * 24.0;
  TimelineZoomPreset _lastZoomPreset = TimelineZoomPreset.day;
  bool _lastCompact = false;
  List<TimelineSessionGroup> _lastAllSessions = const [];
  Map<String, double> _lastPlacedTopYById = const {};

  void _onColorsChanged() => _colorsVersion++;

  void _attachColorsStore(SubstanceColorsStore store) {
    if (identical(_attachedColorsStore, store)) return;
    _attachedColorsStore?.removeListener(_onColorsChanged);
    _attachedColorsStore = store;
    _attachedColorsStore!.addListener(_onColorsChanged);
  }

  @override
  void dispose() {
    _disposed = true;
    _attachedScrollCtrl?.removeListener(_onScrollTick);
    _attachedScrollCtrl = null;
    _attachedColorsStore?.removeListener(_onColorsChanged);
    _attachedColorsStore = null;
    _frameNotifier.dispose();
    _dockedSessionIdsNotifier.dispose();
    _offCanvasDockedNotifier.dispose();
    _liveLinkRepaintTick.dispose();
    super.dispose();
  }

  void _mutateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  void _onScrollTick() => _handleScrollTick();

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
        final pkPdCache = _ensurePkPdCache(ctrl);

        final allDoses = ctrl.engine.doses;
        final allFeelings = ctrl.feelings.entries;
        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;
        final isMoodOnlyTimeline =
            isFeelingsOnly || (allDoses.isEmpty && allFeelings.isNotEmpty);
        final hasAnyRecords = isFeelingsOnly
            ? allFeelings.isNotEmpty
            : (allDoses.isNotEmpty || allFeelings.isNotEmpty);

        final activeDdi = isMoodOnlyTimeline
            ? const <ActiveDdiWarning>[]
            : ctrl.engine.activeDdiWarnings;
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

        // Keep the vertical timeline strictly above the floating bottom dock
        // (`widget.dockBottomPad` already includes the dock clearance gap),
        // leaving a compact internal bottom breathing inset inside the chart.
        const bottomInnerPad = 10.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Standard-sized sticky polymorphic mode capsule + zoom chip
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
                        child: isMoodOnlyTimeline
                            ? VlSegmentedControl<TimelineMoodTrackMode>(
                                key: const ValueKey(
                                  'timeline-mood-mode-capsule',
                                ),
                                value: _moodMode,
                                size: VlSegmentSize.md,
                                surface: VlSegmentSurface.activity,
                                fullWidth: true,
                                options: [
                                  VlSegmentOption(
                                    value: TimelineMoodTrackMode.both,
                                    label: tl.moodModeBoth,
                                  ),
                                  VlSegmentOption(
                                    value: TimelineMoodTrackMode.valence,
                                    label: tl.moodModeValence,
                                  ),
                                  VlSegmentOption(
                                    value: TimelineMoodTrackMode.arousal,
                                    label: tl.moodModeArousal,
                                  ),
                                ],
                                onChanged: (next) =>
                                    setState(() => _moodMode = next),
                              )
                            : VlSegmentedControl<TimelineTrackMode>(
                                key: const ValueKey(
                                  'timeline-track-mode-capsule',
                                ),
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
                                onChanged: (next) =>
                                    setState(() => _mode = next),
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
                // Main bidirectional timeline area (horizontal axis + scrollable canvas),
                // height-bounded strictly above the floating bottom dock with clean margin.
                Expanded(
                  child: Container(
                    key: const ValueKey('timeline-bounded-viewport'),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: t.dividerHairline.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    child: ClipRect(
                      child: VlExpandableHeaderTopInset.consume(
                        child: LayoutBuilder(
                          builder: (context, viewportConstraints) {
                            final viewportW =
                                viewportConstraints.maxWidth.isFinite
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
                              scrollViewportH - bottomInnerPad,
                            );
                        final pxPerHour = _effectivePxPerHour(unobstructedH);
                        final zoomPreset = nearestZoomPreset(
                          pxPerHour,
                          unobstructedViewportH: unobstructedH,
                        );
                        final compact = isCompactTimelineScale(pxPerHour);

                        final topEpochH = nowH - _pastSpanH;
                        final bottomEpochH = nowH + _futureSpanH;

                        final leftPad = math.min(scale.panePad, 12.0);
                        final rightPad = math.min(scale.panePad, 12.0);
                        const timeColW = 46.0;
                        final railStartX = leftPad + timeColW + 6.0;
                        const feelingInsetX = 6.0;
                        const laneGap = 8.0;
                        final double feelingLaneLeftX;
                        final double laneWidth;
                        final double railEndX;
                        final double doseLaneLeftX;
                        final double cardLeftX;
                        final double cardZoneWidth;
                        if (isMoodOnlyTimeline) {
                          final availW = math.max(
                            180.0,
                            viewportW - railStartX - rightPad,
                          );
                          final moodRailW = (availW * 0.34).clamp(84.0, 126.0);
                          railEndX = railStartX + moodRailW;
                          cardLeftX = railEndX + 10.0;
                          cardZoneWidth = math.max(
                            120.0,
                            viewportW - cardLeftX - rightPad,
                          );
                          feelingLaneLeftX = cardLeftX;
                          doseLaneLeftX = cardLeftX;
                          laneWidth = cardZoneWidth;
                        } else {
                          feelingLaneLeftX = railStartX + feelingInsetX;
                          laneWidth = math.max(
                            92.0,
                            (viewportW -
                                    feelingLaneLeftX -
                                    rightPad -
                                    laneGap) /
                                2.0,
                          );
                          // Curve rail spans underneath the left feeling lane so
                          // the 100% axis aligns strictly to the feeling cards'
                          // right edge, while dose cards occupy the right lane.
                          railEndX = feelingLaneLeftX + laneWidth;
                          doseLaneLeftX = railEndX + laneGap;
                          cardLeftX = doseLaneLeftX;
                          cardZoneWidth = math.max(
                            92.0,
                            viewportW - cardLeftX - rightPad,
                          );
                        }

                        if (!hasAnyRecords) {
                          _lastCtrl = ctrl;
                          _lastNowH = nowH;
                          _lastTopEpochH = topEpochH;
                          _lastPastSpanH = _pastSpanH;
                          _lastNowCanvasY = _canvasTopPad;
                          _lastPxPerHour = pxPerHour;
                          _lastUnobstructedH = unobstructedH;
                          _lastMaxPastSpanH = maxPastSpanH;
                          _lastZoomPreset = zoomPreset;
                          _lastCompact = compact;
                          _lastAllSessions = const [];
                          _lastPlacedTopYById = const {};
                          return VlScrollArea(
                            padding: EdgeInsets.fromLTRB(
                              scale.panePad,
                              32,
                              scale.panePad,
                              24,
                            ),
                            child: VlEmptyState(
                              shape: M3ShapeName.flower,
                              icon: isFeelingsOnly ? 'compass' : 'curve',
                              title: isFeelingsOnly
                                  ? tl.emptyMoodTitle
                                  : tl.emptyTitle,
                              description: isFeelingsOnly
                                  ? tl.emptyMoodDesc
                                  : tl.emptyDesc,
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
                        final allSessions = isMoodOnlyTimeline
                            ? const <TimelineSessionGroup>[]
                            : groupDosesIntoSessions(allDoses);
                        final visibleSessions = [
                          for (final s in allSessions)
                            if (s.anchorEpochH >= topEpochH - 24.0 &&
                                s.anchorEpochH <= bottomEpochH + 24.0)
                              s,
                        ];

                        final tracks = isMoodOnlyTimeline
                            ? buildVerticalMoodTracks(
                                feelings: allFeelings,
                                mode: _moodMode,
                                nowH: nowH,
                                minEpochH: topEpochH,
                                maxEpochH: bottomEpochH,
                                valenceColor: t.primary.base,
                                arousalColor: t.secondary.base,
                                valenceLabel: tl.moodModeValence,
                                arousalLabel: tl.moodModeArousal,
                              )
                            : buildVerticalCurveTracks(
                                ctrl: ctrl,
                                mode: _mode,
                                nowH: nowH,
                                minEpochH: topEpochH,
                                maxEpochH: bottomEpochH,
                              );
                        final labDots = isMoodOnlyTimeline
                            ? const <({double epochH, Color color})>[]
                            : <({double epochH, Color color})>[
                                for (final lab in ctrl.engine.labResults)
                                  if (lab.timeH >= topEpochH &&
                                      lab.timeH <= bottomEpochH)
                                    (
                                      epochH: lab.timeH,
                                      color: ctrl.colors
                                          .getSubstanceFlutterColor(
                                            lab.groupId,
                                          ),
                                    ),
                              ];

                        final placedResult = _computePlacedCards(
                          t: t,
                          ctrl: ctrl,
                          visibleDoses: isMoodOnlyTimeline
                              ? const []
                              : visibleDoses,
                          visibleSessions: visibleSessions,
                          visibleFeelings: visibleFeelings,
                          topEpochH: topEpochH,
                          bottomEpochH: bottomEpochH,
                          pxPerHour: pxPerHour,
                          compact: compact,
                          wideFeelingCards: isMoodOnlyTimeline,
                        );

                        final hasAdvice = ctrl.feelings
                            .adviceAt(nowH)
                            .isNotEmpty;
                        // Auto-hide floating Status Watch whenever there are no
                        // active notices so it never blocks the top of the chart.
                        final showStateNotes =
                            ctrl.prefs.timelineShowStateNotes && hasAdvice;
                        final showToleranceCard =
                            !isMoodOnlyTimeline &&
                            ctrl.prefs.timelineShowToleranceCard;
                        final effectiveStateNotesExpanded =
                            showStateNotes && _stateNotesExpanded;
                        if (_stateNotesExpanded &&
                            !effectiveStateNotesExpanded) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && _stateNotesExpanded) {
                              setState(() => _stateNotesExpanded = false);
                            }
                          });
                        }
                        // Top avoidance stays locked strictly to the collapsed
                        // Status Watch height (`64.5px`, matching feeling cards)
                        // so expanding Status Watch floats over dose cards
                        // without ever squeezing or shifting them.
                        final topAvoidY = showStateNotes
                            ? _floatingStateNotesTopPad +
                                  TimelineFloatingStateNotesCard
                                      .collapsedHeight +
                                  _floatingAvoidGap
                            : _stickyCardTopPad;

                        final bottomCardsH = showToleranceCard
                            ? TimelineToleranceCard.cardHeight
                            : 0.0;
                        final hasBottomCards = bottomCardsH > 0.0;
                        final bottomAvoidY = hasBottomCards
                            ? math.max(
                                topAvoidY + 60.0,
                                unobstructedH -
                                    bottomCardsH -
                                    _floatingAvoidGap,
                              )
                            : math.max(
                                topAvoidY + 60.0,
                                unobstructedH - _floatingAvoidGap,
                              );

                        final viewLineY = unobstructedH * 0.5;
                        final nowCanvasY =
                            _canvasTopPad + (nowH - topEpochH) * pxPerHour;
                        final initialTargetOffset = math.max(
                          0.0,
                          nowCanvasY - viewLineY,
                        );

                        final prevCenterEpochH =
                            (_didInitialCenter &&
                                _lastPxPerHour > 0 &&
                                (_lastUnobstructedH - unobstructedH).abs() >
                                    1.0 &&
                                (_lastPastSpanH - _pastSpanH).abs() < 1e-4)
                            ? _currentCenterEpochH()
                            : null;

                        _lastCtrl = ctrl;
                        _lastNowH = nowH;
                        _lastTopEpochH = topEpochH;
                        _lastPastSpanH = _pastSpanH;
                        _lastNowCanvasY = nowCanvasY;
                        _lastPxPerHour = pxPerHour;
                        _lastUnobstructedH = unobstructedH;
                        _lastTopAvoidY = topAvoidY;
                        _lastBottomAvoidY = bottomAvoidY;
                        _lastMaxPastSpanH = maxPastSpanH;
                        _lastZoomPreset = zoomPreset;
                        _lastCompact = compact;
                        _lastAllSessions = allSessions;
                        _lastPlacedTopYById = placedResult.doseTopYById;

                        // Keep snapshot & viewed timestamp aligned if engine or
                        // viewport height changed (e.g. DDI banner appeared or
                        // dock style switched).
                        if (_didInitialCenter) {
                          final curOffset =
                              _safeScrollOffset() ??
                              _frameNotifier.value.scrollOffset;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            var targetOffset = _safeScrollOffset() ?? curOffset;
                            if (prevCenterEpochH != null) {
                              final sc = _attachedScrollCtrl;
                              if (sc != null &&
                                  sc.positions.length == 1 &&
                                  sc.position.hasContentDimensions) {
                                final desiredCenterY =
                                    _canvasTopPad +
                                    (prevCenterEpochH - _lastTopEpochH) *
                                        _lastPxPerHour;
                                final preserved =
                                    (desiredCenterY - _lastUnobstructedH * 0.5)
                                        .clamp(0.0, sc.position.maxScrollExtent);
                                if ((sc.position.pixels - preserved).abs() >
                                    0.1) {
                                  final wasExtending = _extendingEdge;
                                  _extendingEdge = true;
                                  sc.jumpTo(preserved);
                                  _extendingEdge = wasExtending;
                                }
                                targetOffset = preserved;
                              }
                            }
                            _publishFrameSnapshot(targetOffset);
                          });
                        }

                        return Stack(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 1. Horizontal axis scale header driven by single frame snapshot
                                ValueListenableBuilder<_TimelineFrameSnapshot>(
                                  valueListenable: _frameNotifier,
                                  builder: (context, rawSnap, _) {
                                    final snap = _alignedSnapshotForBuild(
                                      rawSnap,
                                      fallbackOffset: initialTargetOffset,
                                      topEpochH: topEpochH,
                                      pxPerHour: pxPerHour,
                                    );
                                    final statusText = snap.alignedWithNow
                                        ? tl.dockedNowTag
                                        : tl.dockedLiveTag(
                                            formatCompactDateTimeFromHours(
                                              snap.viewingEpochH,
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
                                      isAlignedWithNow: snap.alignedWithNow,
                                      isMoodMode: isMoodOnlyTimeline,
                                    );
                                  },
                                ),
                                // 2. Scrollable timeline containing ALL cards (single instance each!)
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Listener(
                                        behavior: HitTestBehavior.translucent,
                                        onPointerDown: _handlePointerDown,
                                        onPointerMove: _handlePointerMove,
                                        onPointerUp: (e) =>
                                            _handlePointerEnd(e.pointer),
                                        onPointerCancel: (e) =>
                                            _handlePointerEnd(e.pointer),
                                        child: VlScrollArea.scrollable(
                                          builder: (context, scrollController) {
                                            _attachScrollController(
                                              scrollController,
                                            );
                                            if (!_didInitialCenter &&
                                                !_initialCenterScheduled) {
                                              _initialCenterScheduled = true;
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                    _initialCenterScheduled =
                                                        false;
                                                    if (!mounted ||
                                                        scrollController
                                                                .positions
                                                                .length !=
                                                            1 ||
                                                        !scrollController
                                                            .position
                                                            .hasContentDimensions) {
                                                      return;
                                                    }
                                                    final maxExt =
                                                        scrollController
                                                            .position
                                                            .maxScrollExtent;
                                                    if (placedResult
                                                                .canvasHeight >
                                                            scrollViewportH &&
                                                        maxExt <= 0.0) {
                                                      setState(() {});
                                                      return;
                                                    }
                                                    final target =
                                                        (nowCanvasY -
                                                                unobstructedH *
                                                                    0.5)
                                                            .clamp(0.0, maxExt);
                                                    scrollController.jumpTo(
                                                      target,
                                                    );
                                                    final cur =
                                                        _frameNotifier.value;
                                                    if ((cur.topEpochH -
                                                                _lastTopEpochH)
                                                            .abs() >
                                                        1e-4 ||
                                                        (cur.scrollOffset -
                                                                    target)
                                                                .abs() >
                                                            0.5) {
                                                      _publishFrameSnapshot(
                                                        target,
                                                      );
                                                    }
                                                    _didInitialCenter = true;
                                                  });
                                            }

                                            return SingleChildScrollView(
                                              controller: scrollController,
                                              physics:
                                                  _activePointers.length >= 2
                                                  ? const NeverScrollableScrollPhysics()
                                                  : null,
                                              padding: EdgeInsets.only(
                                                bottom:
                                                    bottomInnerPad +
                                                    bottomCardsH +
                                                    (hasBottomCards
                                                        ? 12.0
                                                        : 0.0),
                                              ),
                                              child:
                                                  _buildUnifiedTimelineCanvas(
                                                    context: context,
                                                    ctrl: ctrl,
                                                    pkPdCache: pkPdCache,
                                                    totalW: viewportW,
                                                    scrollViewportH:
                                                        scrollViewportH,
                                                    unobstructedH:
                                                        unobstructedH,
                                                    viewLineY: viewLineY,
                                                    showStateNotes:
                                                        showStateNotes,
                                                    leftPad: leftPad,
                                                    rightPad: rightPad,
                                                    railStartX: railStartX,
                                                    railEndX: railEndX,
                                                    cardLeftX: cardLeftX,
                                                    cardZoneWidth:
                                                        cardZoneWidth,
                                                    doseLaneLeftX:
                                                        doseLaneLeftX,
                                                    feelingLaneLeftX:
                                                        feelingLaneLeftX,
                                                    laneWidth: laneWidth,
                                                    tracks: tracks,
                                                    placedSessions:
                                                        placedResult.doseCards,
                                                    placedFeelings: placedResult
                                                        .feelingCards,
                                                    placedDaySummaries:
                                                        placedResult
                                                            .daySummaryCards,
                                                    canvasHeight: placedResult
                                                        .canvasHeight,
                                                    labDots: labDots,
                                                    topEpochH: topEpochH,
                                                    bottomEpochH: bottomEpochH,
                                                    nowH: nowH,
                                                    pxPerHour: pxPerHour,
                                                    initialTargetOffset:
                                                        initialTargetOffset,
                                                    topAvoidY: topAvoidY,
                                                    bottomAvoidY: bottomAvoidY,
                                                    clipTopAvoid:
                                                        showStateNotes,
                                                    clipBottomAvoid:
                                                        hasBottomCards,
                                                    compact: compact,
                                                    wideFeelingCards:
                                                        isMoodOnlyTimeline,
                                                    tl: tl,
                                                    loc: loc,
                                                  ),
                                            );
                                          },
                                        ),
                                      ),
                                      // 3. Sticky `Now` pill in left gutter driven by single frame snapshot
                                      //    (TimelineViewingAxisPainter lives inside the timeline canvas
                                      //    strictly ABOVE curves and strictly BEHIND dose & feeling cards).
                                      Positioned.fill(
                                        child:
                                            ValueListenableBuilder<
                                              _TimelineFrameSnapshot
                                            >(
                                              valueListenable: _frameNotifier,
                                              builder: (context, rawSnap, _) {
                                                final snap =
                                                    _alignedSnapshotForBuild(
                                                      rawSnap,
                                                      fallbackOffset:
                                                          initialTargetOffset,
                                                      topEpochH: topEpochH,
                                                      pxPerHour: pxPerHour,
                                                    );
                                                const pillH = 24.0;
                                                final topSafeY = showStateNotes
                                                    ? topAvoidY
                                                    : 6.0;
                                                final bottomSafeY = math.max(
                                                  topSafeY,
                                                  unobstructedH - pillH - 6.0,
                                                );
                                                final rawNowTop =
                                                    snap.nowVpY - pillH / 2;
                                                final clampedNowTop = rawNowTop
                                                    .clamp(
                                                      topSafeY,
                                                      bottomSafeY,
                                                    );
                                                final pinnedTop =
                                                    rawNowTop < topSafeY;
                                                final pinnedBottom =
                                                    rawNowTop > bottomSafeY;
                                                final nowBtnText = pinnedTop
                                                    ? '↑ ${tl.nowLabel}'
                                                    : pinnedBottom
                                                    ? '↓ ${tl.nowLabel}'
                                                    : '• ${tl.nowLabel}';

                                                return Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    Positioned(
                                                      key: const ValueKey(
                                                        'timeline-now-sticky-btn',
                                                      ),
                                                      left: leftPad - 2.0,
                                                      width: math.max(
                                                        44.0,
                                                        railStartX -
                                                            leftPad -
                                                            4.0,
                                                      ),
                                                      top: clampedNowTop,
                                                      height: pillH,
                                                      child: Align(
                                                        alignment: Alignment
                                                            .centerRight,
                                                        child: GestureDetector(
                                                          behavior:
                                                              HitTestBehavior
                                                                  .opaque,
                                                          onTap: _jumpToNow,
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 6,
                                                                  vertical: 3,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  snap.alignedWithNow
                                                                  ? t
                                                                        .primary
                                                                        .soft
                                                                  : t
                                                                        .primary
                                                                        .base,
                                                              border: Border.all(
                                                                color: t
                                                                    .primary
                                                                    .base
                                                                    .withValues(
                                                                      alpha:
                                                                          0.65,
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
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                color:
                                                                    snap.alignedWithNow
                                                                    ? t
                                                                          .primary
                                                                          .text
                                                                    : t
                                                                          .primary
                                                                          .ink,
                                                                fontSize: 11.0,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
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
                                      // 4. Bottom Tolerance card anchored in the
                                      //    right dose lane (matched to feeling card
                                      //    height `64.5px`, avoided by dose cards!)
                                      if (showToleranceCard)
                                        Positioned(
                                          key: const ValueKey(
                                            'timeline-bottom-dose-cards',
                                          ),
                                          left: doseLaneLeftX,
                                          width: laneWidth,
                                          bottom: bottomInnerPad,
                                          child: RepaintBoundary(
                                            child: TimelineToleranceCard(
                                              key: const ValueKey(
                                                'timeline-bottom-tolerance-card',
                                              ),
                                              ctrl: ctrl,
                                              nowH: nowH,
                                              onTap: () => ctrl.workbench
                                                  .openToleranceDetail(loc),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // 5. Full-timeline solid dim backdrop scrim shown
                            //    when Status Watch expands: covers the ENTIRE
                            //    timeline chart (axis bar + curves + cards +
                            //    viewing axis + tolerance card) strictly BELOW
                            //    Status Watch.
                            Positioned.fill(
                              child: IgnorePointer(
                                ignoring: !effectiveStateNotesExpanded,
                                child: GestureDetector(
                                  key: const ValueKey(
                                    'timeline-state-notes-scrim',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(
                                    () => _stateNotesExpanded = false,
                                  ),
                                  child: AnimatedOpacity(
                                    opacity: effectiveStateNotesExpanded
                                        ? 1.0
                                        : 0.0,
                                    duration: VlMotion.normal,
                                    curve: VlMotion.decel,
                                    child: ColoredBox(
                                      color: Colors.black.withValues(
                                        alpha: t.isDark ? 0.58 : 0.42,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // 6. Top floating Status Watch (`状态留意`) rendered
                            //    strictly ABOVE the solid scrim so expanded
                            //    content floats smoothly over the dose cards.
                            if (showStateNotes)
                              Positioned(
                                key: const ValueKey(
                                  'timeline-floating-state-notes',
                                ),
                                left: leftPad,
                                right: rightPad,
                                top: _axisBarHeight + _floatingStateNotesTopPad,
                                child: RepaintBoundary(
                                  child: TimelineFloatingStateNotesCard(
                                    ctrl: ctrl,
                                    nowH: nowH,
                                    expanded: effectiveStateNotesExpanded,
                                    onToggleExpanded: () {
                                      if (!hasAdvice) return;
                                      setState(
                                        () => _stateNotesExpanded =
                                            !_stateNotesExpanded,
                                      );
                                    },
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
            ),
            if (widget.dockBottomPad > 0)
              SizedBox(height: widget.dockBottomPad),
          ],
        ),
      ],
    );
      },
    );
  }
}
