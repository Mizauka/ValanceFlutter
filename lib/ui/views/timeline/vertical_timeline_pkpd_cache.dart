part of 'vertical_timeline_model.dart';

/// Precomputed immutable lookup table built ONCE per engine/preference update
/// so 120Hz scroll ticks perform only O(log N) binary searches with zero O(N)
/// full-series peak scans per pixel.
class TimelinePkPdCache {
  TimelinePkPdCache._({
    required this.pkEntries,
    required this.pkByGroupLower,
    required this.pkByNameLower,
    required this.effEntries,
    required this.effByDrugId,
    required this.doseKeysByDrugId,
    required this.displayNameByDrugId,
    required this.colorByDrugId,
  });

  factory TimelinePkPdCache.fromController(ValenceAppController ctrl) {
    final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
    final loc = ctrl.locale.locale;

    final pkEntries = <TimelineCachedPkEntry>[];
    final pkByGroupLower = <String, TimelineCachedPkEntry>{};
    final pkByNameLower = <String, TimelineCachedPkEntry>{};

    for (final r in ctrl.engine.rawResults) {
      final band =
          ctrl.engine.calibrationBands[r.drugName] ??
          ctrl.engine.calibrationBands[r.groupId];
      final useCal = band != null && band.calibrated.length == r.timeH.length;
      final src = useCal ? band.calibrated : r.concentrations;
      var peak = 0.0;
      for (final v in src) {
        if (v > peak) peak = v;
      }
      final pgMlFactor = convertConcentration(1.0, r.displayUnit, 'pg/mL');
      final entry = TimelineCachedPkEntry(
        groupIdLower: r.groupId.toLowerCase(),
        drugNameLower: r.drugName.toLowerCase(),
        displayUnit: r.displayUnit,
        timeH: r.timeH,
        values: src,
        peak: peak,
        pgMlFactor: pgMlFactor,
      );
      pkEntries.add(entry);
      pkByGroupLower[entry.groupIdLower] = entry;
      pkByNameLower[entry.drugNameLower] = entry;
    }

    final effEntries = <TimelineCachedEffEntry>[];
    final effByDrugId = <String, TimelineCachedEffEntry>{};
    for (final s in ctrl.engine.effectSeries) {
      final vals = (!applyTolerance && s.rawIntensity.length == s.timeH.length)
          ? s.rawIntensity
          : s.intensity;
      final rec = ctrl.engine.getDrug(s.drugId);
      final groupLower = rec != null
          ? resolveDrugGroupId(rec).toLowerCase()
          : s.drugId.toLowerCase();
      final entry = TimelineCachedEffEntry(
        drugId: s.drugId,
        drugIdLower: s.drugId.toLowerCase(),
        groupIdLower: groupLower,
        pdMode: s.pdMode,
        targetGroup: s.targetGroup,
        timeH: s.timeH,
        values: vals,
      );
      effEntries.add(entry);
      effByDrugId[s.drugId] = entry;
    }

    final doseKeysByDrugId = <String, Set<String>>{};
    final displayNameByDrugId = <String, String>{};
    final colorByDrugId = <String, Color>{};
    for (final d in ctrl.engine.allDrugs) {
      final keys = <String>{d.drugId.toLowerCase()};
      keys.add(resolveDrugGroupId(d).toLowerCase());
      if (d.groupId.isNotEmpty) keys.add(d.groupId.toLowerCase());
      if (d.name.isNotEmpty) keys.add(d.name.toLowerCase());
      doseKeysByDrugId[d.drugId] = keys;
      displayNameByDrugId[d.drugId] = getDrugPrimaryName(d, loc);
      final ck = resolveSubstanceColorKey(
        groupId: d.groupId,
        drugId: d.drugId,
        name: d.name,
      );
      colorByDrugId[d.drugId] = ctrl.colors.getSubstanceFlutterColor(ck);
    }

    return TimelinePkPdCache._(
      pkEntries: pkEntries,
      pkByGroupLower: pkByGroupLower,
      pkByNameLower: pkByNameLower,
      effEntries: effEntries,
      effByDrugId: effByDrugId,
      doseKeysByDrugId: doseKeysByDrugId,
      displayNameByDrugId: displayNameByDrugId,
      colorByDrugId: colorByDrugId,
    );
  }

  final List<TimelineCachedPkEntry> pkEntries;
  final Map<String, TimelineCachedPkEntry> pkByGroupLower;
  final Map<String, TimelineCachedPkEntry> pkByNameLower;
  final List<TimelineCachedEffEntry> effEntries;
  final Map<String, TimelineCachedEffEntry> effByDrugId;
  final Map<String, Set<String>> doseKeysByDrugId;
  final Map<String, String> displayNameByDrugId;
  final Map<String, Color> colorByDrugId;

  Set<String> keysForDose(DisplayDose dose) {
    final cached = doseKeysByDrugId[dose.drugId];
    if (cached != null) return cached;
    return <String>{
      dose.drugId.toLowerCase(),
      if (dose.drugName.isNotEmpty) dose.drugName.toLowerCase(),
    };
  }

  String displayNameFor(DisplayDose dose, ValenceAppController ctrl) {
    final cached = displayNameByDrugId[dose.drugId];
    if (cached != null) return cached;
    return resolveDisplayDrugName(
      dose.drugId,
      dose.drugName,
      ctrl.engine.allDrugs,
      ctrl.locale.locale,
    );
  }

  Color colorFor(DisplayDose dose, ValenceAppController ctrl) {
    final cached = colorByDrugId[dose.drugId];
    if (cached != null) return cached;
    final rec = ctrl.engine.getDrug(dose.drugId);
    final ck = resolveSubstanceColorKey(
      groupId: rec?.groupId,
      drugId: dose.drugId,
      name: dose.drugName,
    );
    return ctrl.colors.getSubstanceFlutterColor(ck);
  }
}

class TimelineCachedPkEntry {
  const TimelineCachedPkEntry({
    required this.groupIdLower,
    required this.drugNameLower,
    required this.displayUnit,
    required this.timeH,
    required this.values,
    required this.peak,
    required this.pgMlFactor,
  });

  final String groupIdLower;
  final String drugNameLower;
  final String displayUnit;
  final List<double> timeH;
  final List<double> values;
  final double peak;
  final double pgMlFactor;
}

class TimelineCachedEffEntry {
  const TimelineCachedEffEntry({
    required this.drugId,
    required this.drugIdLower,
    required this.groupIdLower,
    required this.pdMode,
    required this.targetGroup,
    required this.timeH,
    required this.values,
  });

  final String drugId;
  final String drugIdLower;
  final String groupIdLower;
  final PdMode pdMode;
  final PdTargetGroup targetGroup;
  final List<double> timeH;
  final List<double> values;
}

double _interpolateSeriesAt(
  List<double> timeH,
  List<double> values,
  double epochH,
) {
  if (timeH.isEmpty || values.length != timeH.length) return 0.0;
  if (epochH < timeH.first || epochH > timeH.last) return 0.0;
  var lo = 0;
  var hi = timeH.length - 1;
  while (lo < hi - 1) {
    final mid = (lo + hi) >> 1;
    if (timeH[mid] <= epochH) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final span = timeH[hi] - timeH[lo];
  if (span <= 1e-9) return values[lo];
  final frac = ((epochH - timeH[lo]) / span).clamp(0.0, 1.0);
  return values[lo] + (values[hi] - values[lo]) * frac;
}

EffectPhase _inferEffectPhaseAt(
  List<double> timeH,
  List<double> values,
  double evalEpochH,
) {
  final vCur = _interpolateSeriesAt(timeH, values, evalEpochH);
  final vNext = _interpolateSeriesAt(timeH, values, evalEpochH + 0.25);
  final vSoon = _interpolateSeriesAt(timeH, values, evalEpochH + 0.75);

  if (vCur <= 0.01 && vSoon <= 0.02) return EffectPhase.over;
  if (vCur <= 0.02 && vSoon > 0.02) return EffectPhase.onset;
  if (vNext > vCur + 0.012) return EffectPhase.comeup;

  // Lightweight 4-point neighborhood check around evalEpochH to detect peak plateau
  final vPrev1 = _interpolateSeriesAt(timeH, values, evalEpochH - 1.0);
  final vPrev2 = _interpolateSeriesAt(timeH, values, evalEpochH - 2.5);
  final vNext1 = _interpolateSeriesAt(timeH, values, evalEpochH + 1.0);
  final vNext2 = _interpolateSeriesAt(timeH, values, evalEpochH + 2.5);
  final localPeak = math.max(
    vCur,
    math.max(math.max(vPrev1, vPrev2), math.max(vNext1, vNext2)),
  );

  if (localPeak > 0.05 && vCur >= localPeak * 0.88) return EffectPhase.peak;
  if (vCur > 0.20) return EffectPhase.offset;
  return EffectPhase.after;
}

/// Computes the mode-aware status readout for a single dose row evaluated at
/// [evalEpochH] (either the live Viewing Axis timestamp when docked, or the
/// dose's own timestamp when homed on the timeline).
///
/// Passing [cache] avoids any O(N) full-series peak scans during 120Hz scroll.
TimelineDoseReadout resolveDoseCardReadout({
  required DisplayDose dose,
  required ValenceAppController ctrl,
  required TimelineTrackMode mode,
  required double evalEpochH,
  required Color defaultColor,
  TimelinePkPdCache? cache,
}) {
  final loc = ctrl.locale.locale;
  final effectiveCache = cache ?? TimelinePkPdCache.fromController(ctrl);
  final drug = ctrl.engine.getDrug(dose.drugId);
  final groupIdLower = (drug != null ? resolveDrugGroupId(drug) : dose.drugId)
      .toLowerCase();

  final effEntry = effectiveCache.effByDrugId[dose.drugId];
  final pkEntry =
      effectiveCache.pkByGroupLower[groupIdLower] ??
      effectiveCache.pkByNameLower[dose.drugName.toLowerCase()];

  TimelineDoseReadout buildConcReadout() {
    if (pkEntry == null) {
      return TimelineDoseReadout(
        statusLabel: '—',
        intensity01: 0,
        accentColor: defaultColor,
      );
    }
    final cur = _interpolateSeriesAt(pkEntry.timeH, pkEntry.values, evalEpochH);
    final norm = pkEntry.peak > 0
        ? (cur / pkEntry.peak).clamp(0.0, 1.0)
        : 0.0;
    return TimelineDoseReadout(
      statusLabel: formatConcentration(cur, pkEntry.displayUnit),
      intensity01: norm,
      accentColor: defaultColor,
    );
  }

  TimelineDoseReadout buildEffectReadout(TimelineCachedEffEntry s) {
    final cur = _interpolateSeriesAt(s.timeH, s.values, evalEpochH).clamp(
      0.0,
      1.0,
    );
    final pct = (cur * 100).round();
    if (s.pdMode == PdMode.occupancy) {
      final tgt = ctrl.messages.clinical.targetGroupLabel(s.targetGroup);
      return TimelineDoseReadout(
        statusLabel: '$tgt $pct%',
        intensity01: cur,
        accentColor: defaultColor,
      );
    }
    final phase = _inferEffectPhaseAt(s.timeH, s.values, evalEpochH);
    final phaseLabel = getLocalizedEffectPhaseLabel(phase, loc);
    return TimelineDoseReadout(
      statusLabel: phase == EffectPhase.over
          ? phaseLabel
          : '$phaseLabel · $pct%',
      intensity01: cur,
      accentColor: defaultColor,
    );
  }

  switch (mode) {
    case TimelineTrackMode.concentration:
      return buildConcReadout();
    case TimelineTrackMode.occupancy:
      if (effEntry != null && effEntry.pdMode == PdMode.occupancy) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
    case TimelineTrackMode.effect:
      if (effEntry != null && effEntry.pdMode != PdMode.occupancy) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
    case TimelineTrackMode.combined:
      if (effEntry != null) {
        return buildEffectReadout(effEntry);
      }
      return buildConcReadout();
  }
}

/// Returns lowercase substance/group keys that still have active plasma
/// concentration or active pharmacodynamic effect at [evalEpochH], including
/// freshly administered doses inside their early absorption/onset ramp
/// (`0 <= evalEpochH - dose.timeH <= 6h`) so active cards never drop out and
/// home prematurely before `viewingEpochH` scrolls past their timestamp.
Set<String> resolveActiveSubstanceKeysAt({
  required ValenceAppController ctrl,
  required double evalEpochH,
  TimelinePkPdCache? cache,
  List<TimelineSessionGroup> allSessions = const [],
}) {
  final effectiveCache = cache ?? TimelinePkPdCache.fromController(ctrl);
  final active = <String>{};

  bool pkActiveAt(TimelineCachedPkEntry pk, double t) {
    if (pk.peak <= 0) return false;
    final cur = _interpolateSeriesAt(pk.timeH, pk.values, t);
    return cur.isFinite &&
        cur > 0 &&
        cur * pk.pgMlFactor > 0.01 &&
        cur >= pk.peak * 0.005;
  }

  for (final pk in effectiveCache.pkEntries) {
    if (pkActiveAt(pk, evalEpochH)) {
      active.add(pk.groupIdLower);
      if (pk.drugNameLower.isNotEmpty) active.add(pk.drugNameLower);
    }
  }

  for (final eff in effectiveCache.effEntries) {
    final cur = _interpolateSeriesAt(eff.timeH, eff.values, evalEpochH);
    if (cur > 0.01) {
      active.add(eff.drugIdLower);
      active.add(eff.groupIdLower);
    }
  }

  // Absorption / onset ramp guard: right after dosing (0..6h), coarse PK grid
  // spacing (0.5..2h) or slow IM/ER absorption can sit briefly below 0.5% of a
  // large historical peak. Keep any freshly dosed substance active right down
  // to `evalEpochH == dose.timeH` if its curve rises within its onset horizon.
  if (allSessions.isNotEmpty) {
    const absorptionWindowH = 6.0;
    for (final s in allSessions) {
      for (final d in s.doses) {
        final elapsed = evalEpochH - d.timeH;
        if (elapsed < -kTimelineHomingEpsilonH || elapsed > absorptionWindowH) {
          continue;
        }
        final keys = effectiveCache.keysForDose(d);
        if (keys.any(active.contains)) continue;

        var willActivate = false;
        final eff = effectiveCache.effByDrugId[d.drugId];
        if (eff != null) {
          for (final dt in const [0.5, 1.5, 3.0, 6.0]) {
            if (_interpolateSeriesAt(eff.timeH, eff.values, evalEpochH + dt) >
                0.01) {
              willActivate = true;
              break;
            }
          }
        }
        if (!willActivate) {
          TimelineCachedPkEntry? pk;
          for (final k in keys) {
            pk =
                effectiveCache.pkByGroupLower[k] ??
                effectiveCache.pkByNameLower[k];
            if (pk != null) break;
          }
          if (pk != null) {
            final curNow = _interpolateSeriesAt(
              pk.timeH,
              pk.values,
              evalEpochH,
            );
            if (curNow.isFinite &&
                curNow > 0 &&
                curNow * pk.pgMlFactor > 0.01) {
              willActivate = true;
            } else {
              for (final dt in const [0.5, 2.0, 4.0, 6.0]) {
                if (pkActiveAt(pk, evalEpochH + dt)) {
                  willActivate = true;
                  break;
                }
              }
            }
          }
        }
        if (willActivate) {
          active.addAll(keys);
        }
      }
    }
  }

  return active;
}

