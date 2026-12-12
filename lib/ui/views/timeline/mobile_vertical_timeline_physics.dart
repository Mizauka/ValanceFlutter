part of 'mobile_vertical_timeline_home.dart';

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


extension _MobileTimelinePhysics on _MobileVerticalTimelineHomeState {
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
  void _handleScrollTick() {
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
        _lastPastSpanH += addH;
        _lastNowCanvasY += addPx;
        if (_lastPlacedTopYById.isNotEmpty) {
          _lastPlacedTopYById = {
            for (final e in _lastPlacedTopYById.entries) e.key: e.value + addPx,
          };
        }
        pos.correctPixels(nextPixels);
        _publishFrameSnapshot(nextPixels);
        _mutateState(() => _pastSpanH += addH);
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
        _mutateState(() => _futureSpanH += addH);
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
    _lastPastSpanH = nextPastSpan;
    _lastPxPerHour = nextPxPerHour;

    _mutateState(() {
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
      _mutateState(() {});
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
        _mutateState(() {});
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

}
