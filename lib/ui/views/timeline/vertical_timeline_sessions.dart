part of 'vertical_timeline_model.dart';

DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

String _dayKeyFor(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

/// Groups co-administered doses taken within [clusterGapHours] (default 30 min)
/// on the same calendar day into a single Piru-style session card.
List<TimelineSessionGroup> groupDosesIntoSessions(
  List<DisplayDose> doses, {
  double clusterGapHours = 0.5,
}) {
  if (doses.isEmpty) return const [];
  final sorted = List<DisplayDose>.from(doses)
    ..sort((a, b) => b.timeH.compareTo(a.timeH)); // newest first

  final groups = <TimelineSessionGroup>[];
  var current = <DisplayDose>[sorted.first];
  var currentDay = _dateOnly(
    DateTime.fromMillisecondsSinceEpoch((sorted.first.timeH * 3600000).round()),
  );

  void flush() {
    final anchorH = current.last.timeH;
    groups.add(
      TimelineSessionGroup(
        id: 'session-${current.first.doseId}',
        anchorEpochH: anchorH,
        dayDate: currentDay,
        doses: List<DisplayDose>.unmodifiable(current),
      ),
    );
  }

  for (var i = 1; i < sorted.length; i++) {
    final d = sorted[i];
    final day = _dateOnly(
      DateTime.fromMillisecondsSinceEpoch((d.timeH * 3600000).round()),
    );
    final gapH = (current.last.timeH - d.timeH).abs();
    if (day == currentDay && gapH <= clusterGapHours) {
      current.add(d);
    } else {
      flush();
      current = [d];
      currentDay = day;
    }
  }
  flush();
  return groups;
}

/// Builds per-day macro summaries (newest day first) for zoomed-out Week / Month scale.
List<TimelineDaySummary> buildTimelineDaySummaries({
  required List<DisplayDose> doses,
  required List<FeelingEntry> feelings,
  required DrugRecord? Function(String drugId) resolveDrug,
}) {
  final byDayDoses = <String, List<DisplayDose>>{};
  final byDayFeelings = <String, List<FeelingEntry>>{};
  final byDayDate = <String, DateTime>{};

  for (final d in doses) {
    final dt = DateTime.fromMillisecondsSinceEpoch((d.timeH * 3600000).round());
    final day = _dateOnly(dt);
    final key = _dayKeyFor(day);
    byDayDate[key] = day;
    (byDayDoses[key] ??= []).add(d);
  }
  for (final f in feelings) {
    final day = _dateOnly(f.timestamp);
    final key = _dayKeyFor(day);
    byDayDate[key] = day;
    (byDayFeelings[key] ??= []).add(f);
  }

  final keys = byDayDate.keys.toList()
    ..sort((a, b) => byDayDate[b]!.compareTo(byDayDate[a]!));

  final out = <TimelineDaySummary>[];
  for (final key in keys) {
    final day = byDayDate[key]!;
    final dayDoses = byDayDoses[key] ?? const [];
    final dayFeelings = byDayFeelings[key] ?? const [];
    // Anchor at average event time for natural Bézier placement on that day.
    final allH = <double>[
      for (final d in dayDoses) d.timeH,
      for (final f in dayFeelings) f.timeH,
    ];
    final anchorH = allH.isEmpty
        ? DateTime(day.year, day.month, day.day, 12).millisecondsSinceEpoch /
              3600000.0
        : allH.reduce((a, b) => a + b) / allH.length;

    final colorKeys = <String>[];
    final seenColors = <String>{};
    for (final d in dayDoses) {
      final rec = resolveDrug(d.drugId);
      final ck = resolveSubstanceColorKey(
        groupId: rec?.groupId,
        drugId: d.drugId,
        name: d.drugName,
      );
      if (seenColors.add(ck)) colorKeys.add(ck);
    }

    out.add(
      TimelineDaySummary(
        dayKey: key,
        dayDate: day,
        anchorEpochH: anchorH,
        doses: dayDoses,
        feelings: dayFeelings,
        colorKeys: colorKeys,
      ),
    );
  }
  return out;
}

/// Deterministic top-to-bottom anti-overlap layout solver for right-hand cards.
List<TimelinePlacedCard<T>> resolveTimelineCardLayout<T>({
  required List<
    ({
      String id,
      double anchorEpochH,
      double trueAnchorY,
      double estimatedHeight,
      List<Color> anchorColors,
      T payload,
    })
  >
  items,
  double minTopY = 8.0,
  double verticalGap = 10.0,
  double anchorTopOffset = 24.0,
  double attachOffsetY = 24.0,
}) {
  if (items.isEmpty) return const [];
  final sorted = List.of(items)
    ..sort((a, b) => a.trueAnchorY.compareTo(b.trueAnchorY));

  final placed = <TimelinePlacedCard<T>>[];
  var cursorY = minTopY;
  for (final item in sorted) {
    // Align card cleanly near its true anchor while preventing any overlap.
    final desiredTop = math.max(minTopY, item.trueAnchorY - anchorTopOffset);
    final top = math.max(desiredTop, cursorY);
    placed.add(
      TimelinePlacedCard<T>(
        id: item.id,
        anchorEpochH: item.anchorEpochH,
        trueAnchorY: item.trueAnchorY,
        cardTopY: top,
        estimatedHeight: item.estimatedHeight,
        anchorColors: item.anchorColors,
        payload: item.payload,
        attachOffsetY: attachOffsetY,
      ),
    );
    cursorY = top + item.estimatedHeight + verticalGap;
  }
  return placed;
}

/// Computes today's scheduled plan slots with greedy 1-to-1 completion matching.
List<TodayPlanSlotItem> buildTodayPlanItems(
  List<Plan> plans,
  List<DisplayDose> doses,
  DateTime now,
) {
  final dayStart = DateTime(now.year, now.month, now.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final todayStartH = dayStart.millisecondsSinceEpoch / 3600000.0;
  final todayEndH = dayEnd.millisecondsSinceEpoch / 3600000.0;

  final todayDosesByDrug = <String, List<double>>{};
  for (final d in doses) {
    if (d.timeH >= todayStartH - 2.0 && d.timeH < todayEndH + 2.0) {
      (todayDosesByDrug[d.drugId] ??= []).add(d.timeH);
    }
  }
  for (final list in todayDosesByDrug.values) {
    list.sort();
  }

  final items = <TodayPlanSlotItem>[];
  for (final plan in plans) {
    if (!plan.isConfigured) continue;
    final todaySlots = plan.slotsForWeekday(now.weekday);
    if (todaySlots.isEmpty) continue;
    final available = List<double>.from(todayDosesByDrug[plan.drugId] ?? const []);

    for (final slot in todaySlots) {
      final h = slot.minutesFromMidnight ~/ 60;
      final m = slot.minutesFromMidnight % 60;
      final schedDt = DateTime(now.year, now.month, now.day, h, m);
      final schedH = schedDt.millisecondsSinceEpoch / 3600000.0;

      // Match closest dose of this drug today (preferring within +-4h, or any
      // unused dose today so retroactive logging marks the slot complete).
      var matchIdx = -1;
      var bestDist = double.infinity;
      for (var i = 0; i < available.length; i++) {
        final dist = (available[i] - schedH).abs();
        if (dist < bestDist) {
          bestDist = dist;
          matchIdx = i;
        }
      }
      final taken = matchIdx >= 0;
      if (taken) {
        available.removeAt(matchIdx);
      }
      items.add(
        TodayPlanSlotItem(
          plan: plan,
          slot: slot,
          scheduledAt: schedDt,
          taken: taken,
        ),
      );
    }
  }

  items.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  return items;
}

/// Finds the soonest upcoming untaken scheduled dose in the next 7 days.
NextScheduledDoseInfo? findNextScheduledDose(
  List<Plan> plans,
  List<DisplayDose> doses,
  DateTime now,
) {
  final todayItems = buildTodayPlanItems(plans, doses, now);
  final takenTodayKeys = <String>{
    for (final item in todayItems)
      if (item.taken) '${item.plan.id}|${item.slot.id}',
  };

  NextScheduledDoseInfo? best;
  for (final plan in plans) {
    if (!plan.isConfigured) continue;
    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      final slots = plan.slotsForWeekday(day.weekday);
      for (final slot in slots) {
        if (dayOffset == 0 && takenTodayKeys.contains('${plan.id}|${slot.id}')) {
          continue;
        }
        final h = slot.minutesFromMidnight ~/ 60;
        final m = slot.minutesFromMidnight % 60;
        final schedDt = DateTime(day.year, day.month, day.day, h, m);
        // Allow up to 15 min overdue today so a just-due dose still shows up
        // until checked off, otherwise strictly in the future.
        final diff = schedDt.difference(now);
        if (diff.inMinutes < -15) continue;
        final remaining = diff.isNegative ? Duration.zero : diff;
        if (best == null || schedDt.isBefore(best.scheduledAt)) {
          best = NextScheduledDoseInfo(
            plan: plan,
            slot: slot,
            scheduledAt: schedDt,
            remaining: remaining,
          );
        }
      }
    }
  }
  return best;
}



/// Returns the IDs of all latest dose sessions at or before [viewingEpochH]
/// corresponding to substances that still have active concentration/effect at
/// [viewingEpochH] (used so cards keep streaming live Viewing Axis readouts
/// both while pinned at the top rail and while scrolling naturally between the
/// top rail and the Viewing Axis).
Set<String> selectLiveActiveSessionIds({
  required List<TimelineSessionGroup> allSessions,
  required Set<String> activeSubstanceKeys,
  required Set<String> Function(DisplayDose dose) doseKeysOf,
  required double viewingEpochH,
}) {
  if (allSessions.isEmpty || activeSubstanceKeys.isEmpty) return const {};
  final chrono = List<TimelineSessionGroup>.from(allSessions)
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  final liveIds = <String>{};
  for (final key in activeSubstanceKeys) {
    for (var i = chrono.length - 1; i >= 0; i--) {
      final s = chrono[i];
      if (s.anchorEpochH > viewingEpochH + kTimelineHomingEpsilonH) continue;
      if (s.doses.any((d) => doseKeysOf(d).contains(key))) {
        liveIds.add(s.id);
        break;
      }
    }
  }
  return liveIds;
}

/// Selects previous dose session cards that should currently be pinned at the
/// top of the timeline viewport with seamless 1:1 sticky catch & release.
///
/// Natural scroll-driven kinematics:
/// - **No Viewing-Axis wall**: a session pins at its top slot `slotY` ONLY
///   while its natural timeline position is strictly above `slotY`
///   (`naturalViewportYOf(s) < slotY`).
/// - **0px seamless release & catch**: scrolling UP brings `natY` down to
///   `slotY`, releasing the card cleanly onto the timeline at exact 1:1 scroll
///   velocity so it glides naturally across the Viewing Axis with zero jump;
///   scrolling DOWN brings `natY` up to `slotY`, catching it seamlessly.
/// - When bounded by [maxStackBottomY] and [estimateHeightForDensity] is
///   supplied, progressively compresses pinned cards through
///   `full (64.5px) -> noBar (50.5px) -> minimal (34.5px)` before ever
///   squeezing card spacing.
List<TimelineDockedSession> selectDockedActiveSessions({
  required List<TimelineSessionGroup> allSessions,
  required Set<String> activeSubstanceKeys,
  required Set<String> Function(DisplayDose dose) doseKeysOf,
  required double viewingEpochH,
  required double Function(TimelineSessionGroup s) naturalViewportYOf,
  required double Function(TimelineSessionGroup s) estimateHeightOf,
  double Function(TimelineSessionGroup s, TimelineDoseCardDensity density)?
  estimateHeightForDensity,
  required double unobstructedH,
  List<({double topY, double bottomY})> nonSessionVisibleRects = const [],
  double stickyTopPad = 8.0,
  double stackGap = 8.0,
  double? maxStackBottomY,
}) {
  if (allSessions.isEmpty || unobstructedH < 120.0) return const [];

  // Sort chronologically ascending (oldest -> newest)
  final chrono = List<TimelineSessionGroup>.from(allSessions)
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  bool isAtOrBeforeViewingAxis(TimelineSessionGroup s) =>
      s.anchorEpochH <= viewingEpochH + kTimelineHomingEpsilonH;

  // 1. For every active substance at viewingEpochH, find its latest session
  //    taken at or before the Viewing Axis.
  final selectedById = <String, TimelineSessionGroup>{};
  if (activeSubstanceKeys.isNotEmpty) {
    for (final key in activeSubstanceKeys) {
      for (var i = chrono.length - 1; i >= 0; i--) {
        final s = chrono[i];
        if (!isAtOrBeforeViewingAxis(s)) continue;
        final matches = s.doses.any((d) => doseKeysOf(d).contains(key));
        if (matches) {
          selectedById[s.id] = s;
          break;
        }
      }
    }
  }

  // 2. Fallback when no substance currently holds active concentration:
  //    if no session is currently visible inside the viewport, keep the single
  //    latest session at or before the Viewing Axis pinned until it scrolls
  //    naturally back into view.
  if (selectedById.isEmpty) {
    TimelineSessionGroup? latestBeforeViewing;
    var hasVisibleInView = false;
    for (final s in chrono) {
      final natY = naturalViewportYOf(s);
      if (natY >= stickyTopPad && natY < unobstructedH) {
        hasVisibleInView = true;
      }
      if (isAtOrBeforeViewingAxis(s)) {
        latestBeforeViewing = s;
      }
    }
    if (!hasVisibleInView && latestBeforeViewing != null) {
      selectedById[latestBeforeViewing.id] = latestBeforeViewing;
    }
  }

  if (selectedById.isEmpty) return const [];

  // 3. Chronological candidate list (oldest on top, newest below)
  final ordered = selectedById.values.toList()
    ..sort((a, b) => a.anchorEpochH.compareTo(b.anchorEpochH));

  double gapForDensity(TimelineDoseCardDensity density) => switch (density) {
    TimelineDoseCardDensity.full => stackGap,
    TimelineDoseCardDensity.noBar => math.min(stackGap, 5.0),
    TimelineDoseCardDensity.minimal => math.min(stackGap, 4.0),
  };

  ({
    List<TimelineDockedSession> pinned,
    double? ceilingLimit,
    double stackBottom,
  })
  evaluateTier(TimelineDoseCardDensity density) {
    final gap = gapForDensity(density);
    final pinned = <TimelineDockedSession>[];
    final released = <TimelineSessionGroup>[];
    var slotY = stickyTopPad;

    for (final s in ordered) {
      final natY = naturalViewportYOf(s);
      // Natural 1:1 sticky handoff: pin ONLY while natural timeline Y is
      // strictly above the sticky slot (`natY < slotY`). Once `natY >= slotY`,
      // release cleanly onto the scroll canvas with 0px discontinuity.
      if (natY >= slotY) {
        released.add(s);
        continue;
      }
      final h = estimateHeightForDensity != null
          ? estimateHeightForDensity(s, density)
          : estimateHeightOf(s);
      pinned.add(
        TimelineDockedSession(
          session: s,
          topY: slotY,
          estimatedHeight: h,
          density: density,
        ),
      );
      slotY += h + gap;
    }

    if (pinned.isEmpty) {
      return (pinned: const [], ceilingLimit: null, stackBottom: stickyTopPad);
    }

    final pinnedIds = {for (final d in pinned) d.session.id};
    final stackBottom = pinned.last.topY + pinned.last.estimatedHeight;
    final viewLineY = unobstructedH * 0.5;
    double? topmostBlockingY;

    // Released active sessions riding right below the pinned stack act as a
    // clean ceiling so the pinned stack never re-expands onto them.
    for (final s in released) {
      final natY = naturalViewportYOf(s);
      if (natY > stickyTopPad && natY < stackBottom + gap) {
        if (topmostBlockingY == null || natY < topmostBlockingY) {
          topmostBlockingY = natY;
        }
      }
    }
    // Homed future sessions strictly below the Viewing Axis.
    for (final s in chrono) {
      if (pinnedIds.contains(s.id)) continue;
      if (isAtOrBeforeViewingAxis(s)) continue;
      final natY = naturalViewportYOf(s);
      final h = estimateHeightOf(s);
      if (natY + h > stickyTopPad && natY < stackBottom + gap) {
        if (topmostBlockingY == null || natY < topmostBlockingY) {
          topmostBlockingY = natY;
        }
      }
    }
    for (final r in nonSessionVisibleRects) {
      if (r.topY >= viewLineY - 24.0 &&
          r.bottomY > stickyTopPad &&
          r.topY < stackBottom + gap) {
        if (topmostBlockingY == null || r.topY < topmostBlockingY) {
          topmostBlockingY = r.topY;
        }
      }
    }

    double? ceilingLimit;
    if (topmostBlockingY != null) {
      ceilingLimit = topmostBlockingY - gap;
    }
    if (maxStackBottomY != null) {
      final boundedBottom = math.max(stickyTopPad + 34.5, maxStackBottomY);
      ceilingLimit = ceilingLimit == null
          ? boundedBottom
          : math.min(ceilingLimit, boundedBottom);
    }

    return (
      pinned: pinned,
      ceilingLimit: ceilingLimit,
      stackBottom: stackBottom,
    );
  }

  var chosenDensity = TimelineDoseCardDensity.full;
  var eval = evaluateTier(chosenDensity);
  if (eval.pinned.isEmpty) return const [];
  if (eval.ceilingLimit == null || eval.stackBottom <= eval.ceilingLimit!) {
    return eval.pinned;
  }

  // 4. Progressive density compression when squeezed inside `[stickyTopPad,
  //    ceilingLimit]`: starting from feeling-card-matched `full` (`64.5px`),
  //    first drop the progress bar (`noBar`, `50.5px`), then streamline to
  //    single-line minimal pills (`minimal`, `34.5px`) before squeezing gaps.
  if (estimateHeightForDensity != null && maxStackBottomY != null) {
    for (final tier in const [
      TimelineDoseCardDensity.noBar,
      TimelineDoseCardDensity.minimal,
    ]) {
      final tierEval = evaluateTier(tier);
      chosenDensity = tier;
      eval = tierEval;
      if (eval.pinned.isEmpty) return const [];
      if (eval.ceilingLimit == null || eval.stackBottom <= eval.ceilingLimit!) {
        return eval.pinned;
      }
    }
  }

  final rawDocked = eval.pinned;
  final ceilingLimit = eval.ceilingLimit;
  if (ceilingLimit == null) return rawDocked;

  final stackBottom = eval.stackBottom;
  final totalStackH = stackBottom - stickyTopPad;
  final availSafeH = ceilingLimit - stickyTopPad;
  if (maxStackBottomY != null && totalStackH > availSafeH) {
    final n = rawDocked.length;
    if (n == 1) {
      return [
        TimelineDockedSession(
          session: rawDocked.first.session,
          topY: stickyTopPad,
          estimatedHeight: rawDocked.first.estimatedHeight,
          density: chosenDensity,
        ),
      ];
    }
    final lastTop = math.max(
      stickyTopPad,
      ceilingLimit - rawDocked.last.estimatedHeight,
    );
    final span = math.max(0.0, lastTop - stickyTopPad);
    final step = span / (n - 1);
    return [
      for (var i = 0; i < n; i++)
        TimelineDockedSession(
          session: rawDocked[i].session,
          topY: stickyTopPad + step * i,
          estimatedHeight: rawDocked[i].estimatedHeight,
          density: chosenDensity,
        ),
    ];
  }

  final activeGap = gapForDensity(chosenDensity);
  final resolved = List<TimelineDockedSession>.from(rawDocked);
  var ceilingY = ceilingLimit;
  for (var i = resolved.length - 1; i >= 0; i--) {
    final d = resolved[i];
    final maxAllowedTop = ceilingY - d.estimatedHeight;
    if (d.topY > maxAllowedTop) {
      resolved[i] = TimelineDockedSession(
        session: d.session,
        topY: maxAllowedTop,
        estimatedHeight: d.estimatedHeight,
        density: d.density,
      );
      ceilingY = maxAllowedTop - activeGap;
    } else {
      break;
    }
  }
  return resolved;
}

