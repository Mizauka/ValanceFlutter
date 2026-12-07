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
    required this.topAvoidY,
    required this.bottomAvoidY,
    required this.dockedList,
    required this.dockedById,
    required this.dockedIndexById,
    required this.liveActiveSessionIds,
  });

  static const _TimelineFrameSnapshot empty = _TimelineFrameSnapshot(
    scrollOffset: 0.0,
    topEpochH: 0.0,
    pxPerHour: 0.0,
    viewingEpochH: 0.0,
    nowVpY: 0.0,
    alignedWithNow: true,
    topAvoidY: 8.0,
    bottomAvoidY: 500.0,
    dockedList: [],
    dockedById: {},
    dockedIndexById: {},
    liveActiveSessionIds: {},
  );

  final double scrollOffset;
  final double topEpochH;
  final double pxPerHour;
  final double viewingEpochH;
  final double nowVpY;
  final bool alignedWithNow;
  final double topAvoidY;
  final double bottomAvoidY;
  final List<TimelineDockedSession> dockedList;
  final Map<String, TimelineDockedSession> dockedById;
  final Map<String, int> dockedIndexById;
  final Set<String> liveActiveSessionIds;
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
  static const double _stickyStackGap = 6.0;
  static const double _floatingStateNotesTopPad = 6.0;
  static const double _floatingAvoidGap = 8.0;
  static const double _doseAnchorTopOffset = 0.0;
  static const double _doseAttachOffsetY = 18.0;
  static const double _feelingAnchorTopOffset = 32.25;
  static const double _edgeExtendThresholdPx = 360.0;
  static const double _maxFutureSpanH = 30.0 * 24.0;
  static const double _nowAlignTolerancePx = 8.0;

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

  void _attachScrollController(ScrollController sc) {
    if (identical(_attachedScrollCtrl, sc)) return;
    _attachedScrollCtrl?.removeListener(_onScrollTick);
    _attachedScrollCtrl = sc;
    _attachedScrollCtrl!.addListener(_onScrollTick);
  }

  TimelinePkPdCache _ensurePkPdCache(ValenceAppController ctrl) {
    _attachColorsStore(ctrl.colors);
    final rev = ctrl.engine.revision;
    final tol = ctrl.prefs.toleranceAttenuationEnabled;
    final loc = ctrl.locale.locale;
    final existing = _pkPdCache;
    if (existing != null &&
        _cachedEngineRevision == rev &&
        _cachedApplyTolerance == tol &&
        _cachedLocale == loc &&
        _cachedColorsVersion == _colorsVersion) {
      return existing;
    }
    _cachedEngineRevision = rev;
    _cachedApplyTolerance = tol;
    _cachedLocale = loc;
    _cachedColorsVersion = _colorsVersion;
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
        topAvoidY: _lastTopAvoidY,
        bottomAvoidY: _lastBottomAvoidY,
        dockedList: const [],
        dockedById: const {},
        dockedIndexById: const {},
        liveActiveSessionIds: const {},
      );
    }

    final activeKeys = resolveActiveSubstanceKeysAt(
      ctrl: ctrl,
      evalEpochH: viewEpochH,
      cache: cache,
      allSessions: _lastAllSessions,
    );

    final liveActiveSessionIds = selectLiveActiveSessionIds(
      allSessions: _lastAllSessions,
      activeSubstanceKeys: activeKeys,
      doseKeysOf: cache.keysForDose,
      viewingEpochH: viewEpochH,
    );

    double natCanvasY(TimelineSessionGroup s) {
      final placed = _lastPlacedTopYById[s.id];
      if (placed != null) return placed;
      return _canvasTopPad +
          (s.anchorEpochH - _lastTopEpochH) * _lastPxPerHour -
          _doseAnchorTopOffset;
    }

    // Feelings occupy the independent left lane over the curve rail, while
    // right-lane docked dose cards avoid BOTH the top floating Status Watch
    // (`_lastTopAvoidY`, locked to collapsed height) and bottom Tolerance /
    // viewport ceiling (`_lastBottomAvoidY`), progressively compressing through
    // `full (64.5px) -> noBar (50.5px) -> minimal (34.5px)` whenever crowded.
    final dockedList = selectDockedActiveSessions(
      allSessions: _lastAllSessions,
      activeSubstanceKeys: activeKeys,
      doseKeysOf: cache.keysForDose,
      viewingEpochH: viewEpochH,
      naturalViewportYOf: (s) => natCanvasY(s) - scrollOffset,
      estimateHeightOf: (s) =>
          TimelineSessionCard.estimateHeight(s.doses.length),
      estimateHeightForDensity: (s, density) =>
          TimelineSessionCard.estimateHeight(s.doses.length, density: density),
      unobstructedH: _lastUnobstructedH,
      stickyTopPad: _lastTopAvoidY,
      stackGap: _stickyStackGap,
      maxStackBottomY: _lastBottomAvoidY,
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
      topAvoidY: _lastTopAvoidY,
      bottomAvoidY: _lastBottomAvoidY,
      dockedList: dockedList,
      dockedById: dockedById,
      dockedIndexById: dockedIndexById,
      liveActiveSessionIds: liveActiveSessionIds,
    );
  }

  /// Ensures consumers in `build()` NEVER read a stale 1-frame-behind snapshot
  /// (e.g. on initial mount before jumpTo, or immediately after `_pastSpanH`
  /// auto-extend / zoom / window resize / floating module toggle) without
  /// mutating notifiers during build.
  _TimelineFrameSnapshot _alignedSnapshotForBuild(
    _TimelineFrameSnapshot raw, {
    required double fallbackOffset,
    required double topEpochH,
    required double pxPerHour,
  }) {
    if (!_didInitialCenter ||
        (raw.topEpochH - topEpochH).abs() > 1e-4 ||
        (raw.pxPerHour - pxPerHour).abs() > 0.05 ||
        (raw.topAvoidY - _lastTopAvoidY).abs() > 0.5 ||
        (raw.bottomAvoidY - _lastBottomAvoidY).abs() > 0.5) {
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
    _syncOffCanvasDocked(snap.dockedList);
    _syncHiddenStaticLinkIds(snap.dockedById.keys);
  }

  void _syncOffCanvasDocked(List<TimelineDockedSession> dockedList) {
    if (_disposed) return;
    final activeOffCanvasById = <String, TimelineSessionGroup>{
      for (final d in dockedList)
        if (!_lastPlacedTopYById.containsKey(d.session.id))
          d.session.id: d.session,
    };

    // Keep exiting off-canvas cards mounted until their gentle upward fade-out
    // finishes so scrolling forward never pops old depot cards out in 0ms.
    if (_didInitialCenter && !_extendingEdge) {
      for (final prev in _offCanvasDockedNotifier.value) {
        if (activeOffCanvasById.containsKey(prev.id) ||
            _lastPlacedTopYById.containsKey(prev.id)) {
          _exitingOffCanvasIds.remove(prev.id);
          _exitingOffCanvasSessions.remove(prev.id);
        } else if (!_exitingOffCanvasIds.contains(prev.id)) {
          _exitingOffCanvasIds.add(prev.id);
          _exitingOffCanvasSessions[prev.id] = prev;
        }
      }
    } else {
      _exitingOffCanvasIds.clear();
      _exitingOffCanvasSessions.clear();
    }

    _exitingOffCanvasIds.removeWhere(
      (id) =>
          activeOffCanvasById.containsKey(id) ||
          _lastPlacedTopYById.containsKey(id),
    );
    _exitingOffCanvasSessions.removeWhere(
      (id, _) => !_exitingOffCanvasIds.contains(id),
    );

    final next = <TimelineSessionGroup>[
      ...activeOffCanvasById.values,
      for (final id in _exitingOffCanvasIds) ?_exitingOffCanvasSessions[id],
    ];
    final prev = _offCanvasDockedNotifier.value;
    var same = prev.length == next.length;
    if (same) {
      for (var i = 0; i < prev.length; i++) {
        if (prev[i].id != next[i].id) {
          same = false;
          break;
        }
      }
    }
    if (!same) {
      _offCanvasDockedNotifier.value = next;
    }
  }

  void _onOffCanvasExitComplete(String sessionId) {
    if (_disposed) return;
    if (_exitingOffCanvasIds.remove(sessionId)) {
      _exitingOffCanvasSessions.remove(sessionId);
      _syncOffCanvasDocked(_frameNotifier.value.dockedList);
    }
  }

  void _syncHiddenStaticLinkIds(Iterable<String> dockedIds) {
    if (_disposed) return;
    final nextIds = <String>{...dockedIds, ..._liveMovingLinks.keys};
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

  void _reportLiveCardLink(
    String sessionId,
    TimelineLiveLinkState? state, {
    bool fromDispose = false,
  }) {
    if (_disposed) return;
    final inBuildPhase =
        fromDispose ||
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks;
    if (state == null) {
      if (_liveMovingLinks.remove(sessionId) != null) {
        if (inBuildPhase) {
          _scheduleLiveLinkFlush();
        } else {
          _syncHiddenStaticLinkIds(_frameNotifier.value.dockedById.keys);
          _liveLinkRepaintTick.value++;
        }
      }
      return;
    }
    final prev = _liveMovingLinks[sessionId];
    if (prev == null || (prev.attachVpY - state.attachVpY).abs() > 0.25) {
      final added = prev == null;
      _liveMovingLinks[sessionId] = state;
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
    _lastTopEpochH = nextTopEpochH;
    _lastPxPerHour = nextPxPerHour;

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
    ValenceAppController ctrl, [
    TimelinePkPdCache? cache,
  ]) {
    final effectiveCache = cache ?? _pkPdCache;
    if (effectiveCache != null) {
      return [for (final d in s.doses) effectiveCache.colorFor(d, ctrl)];
    }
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
        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;
        final isMoodOnlyTimeline =
            isFeelingsOnly || (allDoses.isEmpty && allFeelings.isNotEmpty);
        final hasAnyRecords = isFeelingsOnly
            ? allFeelings.isNotEmpty
            : (allDoses.isNotEmpty || allFeelings.isNotEmpty);

        final todayPlanItems = isMoodOnlyTimeline
            ? const <TodayPlanSlotItem>[]
            : buildTodayPlanItems(ctrl.engine.plans, allDoses, now);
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

                        final showStateNotes =
                            ctrl.prefs.timelineShowStateNotes;
                        final showToleranceCard =
                            !isMoodOnlyTimeline &&
                            ctrl.prefs.timelineShowToleranceCard;
                        final hasAdvice = ctrl.feelings.advice.isNotEmpty;
                        final effectiveStateNotesExpanded =
                            showStateNotes && hasAdvice && _stateNotesExpanded;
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
                                (_lastTopEpochH - topEpochH).abs() < 1e-4 &&
                                (_lastPxPerHour - pxPerHour).abs() > 0.05)
                            ? _currentCenterEpochH()
                            : null;

                        _lastCtrl = ctrl;
                        _lastNowH = nowH;
                        _lastTopEpochH = topEpochH;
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
                        // viewport height changed (e.g. DDI banner appeared).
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
                                sc.position.correctPixels(preserved);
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
    bool wideFeelingCards = false,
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
            estimatedHeight: TimelineFeelingCard.estimateHeight(
              f,
              wide: wideFeelingCards,
            ),
            anchorColors: [vlQuadrantColor(f.valence, f.arousal, t)],
            payload: f,
          ),
      ];
      doseCards = resolveTimelineCardLayout<TimelineSessionGroup>(
        items: doseItems,
        minTopY: _canvasTopPad + 8.0,
        verticalGap: 6.0,
        anchorTopOffset: _doseAnchorTopOffset,
        attachOffsetY: _doseAttachOffsetY,
      );
      final feelingAnchorOffset = wideFeelingCards
          ? TimelineFeelingCard.wideCardHeight * 0.5
          : _feelingAnchorTopOffset;
      feelingCards = resolveTimelineCardLayout<FeelingEntry>(
        items: feelingItems,
        minTopY: _canvasTopPad + 8.0,
        verticalGap: 6.0,
        anchorTopOffset: feelingAnchorOffset,
        attachOffsetY: feelingAnchorOffset,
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
    required double scrollViewportH,
    required double unobstructedH,
    required double viewLineY,
    required bool showStateNotes,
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
    required double topAvoidY,
    required double bottomAvoidY,
    required bool clipTopAvoid,
    required bool clipBottomAvoid,
    required bool compact,
    bool wideFeelingCards = false,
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
          strokeAlpha: 0.34,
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
          strokeAlpha: 0.45,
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
          strokeAlpha: 0.38,
        ),
    ];

    void updateScrub(Offset localPos) {
      if (localPos.dx < railStartX - 16 || localPos.dx > railEndX + 12) return;
      final epochH = topEpochH + (localPos.dy - _canvasTopPad) / pxPerHour;
      if (epochH >= topEpochH && epochH <= bottomEpochH) {
        setState(() => _scrubEpochH = epochH);
      }
    }

    final initialBuildSnap = _alignedSnapshotForBuild(
      _frameNotifier.value,
      fallbackOffset: initialTargetOffset,
      topEpochH: topEpochH,
      pxPerHour: pxPerHour,
    );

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
            // 1a. Heavy static background curves, grid & hour ticks isolated in
            //     its own RepaintBoundary (0 repaints during scroll or springs!)
            Positioned.fill(
              child: RepaintBoundary(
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
                    paintLinksInline: false,
                    scrubEpochH: _scrubEpochH,
                    labDots: labDots,
                  ),
                ),
              ),
            ),
            // 1b. Featherweight static leader links layer (< 0.15ms repaint only
            //     when a moving card hides/restores its static homed thread)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: TimelineStaticLinksPainter(
                    tokens: t,
                    links: links,
                    nowY: yForEpochH(nowH),
                    leftPad: leftPad,
                    railStartX: railStartX,
                    cardLeftX: cardLeftX,
                    hiddenLinkIds: _dockedSessionIdsNotifier,
                  ),
                ),
              ),
            ),
            // 1c. Stationary viewing-axis crosshair, live curve dots, and live
            //     docked leader threads: painted strictly ABOVE curves and
            //     strictly BEHIND all dose & feeling cards.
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
                  const pillH = 24.0;
                  final topSafeY = showStateNotes ? topAvoidY : 6.0;
                  final bottomSafeY = math.max(
                    topSafeY,
                    unobstructedH - pillH - 6.0,
                  );
                  final clampedNowTop = (snap.nowVpY - pillH / 2).clamp(
                    topSafeY,
                    bottomSafeY,
                  );
                  final nowPillCenterY = clampedNowTop + pillH / 2;
                  final dynamicLinks = <TimelineLeaderLink>[
                    for (final d in snap.dockedList)
                      TimelineLeaderLink(
                        id: d.session.id,
                        trueAnchorY:
                            (_canvasTopPad +
                                (d.session.anchorEpochH - topEpochH) *
                                    pxPerHour) -
                            snap.scrollOffset,
                        cardAttachY:
                            d.topY +
                            math.min(
                              _doseAttachOffsetY,
                              d.estimatedHeight * 0.48,
                            ),
                        colors: _sessionColors(d.session, ctrl, pkPdCache),
                        timeLabel: '',
                        showTimeLabel: false,
                      ),
                  ];
                  return Transform.translate(
                    offset: Offset(0, snap.scrollOffset),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: totalW,
                        height: scrollViewportH,
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: TimelineViewingAxisPainter(
                                tokens: t,
                                tracks: tracks,
                                viewingEpochH: snap.viewingEpochH,
                                viewLineY: viewLineY,
                                leftPad: leftPad,
                                rightPad: rightPad,
                                railStartX: railStartX,
                                railEndX: railEndX,
                                cardLeftX: cardLeftX,
                                isAlignedWithNow: snap.alignedWithNow,
                                viewingTimeLabel: formatTimeHM(
                                  snap.viewingEpochH * 3600.0,
                                ),
                                nowPillCenterY: nowPillCenterY,
                                dockedLinks: dynamicLinks,
                                liveMovingLinks: _liveMovingLinks,
                                topEpochH: topEpochH,
                                pxPerHour: pxPerHour,
                                topPad: _canvasTopPad,
                                scrollOffset: snap.scrollOffset,
                                repaint: _liveLinkRepaintTick,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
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
            // 2b. Independent LEFT lane overlaid directly over the expanded
            //     curve rail (`railStartX+6 .. railEndX`, with 100% flush to
            //     the feeling card's right edge): 4-quadrant feeling cards with
            //     per-card GPU-composited async spring (0 rebuilds on scroll).
            if (!compact)
              for (final card in placedFeelings)
                Positioned(
                  key: ValueKey('tl-slot-${card.id}'),
                  left: feelingLaneLeftX,
                  top: card.cardTopY,
                  width: laneWidth,
                  child: _IndependentCanvasCard(
                    canvasTopY: card.cardTopY,
                    topEpochH: topEpochH,
                    pxPerHour: pxPerHour,
                    animateEntry: _didInitialCenter,
                    child: RepaintBoundary(
                      key: ValueKey('tl-card-${card.id}'),
                      child: TimelineFeelingCard(
                        ctrl: ctrl,
                        feeling: card.payload,
                        nowH: nowH,
                        wide: wideFeelingCards,
                        onTap: () => ctrl.workbench.openFeelingInspector(
                          card.payload.id,
                          loc,
                        ),
                      ),
                    ),
                  ),
                ),
            // 3. Independent RIGHT dose lane (placed sessions + off-canvas
            //    docked sessions) clipped cleanly to `[topAvoidY .. bottomAvoidY]`
            //    via zero-rebuild GPU CustomClipper so dose cards NEVER bleed
            //    behind the top floating Status Watch or bottom Tolerance/Stats!
            if (!compact)
              Positioned.fill(
                child: ClipRect(
                  clipper: _DoseLaneSafeZoneClipper(
                    frameListenable: _frameNotifier,
                    fallbackScrollOffset: initialTargetOffset,
                    topAvoidY: topAvoidY,
                    bottomAvoidY: bottomAvoidY,
                    clipTop: clipTopAvoid,
                    clipBottom: clipBottomAvoid,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final card in placedSessions)
                        Positioned(
                          key: ValueKey('tl-slot-${card.payload.id}'),
                          left: doseLaneLeftX,
                          top: card.cardTopY,
                          width: laneWidth,
                          child: _ReactiveSessionCard(
                            session: card.payload,
                            baseCanvasTopY: card.cardTopY,
                            canvasTopEpochH: topEpochH,
                            isOffCanvasPlaceholder: false,
                            frameListenable: _frameNotifier,
                            initialSnapshot: initialBuildSnap,
                            ctrl: ctrl,
                            pkPdCache: pkPdCache,
                            mode: _mode,
                            tl: tl,
                            loc: loc,
                            sessionColors: card.anchorColors,
                            animateEntry: false,
                            isMotionEnabled: () =>
                                _didInitialCenter && !_extendingEdge,
                            onLiveLinkChanged: _reportLiveCardLink,
                          ),
                        ),
                      Positioned.fill(
                        child:
                            ValueListenableBuilder<List<TimelineSessionGroup>>(
                              valueListenable: _offCanvasDockedNotifier,
                              builder: (context, offCanvasList, _) {
                                final activeOffCanvas = _didInitialCenter
                                    ? offCanvasList
                                    : [
                                        for (final d
                                            in initialBuildSnap.dockedList)
                                          if (!_lastPlacedTopYById.containsKey(
                                            d.session.id,
                                          ))
                                            d.session,
                                      ];
                                if (activeOffCanvas.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                final curSnap = _alignedSnapshotForBuild(
                                  _frameNotifier.value,
                                  fallbackOffset: initialTargetOffset,
                                  topEpochH: topEpochH,
                                  pxPerHour: pxPerHour,
                                );
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    for (final s in activeOffCanvas)
                                      Positioned(
                                        key: ValueKey('tl-slot-off-${s.id}'),
                                        left: doseLaneLeftX,
                                        top: 0.0,
                                        width: laneWidth,
                                        child: _ReactiveSessionCard(
                                          session: s,
                                          baseCanvasTopY: 0.0,
                                          canvasTopEpochH: topEpochH,
                                          isOffCanvasPlaceholder: true,
                                          frameListenable: _frameNotifier,
                                          initialSnapshot: curSnap,
                                          ctrl: ctrl,
                                          pkPdCache: pkPdCache,
                                          mode: _mode,
                                          tl: tl,
                                          loc: loc,
                                          sessionColors: _sessionColors(
                                            s,
                                            ctrl,
                                            pkPdCache,
                                          ),
                                          animateEntry:
                                              _didInitialCenter &&
                                              !_extendingEdge,
                                          isMotionEnabled: () =>
                                              _didInitialCenter &&
                                              !_extendingEdge,
                                          onLiveLinkChanged:
                                              _reportLiveCardLink,
                                          onExitComplete:
                                              _onOffCanvasExitComplete,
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

/// Per-card isolated reactive container driving GPU-composited motion via an
/// exact analytical critically damped 2nd-order spring (`zeta = 1.0`).
///
/// Key performance & kinematics guarantees:
/// - **Zero `RenderStack.performLayout()` on scroll or spring ticks**: the
///   outer `Positioned` stays fixed at `baseCanvasTopY`; all vertical motion
///   flows through `_translateYNotifier` -> `Transform.translate` wrapping a
///   `RepaintBoundary` around `TimelineSessionCard`.
/// - **Zero `setState()` during 120Hz spring glide**: card textures slide
///   purely on the GPU; `TimelineSessionCard` only rebuilds when `isDocked`
///   flips or while docked when `viewingEpochH` advances by `>= 0.015h`.
/// - **Zero repaint cascade**: `VerticalTimelinePainter` and sibling cards
///   NEVER repaint while this card glides.
/// - **Independent asynchronous tempo**: each dock slot uses a slightly
///   staggered natural frequency (`omega`) and preserves spring velocity across
///   mid-air scroll direction reversals.
class _ReactiveSessionCard extends StatefulWidget {
  const _ReactiveSessionCard({
    required this.session,
    required this.baseCanvasTopY,
    required this.canvasTopEpochH,
    required this.isOffCanvasPlaceholder,
    required this.frameListenable,
    required this.initialSnapshot,
    required this.ctrl,
    required this.pkPdCache,
    required this.mode,
    required this.tl,
    required this.loc,
    required this.sessionColors,
    required this.animateEntry,
    required this.isMotionEnabled,
    required this.onLiveLinkChanged,
    this.onExitComplete,
  });

  final TimelineSessionGroup session;
  final double baseCanvasTopY;
  final double canvasTopEpochH;
  final bool isOffCanvasPlaceholder;
  final ValueListenable<_TimelineFrameSnapshot> frameListenable;
  final _TimelineFrameSnapshot initialSnapshot;
  final ValenceAppController ctrl;
  final TimelinePkPdCache pkPdCache;
  final TimelineTrackMode mode;
  final TimelineHomeMessages tl;
  final VlLocale loc;
  final List<Color> sessionColors;
  final bool animateEntry;
  final bool Function() isMotionEnabled;
  final void Function(
    String sessionId,
    TimelineLiveLinkState? state, {
    bool fromDispose,
  })
  onLiveLinkChanged;
  final ValueChanged<String>? onExitComplete;

  @override
  State<_ReactiveSessionCard> createState() => _ReactiveSessionCardState();
}

class _ReactiveSessionCardState extends State<_ReactiveSessionCard>
    with SingleTickerProviderStateMixin {
  /// Gentle exit spring frequency + opacity fade when an old docked card
  /// expires or is superseded while scrolling forward (~500ms unhurried exit).
  static const double _exitOmega = 6.2;
  static const double _exitOpacityDecayRate = 4.2;

  final ValueNotifier<({double dy, double opacity})> _motionNotifier =
      ValueNotifier<({double dy, double opacity})>((dy: 0.0, opacity: 1.0));

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _errY = 0.0;
  double _velY = 0.0;
  double _opacity = 1.0;

  bool _isExiting = false;
  double _exitVisualVpY = 0.0;
  double _exitTargetVpY = 0.0;
  double _exitVelY = 0.0;

  bool _isDocked = false;
  bool _isLiveActive = false;
  int _dockIndex = 0;
  double _estimatedHeight = 64.5;
  TimelineDoseCardDensity _density = TimelineDoseCardDensity.full;
  double _readoutEpochH = 0.0;
  String? _dockedStatusLabel;

  double _lastScrollOffset = 0.0;
  double _lastTopEpochH = 0.0;
  double _lastPxPerHour = 0.0;
  double _lastTargetVpY = 0.0;
  double _lastTargetCanvasY = 0.0;
  bool _reportingLiveLink = false;

  double get _attachOffset => math.min(
    _MobileVerticalTimelineHomeState._doseAttachOffsetY,
    _estimatedHeight * 0.48,
  );

  /// Slightly distinct calm frequency per dock slot (~320ms silky glide).
  double get _omega => (10.5 - _dockIndex * 0.7).clamp(8.0, 11.0);

  String _formatDockedLabel(_TimelineFrameSnapshot snap) => snap.alignedWithNow
      ? widget.tl.dockedNowTag
      : widget.tl.dockedLiveTag(
          formatCompactDateTimeFromHours(snap.viewingEpochH),
        );

  ({
    bool isDocked,
    bool isLiveActive,
    int dockIndex,
    double estH,
    TimelineDoseCardDensity density,
    double targetVpY,
    double targetCanvasY,
  })
  _resolveTarget(_TimelineFrameSnapshot snap) {
    final d = snap.dockedById[widget.session.id];
    final isLive = snap.liveActiveSessionIds.contains(widget.session.id);
    final estH =
        d?.estimatedHeight ??
        TimelineSessionCard.estimateHeight(widget.session.doses.length);
    if (d != null) {
      return (
        isDocked: true,
        isLiveActive: true,
        dockIndex: snap.dockedIndexById[widget.session.id] ?? 0,
        estH: estH,
        density: d.density,
        targetVpY: d.topY,
        targetCanvasY: snap.scrollOffset + d.topY,
      );
    }
    if (widget.isOffCanvasPlaceholder) {
      final offVpY = snap.topAvoidY - estH - 12.0;
      return (
        isDocked: false,
        isLiveActive: isLive,
        dockIndex: 0,
        estH: estH,
        density: TimelineDoseCardDensity.full,
        targetVpY: offVpY,
        targetCanvasY: snap.scrollOffset + offVpY,
      );
    }
    // Account for 1-frame auto-extend topEpochH shift before parent rebuilds
    // `baseCanvasTopY` so homed cards stay pixel-locked with 0 flash.
    final axisShiftPx =
        (widget.canvasTopEpochH - snap.topEpochH) * snap.pxPerHour;
    final effectiveCanvasY = widget.baseCanvasTopY + axisShiftPx;
    return (
      isDocked: false,
      isLiveActive: isLive,
      dockIndex: 0,
      estH: estH,
      density: TimelineDoseCardDensity.full,
      targetVpY: effectiveCanvasY - snap.scrollOffset,
      targetCanvasY: effectiveCanvasY,
    );
  }

  @override
  void initState() {
    super.initState();
    final snap = widget.initialSnapshot;
    final target = _resolveTarget(snap);
    _isDocked = target.isDocked;
    _isLiveActive = target.isLiveActive;
    _dockIndex = target.dockIndex;
    _estimatedHeight = target.estH;
    _density = target.density;
    _readoutEpochH = snap.viewingEpochH;
    _dockedStatusLabel = target.isDocked ? _formatDockedLabel(snap) : null;
    _lastScrollOffset = snap.scrollOffset;
    _lastTopEpochH = snap.topEpochH;
    _lastPxPerHour = snap.pxPerHour;
    _lastTargetVpY = target.targetVpY;
    _lastTargetCanvasY = target.targetCanvasY;

    if (widget.animateEntry && target.isDocked) {
      _errY = -(target.estH + 14.0);
      _velY = 0.0;
      _opacity = 0.0;
      _motionNotifier.value = (
        dy: (target.targetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity,
      );
      _ensureTickerRunning();
      _emitLiveLink(target.targetVpY + _errY);
    } else {
      _motionNotifier.value = (
        dy: target.targetCanvasY - widget.baseCanvasTopY,
        opacity: 1.0,
      );
    }

    widget.frameListenable.addListener(_onFrameChanged);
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

  void _emitLiveLink(double visualVpY) {
    _reportingLiveLink = true;
    widget.onLiveLinkChanged(widget.session.id, (
      attachVpY: visualVpY + _attachOffset,
      anchorEpochH: widget.session.anchorEpochH,
      colors: widget.sessionColors,
    ));
  }

  void _clearLiveLink({bool fromDispose = false}) {
    if (!_reportingLiveLink && !fromDispose) return;
    _reportingLiveLink = false;
    widget.onLiveLinkChanged(
      widget.session.id,
      null,
      fromDispose: fromDispose,
    );
  }

  void _onFrameChanged() {
    if (!mounted) return;
    final snap = widget.frameListenable.value;
    if (snap.pxPerHour <= 0) return;

    final target = _resolveTarget(snap);
    final axisRemapped =
        (snap.topEpochH - _lastTopEpochH).abs() > 1e-4 ||
        (snap.pxPerHour - _lastPxPerHour).abs() > 0.05;
    final stateFlipped = target.isDocked != _isDocked;
    final liveFlipped = target.isLiveActive != _isLiveActive;
    final densityChanged = target.density != _density;

    if (axisRemapped || !widget.isMotionEnabled()) {
      final wasExitingOffCanvas = _isExiting && widget.isOffCanvasPlaceholder;
      _isExiting = false;
      _exitVelY = 0.0;
      _opacity = 1.0;
      _lastScrollOffset = snap.scrollOffset;
      _lastTopEpochH = snap.topEpochH;
      _lastPxPerHour = snap.pxPerHour;
      _lastTargetVpY = target.targetVpY;
      _lastTargetCanvasY = target.targetCanvasY;
      _estimatedHeight = target.estH;
      _dockIndex = target.dockIndex;
      if (!widget.isMotionEnabled()) {
        _errY = 0.0;
        _velY = 0.0;
        _stopTicker();
        _clearLiveLink();
      }
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity,
      );
      if (wasExitingOffCanvas && !target.isDocked) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onExitComplete?.call(widget.session.id);
        });
      }
    } else {
      final exitTopVpY = snap.topAvoidY - target.estH - 12.0;
      final isFarAboveViewport =
          widget.isOffCanvasPlaceholder ||
          target.targetVpY < snap.topAvoidY - target.estH * 0.5;
      final startUpwardExit = _isDocked && !target.isDocked && isFarAboveViewport;

      _lastScrollOffset = snap.scrollOffset;
      _lastTopEpochH = snap.topEpochH;
      _lastPxPerHour = snap.pxPerHour;

      if (startUpwardExit) {
        // Gentle unhurried upward exit when scrolling down expires or
        // supersedes an old docked card (zero frame-1 teleport!).
        final oldVisualVpY = _isExiting
            ? _exitVisualVpY
            : (_lastTargetVpY + _errY);
        _isExiting = true;
        _exitVisualVpY = oldVisualVpY;
        _exitTargetVpY = exitTopVpY;
        _exitVelY = _velY.clamp(-200.0, 200.0);
        _errY = 0.0;
        _velY = 0.0;
        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;
        _clearLiveLink();
        _motionNotifier.value = (
          dy: (snap.scrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );
        _ensureTickerRunning();
      } else if (_isExiting && !target.isDocked) {
        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;
        if (!isFarAboveViewport) {
          // User reversed scroll quickly enough that this canvas card came back
          // into the visible lane -> smoothly cancel exit & rejoin canvas!
          _isExiting = false;
          _errY = (_exitVisualVpY - target.targetVpY).clamp(-400.0, 400.0);
          _velY = _exitVelY;
          _exitVelY = 0.0;
          _motionNotifier.value = (
            dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
            opacity: _opacity.clamp(0.0, 1.0),
          );
          _ensureTickerRunning();
        } else {
          // Stay viewport-locked at gentle exit trajectory regardless of scroll speed.
          _exitTargetVpY = exitTopVpY;
          _motionNotifier.value = (
            dy: (snap.scrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
            opacity: _opacity.clamp(0.0, 1.0),
          );
          _ensureTickerRunning();
        }
      } else {
        final oldVisualVpY = _isExiting
            ? _exitVisualVpY
            : (_lastTargetVpY + _errY);
        if (_isExiting) {
          // Re-entered docked state mid-exit -> smoothly glide back in!
          _isExiting = false;
          _velY = _exitVelY;
          _exitVelY = 0.0;
        }
        final slotDelta = target.targetVpY - _lastTargetVpY;
        final discreteShift =
            stateFlipped || (target.isDocked && slotDelta.abs() > 0.5);

        if (discreteShift) {
          final nextErr = (oldVisualVpY - target.targetVpY).clamp(
            -600.0,
            600.0,
          );
          if (nextErr.abs() > 0.5) {
            _errY = nextErr;
          }
        }

        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;

        _motionNotifier.value = (
          dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );

        if (_errY.abs() > 0.35 ||
            _velY.abs() > 5.0 ||
            (1.0 - _opacity).abs() > 0.015) {
          _ensureTickerRunning();
          if (_errY.abs() > 0.35 || _velY.abs() > 5.0) {
            _emitLiveLink(_lastTargetVpY + _errY);
          }
        } else {
          _errY = 0.0;
          _velY = 0.0;
          _opacity = 1.0;
          _stopTicker();
          _clearLiveLink();
        }
      }
    }

    // Rebuild TimelineSessionCard ONLY when docked/live/density flips or while
    // actively tracking the Viewing Axis when time moves meaningfully (~1 min).
    if (stateFlipped || liveFlipped || densityChanged) {
      _isDocked = target.isDocked;
      _isLiveActive = target.isLiveActive;
      _density = target.density;
      _readoutEpochH = snap.viewingEpochH;
      _dockedStatusLabel = target.isDocked ? _formatDockedLabel(snap) : null;
      setState(() {});
    } else if (_isDocked || _isLiveActive) {
      final nextLabel = _isDocked ? _formatDockedLabel(snap) : null;
      if ((snap.viewingEpochH - _readoutEpochH).abs() >= 0.015 ||
          nextLabel != _dockedStatusLabel) {
        _readoutEpochH = snap.viewingEpochH;
        _dockedStatusLabel = nextLabel;
        setState(() {});
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    if (_isExiting) {
      final err = _exitVisualVpY - _exitTargetVpY;
      final decay = math.exp(-_exitOmega * dt);
      final c = _exitVelY + _exitOmega * err;
      final nextErr = decay * (err + c * dt);
      final nextVel = decay * (_exitVelY - _exitOmega * c * dt);
      _exitVisualVpY = _exitTargetVpY + nextErr;
      _exitVelY = nextVel;
      _opacity = _opacity * math.exp(-_exitOpacityDecayRate * dt);

      final posDone = nextErr.abs() < 1.0 && nextVel.abs() < 6.0;
      final fadeDone = _opacity < 0.025;
      if (posDone && fadeDone) {
        _isExiting = false;
        _exitVelY = 0.0;
        _errY = 0.0;
        _velY = 0.0;
        _stopTicker();
        if (widget.isOffCanvasPlaceholder) {
          _opacity = 0.0;
          _motionNotifier.value = (
            dy: (_lastScrollOffset + _exitTargetVpY) - widget.baseCanvasTopY,
            opacity: 0.0,
          );
          widget.onExitComplete?.call(widget.session.id);
        } else {
          // Card's true canvas slot is already off-screen above the clip rect.
          _opacity = 1.0;
          _motionNotifier.value = (
            dy: _lastTargetCanvasY - widget.baseCanvasTopY,
            opacity: 1.0,
          );
        }
      } else {
        _motionNotifier.value = (
          dy: (_lastScrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );
      }
      return;
    }

    // Exact closed-form analytical solution for critically damped 2nd-order
    // spring (zeta = 1.0): unconditionally stable for any frame delta, with
    // natural ease-in / ease-out, zero overshoot, and smooth velocity handover.
    final omega = _omega;
    final decay = math.exp(-omega * dt);
    final c = _velY + omega * _errY;
    final nextErr = decay * (_errY + c * dt);
    final nextVel = decay * (_velY - omega * c * dt);
    final nextOpacity = _opacity < 1.0
        ? (1.0 - (1.0 - _opacity) * math.exp(-12.0 * dt))
        : 1.0;

    final posDone = nextErr.abs() < 0.3 && nextVel.abs() < 4.0;
    final fadeDone = (1.0 - nextOpacity).abs() < 0.015;
    if (posDone && fadeDone) {
      _errY = 0.0;
      _velY = 0.0;
      _opacity = 1.0;
      _stopTicker();
      _motionNotifier.value = (
        dy: _lastTargetCanvasY - widget.baseCanvasTopY,
        opacity: 1.0,
      );
      _clearLiveLink();
    } else {
      _errY = posDone ? 0.0 : nextErr;
      _velY = posDone ? 0.0 : nextVel;
      _opacity = fadeDone ? 1.0 : nextOpacity;
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
      if (!posDone) {
        _emitLiveLink(_lastTargetVpY + _errY);
      } else {
        _clearLiveLink();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _ReactiveSessionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.frameListenable, widget.frameListenable)) {
      oldWidget.frameListenable.removeListener(_onFrameChanged);
      widget.frameListenable.addListener(_onFrameChanged);
    }

    final snap = widget.frameListenable.value.pxPerHour > 0
        ? widget.frameListenable.value
        : widget.initialSnapshot;
    final target = _resolveTarget(snap);
    final axisChanged =
        (widget.canvasTopEpochH - oldWidget.canvasTopEpochH).abs() > 1e-4 ||
        (snap.pxPerHour - _lastPxPerHour).abs() > 0.05;

    if (!axisChanged &&
        !_isExiting &&
        (widget.baseCanvasTopY - oldWidget.baseCanvasTopY).abs() > 0.5 &&
        !target.isDocked &&
        widget.isMotionEnabled()) {
      final oldVisualCanvasY =
          oldWidget.baseCanvasTopY + _motionNotifier.value.dy;
      final delta = (oldVisualCanvasY - target.targetCanvasY).clamp(
        -400.0,
        400.0,
      );
      if (delta.abs() > 1.0) {
        _errY = delta;
        _ensureTickerRunning();
      }
    }

    _lastScrollOffset = snap.scrollOffset;
    _lastTopEpochH = snap.topEpochH;
    _lastPxPerHour = snap.pxPerHour;
    _lastTargetVpY = target.targetVpY;
    _lastTargetCanvasY = target.targetCanvasY;
    _estimatedHeight = target.estH;
    _dockIndex = target.dockIndex;
    _isDocked = target.isDocked;
    _isLiveActive = target.isLiveActive;
    _density = target.density;
    if (_isDocked || _isLiveActive) {
      _readoutEpochH = snap.viewingEpochH;
      _dockedStatusLabel = _isDocked ? _formatDockedLabel(snap) : null;
    } else {
      _dockedStatusLabel = null;
    }

    if (_isExiting && !target.isDocked) {
      _motionNotifier.value = (
        dy: (_lastScrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
    } else {
      _isExiting = false;
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
    }
  }

  @override
  void dispose() {
    widget.frameListenable.removeListener(_onFrameChanged);
    _clearLiveLink(fromDispose: true);
    _ticker?.dispose();
    _motionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({double dy, double opacity})>(
      valueListenable: _motionNotifier,
      builder: (context, m, child) {
        Widget result = Transform.translate(
          offset: Offset(0, m.dy),
          child: child,
        );
        if (m.opacity < 0.999) {
          result = IgnorePointer(
            ignoring: _isExiting || m.opacity < 0.5,
            child: Opacity(opacity: m.opacity.clamp(0.0, 1.0), child: result),
          );
        }
        return result;
      },
      child: RepaintBoundary(
        key: ValueKey('tl-card-${widget.session.id}'),
        child: TimelineSessionCard(
          ctrl: widget.ctrl,
          session: widget.session,
          mode: widget.mode,
          evalEpochH: (_isDocked || _isLiveActive)
              ? _readoutEpochH
              : widget.session.anchorEpochH,
          isDocked: _isDocked,
          dockedStatusLabel: _isDocked ? _dockedStatusLabel : null,
          density: _isDocked ? _density : TimelineDoseCardDensity.full,
          pkPdCache: widget.pkPdCache,
          onTapDose: (_) => widget.ctrl.workbench.openDayDetail(
            widget.session.dayDate,
            widget.loc,
          ),
          onOpenDayDetail: () => widget.ctrl.workbench.openDayDetail(
            widget.session.dayDate,
            widget.loc,
          ),
        ),
      ),
    );
  }
}

/// Per-card GPU-composited independent spring wrapper for right-lane feeling
/// cards: incurs **0 rebuilds during 120Hz scrolling**, smoothly eases in when
/// a new feeling is inserted, and independently springs any sibling feeling
/// that shifts within the right lane — with zero canvas repaints and zero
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
  static const double _omega = 18.0;

  final ValueNotifier<({double dy, double opacity})> _motionNotifier =
      ValueNotifier<({double dy, double opacity})>((dy: 0.0, opacity: 1.0));

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _errY = 0.0;
  double _velY = 0.0;
  double _opacity = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.animateEntry) {
      _errY = 12.0;
      _velY = 0.0;
      _opacity = 0.0;
      _motionNotifier.value = (dy: _errY, opacity: _opacity);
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
    final dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    final decay = math.exp(-_omega * dt);
    final c = _velY + _omega * _errY;
    final nextErr = decay * (_errY + c * dt);
    final nextVel = decay * (_velY - _omega * c * dt);
    final nextOpacity = 1.0 - (1.0 - _opacity) * math.exp(-16.0 * dt);

    final offsetDone = nextErr.abs() < 0.3 && nextVel.abs() < 4.0;
    final opacityDone = (1.0 - nextOpacity).abs() < 0.015;
    if (offsetDone && opacityDone) {
      _errY = 0.0;
      _velY = 0.0;
      _opacity = 1.0;
      _ticker?.stop();
      _lastTick = Duration.zero;
    } else {
      _errY = offsetDone ? 0.0 : nextErr;
      _velY = offsetDone ? 0.0 : nextVel;
      _opacity = opacityDone ? 1.0 : nextOpacity;
    }

    _motionNotifier.value = (dy: _errY, opacity: _opacity);
  }

  @override
  void didUpdateWidget(covariant _IndependentCanvasCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final axisUnchanged =
        (widget.topEpochH - oldWidget.topEpochH).abs() < 1e-4 &&
        (widget.pxPerHour - oldWidget.pxPerHour).abs() < 0.05;
    if (!axisUnchanged) {
      return;
    }
    final oldVisualY = oldWidget.canvasTopY + _errY;
    final delta = oldVisualY - widget.canvasTopY;
    if (delta.abs() > 1.0) {
      _errY = delta.clamp(-300.0, 300.0);
      _motionNotifier.value = (dy: _errY, opacity: _opacity);
      _ensureTickerRunning();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _motionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({double dy, double opacity})>(
      valueListenable: _motionNotifier,
      builder: (context, m, child) {
        var result = child!;
        if (m.dy != 0.0) {
          result = Transform.translate(offset: Offset(0, m.dy), child: result);
        }
        if (m.opacity < 1.0) {
          result = Opacity(opacity: m.opacity.clamp(0.0, 1.0), child: result);
        }
        return result;
      },
      child: widget.child,
    );
  }
}

/// Zero-rebuild GPU scissor clipper for the right dose lane so scrolling homed
/// dose cards cleanly avoid overlapping the translucent top floating Status
/// Watch and bottom Tolerance / Stats cards.
class _DoseLaneSafeZoneClipper extends CustomClipper<Rect> {
  _DoseLaneSafeZoneClipper({
    required this.frameListenable,
    required this.fallbackScrollOffset,
    required this.topAvoidY,
    required this.bottomAvoidY,
    required this.clipTop,
    required this.clipBottom,
  }) : super(reclip: frameListenable);

  final ValueListenable<_TimelineFrameSnapshot> frameListenable;
  final double fallbackScrollOffset;
  final double topAvoidY;
  final double bottomAvoidY;
  final bool clipTop;
  final bool clipBottom;

  @override
  Rect getClip(Size size) {
    if (!clipTop && !clipBottom) {
      return Rect.fromLTRB(0.0, 0.0, size.width, size.height);
    }
    final snap = frameListenable.value;
    final scroll = snap.pxPerHour > 0 ? snap.scrollOffset : fallbackScrollOffset;
    final top = clipTop ? math.max(0.0, scroll + topAvoidY - 2.0) : 0.0;
    final bottom = clipBottom
        ? math.min(size.height, math.max(top, scroll + bottomAvoidY + 2.0))
        : size.height;
    return Rect.fromLTRB(0.0, top, size.width, bottom);
  }

  @override
  bool shouldReclip(covariant _DoseLaneSafeZoneClipper oldClipper) =>
      oldClipper.topAvoidY != topAvoidY ||
      oldClipper.bottomAvoidY != bottomAvoidY ||
      oldClipper.clipTop != clipTop ||
      oldClipper.clipBottom != clipBottom ||
      oldClipper.fallbackScrollOffset != fallbackScrollOffset ||
      !identical(oldClipper.frameListenable, frameListenable);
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
