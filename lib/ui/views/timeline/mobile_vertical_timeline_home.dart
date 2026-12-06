import 'dart:async' show unawaited;
import 'dart:math' as math;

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
import '../../../state/workbench_store.dart';
import '../../widgets/plan_apply_time_dialog.dart';
import '../curve/curve_kpi_widgets.dart';
import '../dose_form_widgets.dart';
import 'vertical_timeline_cards.dart';
import 'vertical_timeline_model.dart';
import 'vertical_timeline_painter.dart';

/// Immutable per-scroll-tick viewport snapshot computed ONCE via synchronous
/// [ScrollController] listener so header, viewing axis, and unified cards all
/// read the exact same frame data in `< 0.05ms` with zero redundant work.
class _TimelineFrameSnapshot {
  const _TimelineFrameSnapshot({
    required this.scrollOffset,
    required this.topEpochH,
    required this.pxPerHour,
    required this.viewingEpochH,
    required this.nowVpY,
    required this.alignedWithNow,
    required this.dockedList,
    required this.dockedById,
    required this.dockedIndexById,
  });

  static const _TimelineFrameSnapshot empty = _TimelineFrameSnapshot(
    scrollOffset: 0.0,
    topEpochH: 0.0,
    pxPerHour: 0.0,
    viewingEpochH: 0.0,
    nowVpY: 0.0,
    alignedWithNow: true,
    dockedList: [],
    dockedById: {},
    dockedIndexById: {},
  );

  final double scrollOffset;
  final double topEpochH;
  final double pxPerHour;
  final double viewingEpochH;
  final double nowVpY;
  final bool alignedWithNow;
  final List<TimelineDockedSession> dockedList;
  final Map<String, TimelineDockedSession> dockedById;
  final Map<String, int> dockedIndexById;
}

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
  static const double _canvasTopPad = 16.0;
  static const double _canvasBottomPad = 24.0;
  static const double _axisBarHeight = 26.0;
  static const double _stickyCardTopPad = 8.0;
  static const double _stickyStackGap = 8.0;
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
  // Live animated visual attach-Y per docked card so Bézier leader threads stay
  // welded to each independently moving card at 120Hz.
  final Map<String, double> _liveAttachYById = <String, double>{};
  final ValueNotifier<int> _liveLinkRepaintTick = ValueNotifier<int>(0);
  bool _liveLinkFlushScheduled = false;

  // Cached O(log N) PK/PD lookup table rebuilt only on engine/prefs revision change
  TimelinePkPdCache? _pkPdCache;
  int _cachedEngineRevision = -1;
  bool _cachedApplyTolerance = true;

  // Latest layout snapshot consumed synchronously by _onScrollTick
  ValenceAppController? _lastCtrl;
  double _lastNowH = 0.0;
  double _lastTopEpochH = 0.0;
  double _lastNowCanvasY = 0.0;
  double _lastPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double _lastUnobstructedH = 500.0;
  double _lastMaxPastSpanH = 365.0 * 24.0;
  TimelineZoomPreset _lastZoomPreset = TimelineZoomPreset.day;
  bool _lastCompact = false;
  List<TimelineSessionGroup> _lastAllSessions = const [];
  Map<String, double> _lastPlacedTopYById = const {};
  List<TimelinePlacedCard<Object>> _lastNonSessionCards = const [];

  @override
  void dispose() {
    _disposed = true;
    _attachedScrollCtrl?.removeListener(_onScrollTick);
    _attachedScrollCtrl = null;
    _frameNotifier.dispose();
    _dockedSessionIdsNotifier.dispose();
    _liveLinkRepaintTick.dispose();
    super.dispose();
  }

  void _attachScrollController(ScrollController sc) {
    if (identical(_attachedScrollCtrl, sc)) return;
    _attachedScrollCtrl?.removeListener(_onScrollTick);
    _attachedScrollCtrl = sc;
    _attachedScrollCtrl!.addListener(_onScrollTick);
  }

  TimelinePkPdCache _ensurePkPdCache(ValenceAppController ctrl) {
    final rev = ctrl.engine.revision;
    final tol = ctrl.prefs.toleranceAttenuationEnabled;
    final existing = _pkPdCache;
    if (existing != null &&
        _cachedEngineRevision == rev &&
        _cachedApplyTolerance == tol) {
      return existing;
    }
    _cachedEngineRevision = rev;
    _cachedApplyTolerance = tol;
    final next = TimelinePkPdCache.fromController(ctrl);
    _pkPdCache = next;
    return next;
  }

  double _effectivePxPerHour(double unobstructedH) =>
      _customPxPerHour ?? zoomPresetPxPerHour(_selectedPreset, unobstructedH);

  double? _safeScrollOffset() {
    final sc = _attachedScrollCtrl;
    if (sc == null || sc.positions.length != 1) return null;
    final pos = sc.position;
    if (!pos.hasContentDimensions) return null;
    return pos.pixels;
  }

  _TimelineFrameSnapshot _buildFrameSnapshot(double scrollOffset) {
    final ctrl = _lastCtrl;
    final cache = _pkPdCache;
    final viewLineY = _lastUnobstructedH * 0.5;
    final viewEpochH =
        _lastTopEpochH +
        (scrollOffset + viewLineY - _canvasTopPad) /
            math.max(_lastPxPerHour, 0.5);
    final nowVpY = _lastNowCanvasY - scrollOffset;
    final aligned = (nowVpY - viewLineY).abs() <= _nowAlignTolerancePx;

    if (ctrl == null ||
        cache == null ||
        _lastCompact ||
        _lastAllSessions.isEmpty) {
      return _TimelineFrameSnapshot(
        scrollOffset: scrollOffset,
        topEpochH: _lastTopEpochH,
        pxPerHour: _lastPxPerHour,
        viewingEpochH: viewEpochH,
        nowVpY: nowVpY,
        alignedWithNow: aligned,
        dockedList: const [],
        dockedById: const {},
        dockedIndexById: const {},
      );
    }

    final activeKeys = resolveActiveSubstanceKeysAt(
      ctrl: ctrl,
      evalEpochH: viewEpochH,
      cache: cache,
      allSessions: _lastAllSessions,
    );
    final nonSessionRects = <({double topY, double bottomY})>[
      for (final c in _lastNonSessionCards)
        (
          topY: c.cardTopY - scrollOffset,
          bottomY: c.cardTopY + c.estimatedHeight - scrollOffset,
        ),
    ];

    double natCanvasY(TimelineSessionGroup s) {
      final placed = _lastPlacedTopYById[s.id];
      if (placed != null) return placed;
      return _canvasTopPad +
          (s.anchorEpochH - _lastTopEpochH) * _lastPxPerHour -
          22.0;
    }

    final dockedList = selectDockedActiveSessions(
      allSessions: _lastAllSessions,
      activeSubstanceKeys: activeKeys,
      doseKeysOf: cache.keysForDose,
      viewingEpochH: viewEpochH,
      naturalViewportYOf: (s) => natCanvasY(s) - scrollOffset,
      estimateHeightOf: (s) =>
          TimelineSessionCard.estimateHeight(s.doses.length),
      unobstructedH: _lastUnobstructedH,
      nonSessionVisibleRects: nonSessionRects,
      stickyTopPad: _stickyCardTopPad,
      stackGap: _stickyStackGap,
    );

    final dockedById = <String, TimelineDockedSession>{};
    final dockedIndexById = <String, int>{};
    for (var i = 0; i < dockedList.length; i++) {
      final d = dockedList[i];
      dockedById[d.session.id] = d;
      dockedIndexById[d.session.id] = i;
    }

    return _TimelineFrameSnapshot(
      scrollOffset: scrollOffset,
      topEpochH: _lastTopEpochH,
      pxPerHour: _lastPxPerHour,
      viewingEpochH: viewEpochH,
      nowVpY: nowVpY,
      alignedWithNow: aligned,
      dockedList: dockedList,
      dockedById: dockedById,
      dockedIndexById: dockedIndexById,
    );
  }

  /// Ensures consumers in `build()` NEVER read a stale 1-frame-behind snapshot
  /// (e.g. on initial mount before jumpTo, or immediately after `_pastSpanH`
  /// auto-extend / zoom / window resize) without mutating notifiers during build.
  _TimelineFrameSnapshot _alignedSnapshotForBuild(
    _TimelineFrameSnapshot raw, {
    required double fallbackOffset,
    required double topEpochH,
    required double pxPerHour,
  }) {
    if (!_didInitialCenter ||
        (raw.topEpochH - topEpochH).abs() > 1e-4 ||
        (raw.pxPerHour - pxPerHour).abs() > 0.05) {
      final offset = _didInitialCenter
          ? (_safeScrollOffset() ?? fallbackOffset)
          : fallbackOffset;
      return _buildFrameSnapshot(offset);
    }
    return raw;
  }

  void _publishFrameSnapshot(double scrollOffset) {
    if (_disposed) return;
    final snap = _buildFrameSnapshot(scrollOffset);
    _frameNotifier.value = snap;
    _syncHiddenStaticLinkIds(snap.dockedById.keys);
  }

  void _syncHiddenStaticLinkIds(Iterable<String> dockedIds) {
    if (_disposed) return;
    final nextIds = <String>{...dockedIds, ..._liveAttachYById.keys};
    final prevIds = _dockedSessionIdsNotifier.value;
    if (prevIds.length != nextIds.length || !prevIds.containsAll(nextIds)) {
      _dockedSessionIdsNotifier.value = nextIds;
    }
  }

  void _scheduleLiveLinkFlush() {
    if (_liveLinkFlushScheduled || _disposed) return;
    _liveLinkFlushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _liveLinkFlushScheduled = false;
      if (_disposed || !mounted) return;
      _syncHiddenStaticLinkIds(_frameNotifier.value.dockedById.keys);
      _liveLinkRepaintTick.value++;
    });
  }

  /// Runs synchronously on EVERY scroll tick (touch drag, mouse wheel, fling,
  /// jumpTo, animateTo) — zero 1-frame delay and zero redundant computation.
  void _onScrollTick() {
    final sc = _attachedScrollCtrl;
    if (!mounted ||
        sc == null ||
        sc.positions.length != 1 ||
        !sc.position.hasContentDimensions) {
      return;
    }
    final pos = sc.position;
    final pixels = pos.pixels;
    final maxExtent = pos.maxScrollExtent;

    if (!_didInitialCenter || _extendingEdge) {
      _publishFrameSnapshot(pixels);
      return;
    }

    // Seamless upward auto-load (past) with atomic pixel & coordinate shift
    // so `viewingEpochH` and card coordinates never jump even for 1 frame!
    if (pixels < _edgeExtendThresholdPx && _pastSpanH < _lastMaxPastSpanH) {
      final addH = math.min(
        _lastZoomPreset.pastChunkH,
        _lastMaxPastSpanH - _pastSpanH,
      );
      if (addH > 1.0) {
        final addPx = addH * _lastPxPerHour;
        final nextPixels = pixels + addPx;
        _extendingEdge = true;
        _lastTopEpochH -= addH;
        _lastNowCanvasY += addPx;
        if (_lastPlacedTopYById.isNotEmpty) {
          _lastPlacedTopYById = {
            for (final e in _lastPlacedTopYById.entries) e.key: e.value + addPx,
          };
        }
        if (_lastNonSessionCards.isNotEmpty) {
          _lastNonSessionCards = [
            for (final c in _lastNonSessionCards)
              TimelinePlacedCard<Object>(
                id: c.id,
                anchorEpochH: c.anchorEpochH,
                trueAnchorY: c.trueAnchorY + addPx,
                cardTopY: c.cardTopY + addPx,
                estimatedHeight: c.estimatedHeight,
                anchorColors: c.anchorColors,
                payload: c.payload,
              ),
          ];
        }
        pos.correctPixels(nextPixels);
        _publishFrameSnapshot(nextPixels);
        setState(() => _pastSpanH += addH);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _extendingEdge = false;
          if (!mounted) return;
          final cur = _safeScrollOffset() ?? _frameNotifier.value.scrollOffset;
          _publishFrameSnapshot(cur);
        });
        return;
      }
    }

    _publishFrameSnapshot(pixels);

    // Seamless downward auto-load (future decay prediction)
    if (maxExtent - pixels < _edgeExtendThresholdPx &&
        _futureSpanH < _maxFutureSpanH) {
      final addH = math.min(
        _lastZoomPreset.futureChunkH,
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

  void _reportLiveCardAttachY(
    String sessionId,
    double? attachVpY, {
    bool fromDispose = false,
  }) {
    if (_disposed) return;
    final inBuildPhase =
        fromDispose ||
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks;
    if (attachVpY == null) {
      if (_liveAttachYById.remove(sessionId) != null) {
        if (inBuildPhase) {
          _scheduleLiveLinkFlush();
        } else {
          _syncHiddenStaticLinkIds(_frameNotifier.value.dockedById.keys);
          _liveLinkRepaintTick.value++;
        }
      }
      return;
    }
    final prev = _liveAttachYById[sessionId];
    if (prev == null || (prev - attachVpY).abs() > 0.35) {
      final added = prev == null;
      _liveAttachYById[sessionId] = attachVpY;
      if (inBuildPhase) {
        _scheduleLiveLinkFlush();
      } else {
        if (added) {
          _syncHiddenStaticLinkIds(_frameNotifier.value.dockedById.keys);
        }
        _liveLinkRepaintTick.value++;
      }
    }
  }

  double _currentCenterEpochH() {
    final offset = _safeScrollOffset() ?? _frameNotifier.value.scrollOffset;
    return _lastTopEpochH +
        (offset + _lastUnobstructedH * 0.5 - _canvasTopPad) /
            math.max(_lastPxPerHour, 0.5);
  }

  void _applyScaleAroundAnchor({
    required double nextPxPerHour,
    TimelineZoomPreset? nextPreset,
    bool clearCustom = false,
  }) {
    final sc = _attachedScrollCtrl;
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

    if (sc != null &&
        sc.positions.length == 1 &&
        sc.position.hasContentDimensions) {
      sc.position.correctPixels(nextPixels);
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
      final cur = _safeScrollOffset() ?? nextPixels;
      _publishFrameSnapshot(cur);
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
    final sc = _attachedScrollCtrl;
    if (sc == null ||
        sc.positions.length != 1 ||
        !sc.position.hasContentDimensions) {
      return;
    }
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

  List<Color> _sessionColors(
    TimelineSessionGroup s,
    ValenceAppController ctrl,
  ) {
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
    return colors;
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
        final pkPdCache = _ensurePkPdCache(ctrl);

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
                // Main bidirectional timeline area (horizontal axis + scrollable canvas)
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
                          _lastCtrl = ctrl;
                          _lastNowH = nowH;
                          _lastTopEpochH = topEpochH;
                          _lastNowCanvasY = _canvasTopPad;
                          _lastPxPerHour = pxPerHour;
                          _lastUnobstructedH = unobstructedH;
                          _lastMaxPastSpanH = maxPastSpanH;
                          _lastZoomPreset = zoomPreset;
                          _lastCompact = compact;
                          _lastAllSessions = const [];
                          _lastPlacedTopYById = const {};
                          _lastNonSessionCards = const [];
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
                        final visibleSessions = [
                          for (final s in allSessions)
                            if (s.anchorEpochH >= topEpochH - 24.0 &&
                                s.anchorEpochH <= bottomEpochH + 24.0)
                              s,
                        ];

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

                        final placedResult = _computePlacedCards(
                          t: t,
                          ctrl: ctrl,
                          visibleDoses: visibleDoses,
                          visibleSessions: visibleSessions,
                          visibleFeelings: visibleFeelings,
                          topEpochH: topEpochH,
                          bottomEpochH: bottomEpochH,
                          pxPerHour: pxPerHour,
                          compact: compact,
                        );
                        final nonSessionCards = [
                          for (final c in placedResult.cards)
                            if (c.payload is! TimelineSessionGroup) c,
                        ];

                        final viewLineY = unobstructedH * 0.5;
                        final nowCanvasY =
                            _canvasTopPad + (nowH - topEpochH) * pxPerHour;
                        final initialTargetOffset = math.max(
                          0.0,
                          nowCanvasY - viewLineY,
                        );

                        _lastCtrl = ctrl;
                        _lastNowH = nowH;
                        _lastTopEpochH = topEpochH;
                        _lastNowCanvasY = nowCanvasY;
                        _lastPxPerHour = pxPerHour;
                        _lastUnobstructedH = unobstructedH;
                        _lastMaxPastSpanH = maxPastSpanH;
                        _lastZoomPreset = zoomPreset;
                        _lastCompact = compact;
                        _lastAllSessions = allSessions;
                        _lastPlacedTopYById = placedResult.topYById;
                        _lastNonSessionCards = nonSessionCards;

                        // Keep snapshot aligned if engine/layout changed while already centered
                        if (_didInitialCenter) {
                          final curOffset =
                              _safeScrollOffset() ??
                              _frameNotifier.value.scrollOffset;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              _publishFrameSnapshot(
                                _safeScrollOffset() ?? curOffset,
                              );
                            }
                          });
                        }

                        return Column(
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
                                                _initialCenterScheduled = false;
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
                                                final maxExt = scrollController
                                                    .position
                                                    .maxScrollExtent;
                                                if (placedResult.canvasHeight >
                                                        scrollViewportH &&
                                                    maxExt <= 0.0) {
                                                  setState(() {});
                                                  return;
                                                }
                                                final target =
                                                    (nowCanvasY -
                                                            unobstructedH * 0.5)
                                                        .clamp(0.0, maxExt);
                                                _didInitialCenter = true;
                                                scrollController.jumpTo(target);
                                                final cur =
                                                    _frameNotifier.value;
                                                if ((cur.topEpochH -
                                                            _lastTopEpochH)
                                                        .abs() >
                                                    1e-4 ||
                                                    (cur.scrollOffset - target)
                                                            .abs() >
                                                        0.5) {
                                                  _publishFrameSnapshot(target);
                                                }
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
                                          child: _buildUnifiedTimelineCanvas(
                                            context: context,
                                            ctrl: ctrl,
                                            pkPdCache: pkPdCache,
                                            totalW: viewportW,
                                            leftPad: leftPad,
                                            rightPad: rightPad,
                                            railStartX: railStartX,
                                            railEndX: railEndX,
                                            cardLeftX: cardLeftX,
                                            cardWidth: cardWidth,
                                            tracks: tracks,
                                            placedCards: placedResult.cards,
                                            nonSessionCards: nonSessionCards,
                                            canvasHeight:
                                                placedResult.canvasHeight,
                                            labDots: labDots,
                                            topEpochH: topEpochH,
                                            bottomEpochH: bottomEpochH,
                                            nowH: nowH,
                                            pxPerHour: pxPerHour,
                                            initialTargetOffset:
                                                initialTargetOffset,
                                            compact: compact,
                                            tl: tl,
                                            loc: loc,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  // 3. Lightweight viewport chrome driven by the SAME single frame snapshot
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
                                            const topSafeY = 6.0;
                                            final bottomSafeY = math.max(
                                              topSafeY,
                                              unobstructedH - pillH - 6.0,
                                            );
                                            final rawNowTop =
                                                snap.nowVpY - pillH / 2;
                                            final clampedNowTop = rawNowTop
                                                .clamp(topSafeY, bottomSafeY);
                                            final pinnedTop =
                                                rawNowTop < topSafeY;
                                            final pinnedBottom =
                                                rawNowTop > bottomSafeY;
                                            final nowBtnText = pinnedTop
                                                ? '↑ ${tl.nowLabel}'
                                                : pinnedBottom
                                                ? '↓ ${tl.nowLabel}'
                                                : '• ${tl.nowLabel}';
                                            final nowPillCenterY =
                                                clampedNowTop + pillH / 2;

                                            final dynamicLinks =
                                                <TimelineLeaderLink>[];
                                            final dynamicSeen = <String>{};
                                            for (final d in snap.dockedList) {
                                              dynamicSeen.add(d.session.id);
                                              dynamicLinks.add(
                                                TimelineLeaderLink(
                                                  id: d.session.id,
                                                  trueAnchorY:
                                                      (_canvasTopPad +
                                                          (d
                                                                      .session
                                                                      .anchorEpochH -
                                                                  topEpochH) *
                                                              pxPerHour) -
                                                      snap.scrollOffset,
                                                  cardAttachY:
                                                      d.topY +
                                                      math.min(
                                                        26.0,
                                                        d.estimatedHeight *
                                                            0.42,
                                                      ),
                                                  colors: _sessionColors(
                                                    d.session,
                                                    ctrl,
                                                  ),
                                                  timeLabel: '',
                                                  showTimeLabel: false,
                                                ),
                                              );
                                            }
                                            // Keep live leader threads welded to cards mid-glide
                                            // while detaching from top down onto their timeline slot!
                                            for (final entry
                                                in _liveAttachYById.entries) {
                                              if (!dynamicSeen.add(entry.key)) {
                                                continue;
                                              }
                                              TimelineSessionGroup? found;
                                              for (final s in allSessions) {
                                                if (s.id == entry.key) {
                                                  found = s;
                                                  break;
                                                }
                                              }
                                              if (found == null) continue;
                                              dynamicLinks.add(
                                                TimelineLeaderLink(
                                                  id: found.id,
                                                  trueAnchorY:
                                                      (_canvasTopPad +
                                                          (found.anchorEpochH -
                                                                  topEpochH) *
                                                              pxPerHour) -
                                                      snap.scrollOffset,
                                                  cardAttachY: entry.value,
                                                  colors: _sessionColors(
                                                    found,
                                                    ctrl,
                                                  ),
                                                  timeLabel: '',
                                                  showTimeLabel: false,
                                                ),
                                              );
                                            }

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
                                                            viewingEpochH: snap
                                                                .viewingEpochH,
                                                            viewLineY:
                                                                viewLineY,
                                                            leftPad: leftPad,
                                                            rightPad: rightPad,
                                                            railStartX:
                                                                railStartX,
                                                            railEndX: railEndX,
                                                            cardLeftX:
                                                                cardLeftX,
                                                            isAlignedWithNow:
                                                                snap.alignedWithNow,
                                                            viewingTimeLabel:
                                                                formatTimeHM(
                                                                  snap.viewingEpochH *
                                                                      3600.0,
                                                                ),
                                                            nowPillCenterY:
                                                                nowPillCenterY,
                                                            dockedLinks:
                                                                dynamicLinks,
                                                            liveAttachYById:
                                                                _liveAttachYById,
                                                            repaint:
                                                                _liveLinkRepaintTick,
                                                          ),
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
                                                      behavior: HitTestBehavior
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
                                                              ? t.primary.soft
                                                              : t.primary.base,
                                                          border: Border.all(
                                                            color: t
                                                                .primary
                                                                .base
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
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color:
                                                                snap.alignedWithNow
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
    required List<TimelineSessionGroup> visibleSessions,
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
      for (final s in visibleSessions) {
        rawItems.add((
          id: s.id,
          anchorEpochH: s.anchorEpochH,
          trueAnchorY: yForEpochH(s.anchorEpochH),
          estimatedHeight: TimelineSessionCard.estimateHeight(s.doses.length),
          anchorColors: _sessionColors(s, ctrl),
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

  Widget _buildUnifiedTimelineCanvas({
    required BuildContext context,
    required ValenceAppController ctrl,
    required TimelinePkPdCache pkPdCache,
    required double totalW,
    required double leftPad,
    required double rightPad,
    required double railStartX,
    required double railEndX,
    required double cardLeftX,
    required double cardWidth,
    required List<VerticalCurveTrack> tracks,
    required List<TimelinePlacedCard<Object>> placedCards,
    required List<TimelinePlacedCard<Object>> nonSessionCards,
    required double canvasHeight,
    required List<({double epochH, Color color})> labDots,
    required double topEpochH,
    required double bottomEpochH,
    required double nowH,
    required double pxPerHour,
    required double initialTargetOffset,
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
          id: card.id,
          trueAnchorY: card.trueAnchorY,
          cardAttachY: card.cardAttachY,
          colors: card.anchorColors,
          timeLabel: compact ? '' : formatTimeHM(card.anchorEpochH * 3600.0),
          showTimeLabel: !compact,
        ),
    ];

    final placedSessions = <TimelinePlacedCard<TimelineSessionGroup>>[
      for (final card in placedCards)
        if (card.payload is TimelineSessionGroup)
          TimelinePlacedCard<TimelineSessionGroup>(
            id: card.id,
            anchorEpochH: card.anchorEpochH,
            trueAnchorY: card.trueAnchorY,
            cardTopY: card.cardTopY,
            estimatedHeight: card.estimatedHeight,
            anchorColors: card.anchorColors,
            payload: card.payload as TimelineSessionGroup,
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
            // 1. Static background curves, ticks & natural leader links (0 repaints during scroll)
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
                  hiddenLinkIds: _dockedSessionIdsNotifier,
                  scrubEpochH: _scrubEpochH,
                  labDots: labDots,
                ),
              ),
            ),
            // 2. Non-session cards (4-quadrant feelings & compact macro day pills)
            for (final card in nonSessionCards)
              Positioned(
                key: ValueKey('tl-card-${card.id}'),
                left: cardLeftX,
                top: card.cardTopY,
                width: cardWidth,
                child: switch (card.payload) {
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
            // 3. Single-instance dose session cards reading the precomputed
            //    frame snapshot with per-card independent async spring motion
            if (!compact)
              Positioned.fill(
                child: ValueListenableBuilder<_TimelineFrameSnapshot>(
                  valueListenable: _frameNotifier,
                  builder: (context, rawSnap, _) {
                    final snap = _alignedSnapshotForBuild(
                      rawSnap,
                      fallbackOffset: initialTargetOffset,
                      topEpochH: topEpochH,
                      pxPerHour: pxPerHour,
                    );
                    final renderList =
                        <
                          ({
                            TimelineSessionGroup session,
                            double canvasTopY,
                            double viewportTopY,
                            double estimatedHeight,
                            bool isDocked,
                            int dockIndex,
                          })
                        >[];
                    final seenIds = <String>{};

                    for (final card in placedSessions) {
                      final s = card.payload;
                      seenIds.add(s.id);
                      final d = snap.dockedById[s.id];
                      if (d != null) {
                        renderList.add((
                          session: s,
                          canvasTopY: snap.scrollOffset + d.topY,
                          viewportTopY: d.topY,
                          estimatedHeight: d.estimatedHeight,
                          isDocked: true,
                          dockIndex: snap.dockedIndexById[s.id] ?? 0,
                        ));
                      } else {
                        renderList.add((
                          session: s,
                          canvasTopY: card.cardTopY,
                          viewportTopY: card.cardTopY - snap.scrollOffset,
                          estimatedHeight: card.estimatedHeight,
                          isDocked: false,
                          dockIndex: 0,
                        ));
                      }
                    }
                    for (var i = 0; i < snap.dockedList.length; i++) {
                      final d = snap.dockedList[i];
                      if (seenIds.add(d.session.id)) {
                        renderList.add((
                          session: d.session,
                          canvasTopY: snap.scrollOffset + d.topY,
                          viewportTopY: d.topY,
                          estimatedHeight: d.estimatedHeight,
                          isDocked: true,
                          dockIndex: i,
                        ));
                      }
                    }

                    final dockedStatusLabel = snap.alignedWithNow
                        ? tl.dockedNowTag
                        : tl.dockedLiveTag(
                            formatCompactDateTimeFromHours(snap.viewingEpochH),
                          );

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final item in renderList)
                          Positioned(
                            key: ValueKey('tl-card-${item.session.id}'),
                            left: cardLeftX,
                            top: item.canvasTopY,
                            width: cardWidth,
                            child: _IndependentSpringCard(
                              sessionId: item.session.id,
                              targetViewportY: item.viewportTopY,
                              scrollOffset: snap.scrollOffset,
                              estimatedHeight: item.estimatedHeight,
                              isDocked: item.isDocked,
                              dockIndex: item.dockIndex,
                              animateEntry: _didInitialCenter && item.isDocked,
                              onLiveAttachYChanged: _reportLiveCardAttachY,
                              child: TimelineSessionCard(
                                ctrl: ctrl,
                                session: item.session,
                                mode: _mode,
                                evalEpochH: item.isDocked
                                    ? snap.viewingEpochH
                                    : item.session.anchorEpochH,
                                isDocked: item.isDocked,
                                dockedStatusLabel: item.isDocked
                                    ? dockedStatusLabel
                                    : null,
                                pkPdCache: pkPdCache,
                                onTapDose: (dose) => ctrl.workbench
                                    .openDoseInspector(dose.doseId, loc),
                                onOpenDayDetail: () => ctrl.workbench
                                    .openDayDetail(item.session.dayDate, loc),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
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

/// Per-card independent asynchronous exponential-damper follower.
///
/// Unlike a shared/restarting `AnimationController`, each card owns its own
/// lightweight [Ticker] and individual response rate (`omega`):
/// - Normal 1:1 scrolling and exact `natVpY == slotY` homing handoff have
///   **0ms lag** (instantaneous, zero stutter).
/// - When THIS card enters the top docked set or shifts to a different slot,
///   ONLY THIS card smoothly and asynchronously chases its new target without
///   restarting or coupling to sibling cards — and reports its live visual Y
///   so its cubic Bézier leader thread stays welded at 120Hz.
class _IndependentSpringCard extends StatefulWidget {
  const _IndependentSpringCard({
    required this.sessionId,
    required this.targetViewportY,
    required this.scrollOffset,
    required this.estimatedHeight,
    required this.isDocked,
    required this.dockIndex,
    required this.animateEntry,
    required this.onLiveAttachYChanged,
    required this.child,
  });

  final String sessionId;
  final double targetViewportY;
  final double scrollOffset;
  final double estimatedHeight;
  final bool isDocked;
  final int dockIndex;
  final bool animateEntry;
  final void Function(
    String sessionId,
    double? attachVpY, {
    bool fromDispose,
  })
  onLiveAttachYChanged;
  final Widget child;

  @override
  State<_IndependentSpringCard> createState() => _IndependentSpringCardState();
}

class _IndependentSpringCardState extends State<_IndependentSpringCard>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _visualOffsetY = 0.0;

  double get _attachOffset => math.min(26.0, widget.estimatedHeight * 0.42);

  /// Distinct natural response speed per card slot so multiple cards glide
  /// independently and asynchronously rather than as a rigid slab.
  double get _omega => (26.0 - widget.dockIndex * 3.5).clamp(16.0, 28.0);

  @override
  void initState() {
    super.initState();
    if (widget.animateEntry) {
      _visualOffsetY = -(widget.estimatedHeight + 14.0);
      _ensureTickerRunning();
    }
  }

  void _ensureTickerRunning() {
    if (_ticker != null) {
      if (!_ticker!.isActive) {
        _lastTick = Duration.zero;
        _ticker!.start();
      }
      return;
    }
    _lastTick = Duration.zero;
    _ticker = createTicker(_onTick)..start();
  }

  void _stopTicker() {
    _ticker?.stop();
    _lastTick = Duration.zero;
  }

  void _onTick(Duration elapsed) {
    final dtSec = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    // Frame-rate-independent exact exponential decay toward 0.0 (never restarts!)
    final decay = math.exp(-_omega * dtSec);
    final nextOffset = _visualOffsetY * decay;

    if (nextOffset.abs() < 0.35) {
      _visualOffsetY = 0.0;
      _stopTicker();
    } else {
      _visualOffsetY = nextOffset;
    }

    if (mounted) {
      setState(() {});
      _notifyLiveAttachY();
    }
  }

  void _notifyLiveAttachY() {
    if (widget.isDocked || _visualOffsetY != 0.0) {
      widget.onLiveAttachYChanged(
        widget.sessionId,
        widget.targetViewportY + _visualOffsetY + _attachOffset,
      );
    } else {
      widget.onLiveAttachYChanged(widget.sessionId, null);
    }
  }

  @override
  void didUpdateWidget(covariant _IndependentSpringCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldVisualVpY = oldWidget.targetViewportY + _visualOffsetY;
    final vpDelta = widget.targetViewportY - oldWidget.targetViewportY;
    final scrollDelta = widget.scrollOffset - oldWidget.scrollOffset;

    // Engage THIS card's independent asynchronous glide whenever its state
    // flips (docked <-> homed at exact timestamp) or its stack slot shifts
    // discretely — NEVER cancelling an active mid-glide during continuous scroll!
    final nonScrollJump = (vpDelta + scrollDelta).abs();
    final stateFlipped = widget.isDocked != oldWidget.isDocked;
    final isDiscreteShift =
        stateFlipped ||
        (vpDelta.abs() > 12.0 &&
            nonScrollJump > 12.0 &&
            (widget.isDocked || oldWidget.isDocked));

    if (isDiscreteShift && (oldVisualVpY - widget.targetViewportY).abs() > 1.0) {
      _visualOffsetY = (oldVisualVpY - widget.targetViewportY).clamp(
        -600.0,
        600.0,
      );
      _ensureTickerRunning();
    }

    if (stateFlipped || _visualOffsetY != 0.0 || widget.isDocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyLiveAttachY();
      });
    }
  }

  @override
  void dispose() {
    widget.onLiveAttachYChanged(widget.sessionId, null, fromDispose: true);
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_visualOffsetY == 0.0) return widget.child;
    return Transform.translate(
      offset: Offset(0, _visualOffsetY),
      child: widget.child,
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
