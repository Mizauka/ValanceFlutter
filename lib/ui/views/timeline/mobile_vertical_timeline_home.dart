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
/// system: single polymorphic curve rail (`All | Conc | Occ | Effect`),
/// pinch-to-zoom (`1D / 3D / 1W / 1M`), cubic Bézier leader links to
/// co-administered dose session cards & 4-quadrant mood mini-cards, today's
/// medication checklist, active DDI banner, and next-dose countdown bar.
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
  double _pxPerHour = TimelineZoomPreset.day.pxPerHour;
  double _pinchStartPxPerHour = TimelineZoomPreset.day.pxPerHour;
  double? _pinchStartDist;
  final Map<int, Offset> _activePointers = <int, Offset>{};
  int _extraHistoryDays = 0;
  double? _scrubEpochH;

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.position;
    if (_activePointers.length == 2) {
      final pts = _activePointers.values.toList(growable: false);
      _pinchStartDist = (pts[0] - pts[1]).distance;
      _pinchStartPxPerHour = _pxPerHour;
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
      if ((next - _pxPerHour).abs() > 0.25) {
        setState(() => _pxPerHour = next);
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

  void _selectZoomPreset(TimelineZoomPreset preset) {
    setState(() {
      _pxPerHour = preset.pxPerHour;
      _scrubEpochH = null;
    });
  }

  void _cycleZoomPreset() {
    final current = nearestZoomPreset(_pxPerHour);
    final all = TimelineZoomPreset.values;
    final next = all[(all.indexOf(current) + 1) % all.length];
    _selectZoomPreset(next);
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

        final zoomPreset = nearestZoomPreset(_pxPerHour);
        final compact = isCompactTimelineScale(_pxPerHour);
        final futureLeadH = futureLeadHoursForScale(_pxPerHour);
        final topEpochH = nowH + futureLeadH;

        final baseHistoryDays = switch (zoomPreset) {
          TimelineZoomPreset.day => 4,
          TimelineZoomPreset.threeDays => 14,
          TimelineZoomPreset.week => 30,
          TimelineZoomPreset.month => 60,
        };
        final historyWindowH = (baseHistoryDays + _extraHistoryDays) * 24.0;
        final windowCutoffH = nowH - historyWindowH;

        final visibleDoses = [
          for (final d in allDoses)
            if (d.timeH >= windowCutoffH && d.timeH <= topEpochH + 24.0) d,
        ];
        final visibleFeelings = [
          for (final f in allFeelings)
            if (f.timeH >= windowCutoffH && f.timeH <= topEpochH + 24.0) f,
        ];
        final hasOlderRecords =
            allDoses.any((d) => d.timeH < windowCutoffH) ||
            allFeelings.any((f) => f.timeH < windowCutoffH);

        // Compute bottomEpochH cleanly so the canvas always spans at least one
        // readable screen below `now` and covers all visible events.
        var minEventH = nowH - zoomPreset.minHistoryH;
        for (final d in visibleDoses) {
          if (d.timeH - 2.0 < minEventH) minEventH = d.timeH - 2.0;
        }
        for (final f in visibleFeelings) {
          if (f.timeH - 2.0 < minEventH) minEventH = f.timeH - 2.0;
        }
        final bottomEpochH = math.max(minEventH, windowCutoffH - 6.0);

        final tracks = buildVerticalCurveTracks(
          ctrl: ctrl,
          mode: _mode,
          nowH: nowH,
          minEpochH: bottomEpochH,
          maxEpochH: topEpochH,
        );

        final labDots = <({double epochH, Color color})>[
          for (final lab in ctrl.engine.labResults)
            if (lab.timeH >= bottomEpochH && lab.timeH <= topEpochH)
              (
                epochH: lab.timeH,
                color: ctrl.colors.getSubstanceFlutterColor(lab.groupId),
              ),
        ];

        final activeDdi = ctrl.engine.activeDdiWarnings;
        final headerTop = VlExpandableHeaderTopInset.of(context);

        return Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sticky compact polymorphic mode capsule + zoom chip, seated
                // cleanly below the floating VlCollapsibleMobileBar.
                Container(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    headerTop + 4,
                    scale.panePad,
                    8,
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
                          size: VlSegmentSize.sm,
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
                        size: VlButtonSize.sm,
                        variant: VlButtonVariant.outline,
                        shape: VlButtonShape.pill,
                        onPressed: _cycleZoomPreset,
                        child: Text(_zoomLabel(zoomPreset, tl)),
                      ),
                    ],
                  ),
                ),
                // Main scrollable timeline body using VlScrollArea.scrollable
                // for full VlExpandableHeader wheel/drag gating & elastic
                // scrollbar, plus raw multi-pointer Listener for conflict-free
                // 2-finger pinch-to-zoom.
                Expanded(
                  child: VlExpandableHeaderTopInset.consume(
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: _handlePointerDown,
                      onPointerMove: _handlePointerMove,
                      onPointerUp: (e) => _handlePointerEnd(e.pointer),
                      onPointerCancel: (e) => _handlePointerEnd(e.pointer),
                      child: VlScrollArea.scrollable(
                        builder: (context, scrollController) =>
                            SingleChildScrollView(
                              controller: scrollController,
                              physics: _activePointers.length >= 2
                                  ? const NeverScrollableScrollPhysics()
                                  : null,
                              padding: EdgeInsets.only(
                                bottom:
                                    widget.dockBottomPad +
                                    (nextDose != null ? 58.0 : 12.0),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (activeDdi.isNotEmpty)
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        scale.panePad,
                                        10,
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
                                        10,
                                        scale.panePad,
                                        0,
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
                                        onOpenPlans: () => ctrl.workbench
                                            .setMobileTab(MobileTab.help),
                                      ),
                                    ),
                                  if (!hasAnyRecords)
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        scale.panePad,
                                        32,
                                        scale.panePad,
                                        24,
                                      ),
                                      child: VlEmptyState(
                                        shape: M3ShapeName.flower,
                                        icon: 'curve',
                                        title: tl.emptyTitle,
                                        description: tl.emptyDesc,
                                      ),
                                    )
                                  else
                                    _buildTimelineCanvas(
                                      context: context,
                                      ctrl: ctrl,
                                      tracks: tracks,
                                      visibleDoses: visibleDoses,
                                      visibleFeelings: visibleFeelings,
                                      labDots: labDots,
                                      topEpochH: topEpochH,
                                      bottomEpochH: bottomEpochH,
                                      nowH: nowH,
                                      compact: compact,
                                      tl: tl,
                                      loc: loc,
                                    ),
                                  if (hasOlderRecords)
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        scale.panePad,
                                        10,
                                        scale.panePad,
                                        8,
                                      ),
                                      child: VlButton(
                                        variant: VlButtonVariant.neutral,
                                        shape: VlButtonShape.morph,
                                        block: true,
                                        onPressed: () => setState(
                                          () => _extraHistoryDays += 30,
                                        ),
                                        child: Text(tl.loadEarlierBtn(30)),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                      ),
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

  Widget _buildTimelineCanvas({
    required BuildContext context,
    required ValenceAppController ctrl,
    required List<VerticalCurveTrack> tracks,
    required List<DisplayDose> visibleDoses,
    required List<FeelingEntry> visibleFeelings,
    required List<({double epochH, Color color})> labDots,
    required double topEpochH,
    required double bottomEpochH,
    required double nowH,
    required bool compact,
    required TimelineHomeMessages tl,
    required VlLocale loc,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    const topPad = 14.0;
    const bottomPad = 24.0;
    double yForEpochH(double epochH) =>
        topPad + (topEpochH - epochH) * _pxPerHour;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final railWidth = (totalW * 0.24).clamp(76.0, 112.0);
        final cardLeftX = railWidth + 12.0;
        final cardRightPad = scale.panePad;
        final cardWidth = math.max(160.0, totalW - cardLeftX - cardRightPad);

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
                vlQuadrantColor(
                  s.feelings.first.valence,
                  s.feelings.first.arousal,
                  t,
                ),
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
              estimatedHeight: TimelineSessionCard.estimateHeight(
                s.doses.length,
              ),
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
          minTopY: topPad + 8.0,
          verticalGap: compact ? 8.0 : 12.0,
        );

        final timeSpanHeight =
            topPad + (topEpochH - bottomEpochH) * _pxPerHour + bottomPad;
        final cardsMaxBottom = placedCards.isEmpty
            ? 0.0
            : placedCards
                  .map((c) => c.cardTopY + c.estimatedHeight + bottomPad)
                  .reduce(math.max);
        final canvasHeight = math.max(
          420.0,
          math.max(timeSpanHeight, cardsMaxBottom),
        );

        final links = <TimelineLeaderLink>[
          for (final card in placedCards)
            TimelineLeaderLink(
              trueAnchorY: card.trueAnchorY,
              cardAttachY: card.cardAttachY,
              colors: card.anchorColors,
              timeLabel: compact
                  ? ''
                  : formatTimeHM(card.anchorEpochH * 3600.0),
              showTimeLabel: !compact,
            ),
        ];

        void updateScrub(Offset localPos) {
          if (localPos.dx > railWidth + 14) return;
          final epochH = topEpochH - (localPos.dy - topPad) / _pxPerHour;
          if (epochH >= bottomEpochH && epochH <= topEpochH) {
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
                      pxPerHour: _pxPerHour,
                      topPad: topPad,
                      railWidth: railWidth,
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
                      final TimelineSessionGroup session => TimelineSessionCard(
                        ctrl: ctrl,
                        session: session,
                        mode: _mode,
                        nowH: nowH,
                        onTapDose: (dose) => ctrl.workbench.openDoseInspector(
                          dose.doseId,
                          loc,
                        ),
                        onOpenDayDetail: () => ctrl.workbench.openDayDetail(
                          session.dayDate,
                          loc,
                        ),
                      ),
                      final FeelingEntry feeling => TimelineFeelingCard(
                        ctrl: ctrl,
                        feeling: feeling,
                        nowH: nowH,
                        onTap: () => ctrl.workbench.openFeelingInspector(
                          feeling.id,
                          loc,
                        ),
                      ),
                      final TimelineDaySummary summary =>
                        TimelineCompactDayCard(
                          ctrl: ctrl,
                          summary: summary,
                          onTap: () => ctrl.workbench.openDayDetail(
                            summary.dayDate,
                            loc,
                          ),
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
                    right: cardRightPad,
                    child: _ScrubReadoutBanner(
                      epochH: _scrubEpochH!,
                      tracks: tracks,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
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
