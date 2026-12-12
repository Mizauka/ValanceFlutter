part of 'mobile_vertical_timeline_home.dart';

extension _MobileTimelineCanvas on _MobileVerticalTimelineHomeState {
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
        _mutateState(() => _scrubEpochH = epochH);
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
      onLongPressEnd: (_) => _mutateState(() => _scrubEpochH = null),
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
