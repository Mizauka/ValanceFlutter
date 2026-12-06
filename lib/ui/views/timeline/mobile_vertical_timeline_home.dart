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

    double natCanvasY(TimelineSessionGroup s) {
      final placed = _lastPlacedTopYById[s.id];
      if (placed != null) return placed;
      return _canvasTopPad +
          (s.anchorEpochH - _lastTopEpochH) * _lastPxPerHour -
          24.0;
    }

    // Feelings occupy their own independent right-hand lane, so left-lane
    // docked dose cards NEVER collide with or get bumped by feeling inserts.
    final dockedList = selectDockedActiveSessions(
      allSessions: _lastAllSessions,
      activeSubstanceKeys: activeKeys,
      doseKeysOf: cache.keysForDose,
      viewingEpochH: viewEpochH,
      naturalViewportYOf: (s) => natCanvasY(s) - scrollOffset,
      estimateHeightOf: (s) =>
          TimelineSessionCard.estimateHeight(s.doses.length),
      unobstructedH: _lastUnobstructedH,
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

                        final leftPad = math.min(scale.panePad, 12.0);
                        final rightPad = math.min(scale.panePad, 12.0);
                        const timeColW = 46.0;
                        final railStartX = leftPad + timeColW + 6.0;
                        final railSpanW = (viewportW * 0.145).clamp(48.0, 68.0);
                        final railEndX = railStartX + railSpanW;
                        final cardLeftX = railEndX + 8.0;
                        final cardZoneWidth = math.max(
                          170.0,
                          viewportW - cardLeftX - rightPad,
                        );
                        const laneGap = 6.0;
                        final laneWidth = math.max(
                          82.0,
                          (cardZoneWidth - laneGap) / 2.0,
                        );
                        final doseLaneLeftX = cardLeftX;
                        final feelingLaneLeftX =
                            doseLaneLeftX + laneWidth + laneGap;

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
                        _lastPlacedTopYById = placedResult.doseTopYById;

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
                                            cardZoneWidth: cardZoneWidth,
                                            doseLaneLeftX: doseLaneLeftX,
                                            feelingLaneLeftX: feelingLaneLeftX,
                                            laneWidth: laneWidth,
                                            tracks: tracks,
                                            placedSessions:
                                                placedResult.doseCards,
                                            placedFeelings:
                                                placedResult.feelingCards,
                                            placedDaySummaries:
                                                placedResult.daySummaryCards,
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
                                                        24.0,
                                                        d.estimatedHeight *
                                                            0.48,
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
    List<TimelinePlacedCard<TimelineSessionGroup>> doseCards,
    List<TimelinePlacedCard<FeelingEntry>> feelingCards,
    List<TimelinePlacedCard<TimelineDaySummary>> daySummaryCards,
    Map<String, double> doseTopYById,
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

    List<TimelinePlacedCard<TimelineSessionGroup>> doseCards = const [];
    List<TimelinePlacedCard<FeelingEntry>> feelingCards = const [];
    List<TimelinePlacedCard<TimelineDaySummary>> daySummaryCards = const [];

    if (compact) {
      final summaries = buildTimelineDaySummaries(
        doses: visibleDoses,
        feelings: visibleFeelings,
        resolveDrug: ctrl.engine.getDrug,
      );
      final summaryItems = [
        for (final s in summaries)
          (
            id: 'day-${s.dayKey}',
            anchorEpochH: s.anchorEpochH,
            trueAnchorY: yForEpochH(s.anchorEpochH),
            estimatedHeight: TimelineCompactDayCard.estimatedHeight,
            anchorColors: [
              for (final ck in s.colorKeys)
                ctrl.colors.getSubstanceFlutterColor(ck),
              if (s.colorKeys.isEmpty && s.feelings.isNotEmpty)
                vlQuadrantColor(
                  s.feelings.first.valence,
                  s.feelings.first.arousal,
                  t,
                ),
            ],
            payload: s,
          ),
      ];
      daySummaryCards = resolveTimelineCardLayout<TimelineDaySummary>(
        items: summaryItems,
        minTopY: _canvasTopPad + 8.0,
        verticalGap: 8.0,
      );
    } else {
      // Solve anti-overlap independently per half-width lane so inserting or
      // shifting a feeling card in the right lane NEVER jumps dose cards in the
      // left lane (and vice versa).
      final doseItems = [
        for (final s in visibleSessions)
          (
            id: s.id,
            anchorEpochH: s.anchorEpochH,
            trueAnchorY: yForEpochH(s.anchorEpochH),
            estimatedHeight: TimelineSessionCard.estimateHeight(s.doses.length),
            anchorColors: _sessionColors(s, ctrl),
            payload: s,
          ),
      ];
      final feelingItems = [
        for (final f in visibleFeelings)
          (
            id: 'feeling-${f.id}',
            anchorEpochH: f.timeH,
            trueAnchorY: yForEpochH(f.timeH),
            estimatedHeight: TimelineFeelingCard.estimateHeight(f),
            anchorColors: [vlQuadrantColor(f.valence, f.arousal, t)],
            payload: f,
          ),
      ];
      doseCards = resolveTimelineCardLayout<TimelineSessionGroup>(
        items: doseItems,
        minTopY: _canvasTopPad + 8.0,
        verticalGap: 8.0,
      );
      feelingCards = resolveTimelineCardLayout<FeelingEntry>(
        items: feelingItems,
        minTopY: _canvasTopPad + 8.0,
        verticalGap: 8.0,
      );
    }

    final timeSpanHeight =
        _canvasTopPad +
        (bottomEpochH - topEpochH) * pxPerHour +
        _canvasBottomPad;
    var cardsMaxBottom = 0.0;
    for (final c in doseCards) {
      cardsMaxBottom = math.max(
        cardsMaxBottom,
        c.cardTopY + c.estimatedHeight + _canvasBottomPad,
      );
    }
    for (final c in feelingCards) {
      cardsMaxBottom = math.max(
        cardsMaxBottom,
        c.cardTopY + c.estimatedHeight + _canvasBottomPad,
      );
    }
    for (final c in daySummaryCards) {
      cardsMaxBottom = math.max(
        cardsMaxBottom,
        c.cardTopY + c.estimatedHeight + _canvasBottomPad,
      );
    }
    final canvasHeight = math.max(
      420.0,
      math.max(timeSpanHeight, cardsMaxBottom),
    );
    final doseTopYById = <String, double>{
      for (final c in doseCards) c.id: c.cardTopY,
    };
    return (
      doseCards: doseCards,
      feelingCards: feelingCards,
      daySummaryCards: daySummaryCards,
      doseTopYById: doseTopYById,
      canvasHeight: canvasHeight,
    );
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
    required double cardZoneWidth,
    required double doseLaneLeftX,
    required double feelingLaneLeftX,
    required double laneWidth,
    required List<VerticalCurveTrack> tracks,
    required List<TimelinePlacedCard<TimelineSessionGroup>> placedSessions,
    required List<TimelinePlacedCard<FeelingEntry>> placedFeelings,
    required List<TimelinePlacedCard<TimelineDaySummary>> placedDaySummaries,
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
      for (final card in placedSessions)
        TimelineLeaderLink(
          id: card.id,
          trueAnchorY: card.trueAnchorY,
          cardAttachY: card.cardAttachY,
          colors: card.anchorColors,
          timeLabel: formatTimeHM(card.anchorEpochH * 3600.0),
          showTimeLabel: true,
          targetX: doseLaneLeftX,
          strokeAlpha: 0.42,
        ),
      for (final card in placedFeelings)
        TimelineLeaderLink(
          id: card.id,
          trueAnchorY: card.trueAnchorY,
          cardAttachY: card.cardAttachY,
          colors: card.anchorColors,
          timeLabel: formatTimeHM(card.anchorEpochH * 3600.0),
          showTimeLabel: true,
          targetX: feelingLaneLeftX,
          strokeAlpha: 0.24,
        ),
      for (final card in placedDaySummaries)
        TimelineLeaderLink(
          id: card.id,
          trueAnchorY: card.trueAnchorY,
          cardAttachY: card.cardAttachY,
          colors: card.anchorColors,
          timeLabel: '',
          showTimeLabel: false,
          targetX: cardLeftX,
          strokeAlpha: 0.42,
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
            // 2a. Compact macro day pills (full card-zone width when zoomed to Week/Month)
            if (compact)
              for (final card in placedDaySummaries)
                Positioned(
                  key: ValueKey('tl-card-${card.id}'),
                  left: cardLeftX,
                  top: card.cardTopY,
                  width: cardZoneWidth,
                  child: TimelineCompactDayCard(
                    ctrl: ctrl,
                    summary: card.payload,
                    onTap: () =>
                        ctrl.workbench.openDayDetail(card.payload.dayDate, loc),
                  ),
                ),
            // 2b. Independent RIGHT half-width lane: 4-quadrant feeling cards
            //     with per-card async spring motion (0 rebuilds on scroll, zero
            //     collision or jump against left-lane dose cards!)
            if (!compact)
              for (final card in placedFeelings)
                Positioned(
                  key: ValueKey('tl-card-${card.id}'),
                  left: feelingLaneLeftX,
                  top: card.cardTopY,
                  width: laneWidth,
                  child: _IndependentCanvasCard(
                    canvasTopY: card.cardTopY,
                    topEpochH: topEpochH,
                    pxPerHour: pxPerHour,
                    animateEntry: _didInitialCenter,
                    child: TimelineFeelingCard(
                      ctrl: ctrl,
                      feeling: card.payload,
                      nowH: nowH,
                      onTap: () => ctrl.workbench.openFeelingInspector(
                        card.payload.id,
                        loc,
                      ),
                    ),
                  ),
                ),
            // 3. Independent LEFT half-width lane: single-instance dose session
            //    cards with per-card async spring motion & live Viewing Axis sync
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
                            left: doseLaneLeftX,
                            top: item.canvasTopY,
                            width: laneWidth,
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

  double get _attachOffset => math.min(24.0, widget.estimatedHeight * 0.48);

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
    // flips (docked <-> homed) or its slot shifts due to relayout — NEVER
    // cancelling an active mid-glide during continuous 1:1 scrolling!
    final nonScrollJump = (vpDelta + scrollDelta).abs();
    final stateFlipped = widget.isDocked != oldWidget.isDocked;
    final isDiscreteShift =
        stateFlipped || (vpDelta.abs() > 2.0 && nonScrollJump > 2.0);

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

/// Per-card independent asynchronous spring wrapper for right-lane feeling
/// cards: incurs **0 rebuilds during 120Hz scrolling**, gently fades/glides in
/// when a new feeling is inserted, and independently springs any sibling
/// feeling that shifts within the right lane — with zero jump and zero
/// coupling to left-lane dose cards.
class _IndependentCanvasCard extends StatefulWidget {
  const _IndependentCanvasCard({
    required this.canvasTopY,
    required this.topEpochH,
    required this.pxPerHour,
    required this.animateEntry,
    required this.child,
  });

  final double canvasTopY;
  final double topEpochH;
  final double pxPerHour;
  final bool animateEntry;
  final Widget child;

  @override
  State<_IndependentCanvasCard> createState() => _IndependentCanvasCardState();
}

class _IndependentCanvasCardState extends State<_IndependentCanvasCard>
    with SingleTickerProviderStateMixin {
  static const double _omega = 22.0;

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _visualOffsetY = 0.0;
  double _opacity = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.animateEntry) {
      _visualOffsetY = 10.0;
      _opacity = 0.0;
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

  void _onTick(Duration elapsed) {
    final dtSec = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    final decay = math.exp(-_omega * dtSec);
    final nextOffset = _visualOffsetY * decay;
    final nextOpacity = 1.0 - (1.0 - _opacity) * decay;

    final offsetDone = nextOffset.abs() < 0.35;
    final opacityDone = (1.0 - nextOpacity).abs() < 0.015;
    if (offsetDone && opacityDone) {
      _visualOffsetY = 0.0;
      _opacity = 1.0;
      _ticker?.stop();
      _lastTick = Duration.zero;
    } else {
      _visualOffsetY = offsetDone ? 0.0 : nextOffset;
      _opacity = opacityDone ? 1.0 : nextOpacity;
    }

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant _IndependentCanvasCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final axisUnchanged =
        (widget.topEpochH - oldWidget.topEpochH).abs() < 1e-4 &&
        (widget.pxPerHour - oldWidget.pxPerHour).abs() < 0.05;
    if (!axisUnchanged) {
      // Auto-extend or zoom coordinate remap: stay locked with 0ms jump.
      return;
    }
    final oldVisualY = oldWidget.canvasTopY + _visualOffsetY;
    final delta = oldVisualY - widget.canvasTopY;
    if (delta.abs() > 1.0) {
      _visualOffsetY = delta.clamp(-300.0, 300.0);
      _ensureTickerRunning();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget result = widget.child;
    if (_visualOffsetY != 0.0) {
      result = Transform.translate(
        offset: Offset(0, _visualOffsetY),
        child: result,
      );
    }
    if (_opacity < 1.0) {
      result = Opacity(opacity: _opacity.clamp(0.0, 1.0), child: result);
    }
    return result;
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
