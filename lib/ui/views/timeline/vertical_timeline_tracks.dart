part of 'vertical_timeline_model.dart';

/// Builds the normalized `[0, 1]` curve tracks for the left vertical rail
/// according to the active polymorphic [TimelineTrackMode].
List<VerticalCurveTrack> buildVerticalCurveTracks({
  required ValenceAppController ctrl,
  required TimelineTrackMode mode,
  required double nowH,
  required double minEpochH,
  required double maxEpochH,
}) {
  final loc = ctrl.locale.locale;
  final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
  final activeTarget = ctrl.prefs.activeHrtTarget;
  final tracks = <VerticalCurveTrack>[];

  // Index effect series by drugId & normalized groupId so `combined` avoids duplicates.
  final effectByDrugId = <String, EffectSeries>{};
  final effectCoveredGroups = <String>{};
  for (final s in ctrl.engine.effectSeries) {
    effectByDrugId[s.drugId] = s;
    final rec = ctrl.engine.getDrug(s.drugId);
    if (rec != null) {
      effectCoveredGroups.add(resolveDrugGroupId(rec).toLowerCase());
    }
  }
  final effectSummaryByDrug = <String, EffectSummary>{
    for (final s in ctrl.engine.effectSummaries) s.drugId: s,
  };

  List<({double epochH, double normValue})> sampleSeries(
    List<double> timeH,
    List<double> vals,
  ) {
    final pts = <({double epochH, double normValue})>[];
    final count = math.min(timeH.length, vals.length);
    for (var i = 0; i < count; i++) {
      final th = timeH[i];
      if (th < minEpochH - 24 || th > maxEpochH + 24) continue;
      pts.add((epochH: th, normValue: vals[i].clamp(0.0, 1.0)));
    }
    return pts;
  }

  List<({double epochH, double normValue})> sampleEffect(EffectSeries s) {
    final vals = (!applyTolerance && s.rawIntensity.length == s.timeH.length)
        ? s.rawIntensity
        : s.intensity;
    return sampleSeries(s.timeH, vals);
  }

  List<({double epochH, double normValue})> samplePreToleranceBaseline(
    EffectSeries s,
  ) {
    if (!applyTolerance ||
        s.rawIntensity.length != s.timeH.length ||
        s.rawIntensity.length != s.intensity.length) {
      return const [];
    }
    var hasAttenuation = false;
    for (var i = 0; i < s.rawIntensity.length; i++) {
      if (s.rawIntensity[i] - s.intensity[i] > 0.025) {
        hasAttenuation = true;
        break;
      }
    }
    if (!hasAttenuation) return const [];
    return sampleSeries(s.timeH, s.rawIntensity);
  }

  DrugRecord? findDrugForOutput(SimulationOutput r) {
    final gLower = r.groupId.toLowerCase();
    for (final d in ctrl.engine.allDrugs) {
      if (resolveDrugGroupId(d).toLowerCase() == gLower ||
          d.name.toLowerCase() == r.drugName.toLowerCase()) {
        return d;
      }
    }
    return null;
  }

  List<({double epochH, double normValue})> samplePk(
    SimulationOutput r,
    CalibrationBand? band,
    double scaleMax,
  ) {
    final denom = math.max(scaleMax, 1e-6);
    final pts = <({double epochH, double normValue})>[];
    final useCal = band != null && band.calibrated.length == r.timeH.length;
    for (var i = 0; i < r.timeH.length; i++) {
      final th = r.timeH[i];
      if (th < minEpochH - 24 || th > maxEpochH + 24) continue;
      final c = useCal ? band.calibrated[i] : r.concentrations[i];
      pts.add((epochH: th, normValue: (c / denom).clamp(0.0, 1.0)));
    }
    return pts;
  }

  double resolvePkScaleMax(SimulationOutput r, CalibrationBand? band) {
    if (activeTarget != null &&
        r.groupId.toLowerCase() == activeTarget.groupId.toLowerCase()) {
      final high = convertConcentration(
        activeTarget.bands.highMax,
        activeTarget.unit,
        r.displayUnit,
      );
      if (high > 0) {
        return high * 1.15;
      }
    }
    final drug = findDrugForOutput(r);
    final tr = resolveTherapeuticRange(drug);
    if (tr != null) {
      final high = convertConcentration(tr.highMax, tr.unit, r.displayUnit);
      if (high > 0) return high * 1.1;
    }
    var peak = 0.0;
    final src = (band != null && band.calibrated.length == r.timeH.length)
        ? band.calibrated
        : r.concentrations;
    for (final v in src) {
      if (v > peak) peak = v;
    }
    return peak > 0 ? peak * 1.1 : 1.0;
  }

  String formatEffectReadout(EffectSeries s, EffectSummary? sum, double cur) {
    final pct = (cur * 100).round();
    if (s.pdMode == PdMode.occupancy) {
      final targetLabel = ctrl.messages.clinical.targetGroupLabel(
        s.targetGroup,
      );
      return '$targetLabel $pct%';
    }
    if (sum != null && sum.phase != EffectPhase.over && cur > 0.01) {
      return '${getLocalizedEffectPhaseLabel(sum.phase, loc)} · $pct%';
    }
    return '$pct%';
  }

  // 1. Effect / Occupancy tracks (for combined, occupancy, effect modes)
  if (mode != TimelineTrackMode.concentration) {
    for (final s in ctrl.engine.effectSeries) {
      final isOcc = s.pdMode == PdMode.occupancy;
      if (mode == TimelineTrackMode.occupancy && !isOcc) continue;
      if (mode == TimelineTrackMode.effect && isOcc) continue;

      final pts = sampleEffect(s);
      if (pts.isEmpty) continue;
      final rawPts = samplePreToleranceBaseline(s);
      final sum = effectSummaryByDrug[s.drugId];
      final rec = ctrl.engine.getDrug(s.drugId);
      final colorKey = resolveSubstanceColorKey(
        groupId: rec?.groupId,
        drugId: s.drugId,
        name: s.name,
      );
      final label = resolveDisplayDrugName(
        s.drugId,
        s.name,
        ctrl.engine.allDrugs,
        loc,
      );
      final cur = (sum != null
              ? ((!applyTolerance && sum.rawCurrentIntensity != null)
                    ? sum.rawCurrentIntensity!
                    : sum.currentIntensity)
              : 0.0)
          .clamp(0.0, 1.0);
      tracks.add(
        VerticalCurveTrack(
          id: 'eff-${s.drugId}',
          label: label,
          color: ctrl.colors.getSubstanceFlutterColor(colorKey),
          points: pts,
          rawPoints: rawPts,
          currentNorm: cur,
          currentReadout: formatEffectReadout(s, sum, cur),
          bandMinNorm: isOcc ? (s.therapeuticLow ?? 0.6) : null,
          bandMaxNorm: isOcc ? (s.therapeuticHigh ?? 0.85) : null,
          cautionLineNorm: !isOcc ? (s.cautionLevel ?? 0.85) : null,
          isOccupancy: isOcc,
        ),
      );
    }
  }

  // 2. PK Concentration tracks (all in `concentration` mode; PK-only/HRT in `combined`)
  if (mode == TimelineTrackMode.concentration ||
      mode == TimelineTrackMode.combined) {
    for (final r in ctrl.engine.rawResults) {
      if (mode == TimelineTrackMode.combined &&
          effectCoveredGroups.contains(r.groupId.toLowerCase())) {
        continue;
      }
      final band =
          ctrl.engine.calibrationBands[r.drugName] ??
          ctrl.engine.calibrationBands[r.groupId];
      final scaleMax = resolvePkScaleMax(r, band);
      final pts = samplePk(r, band, scaleMax);
      if (pts.isEmpty) continue;

      final curConc =
          (band != null && band.calibrated.length == r.timeH.length
              ? interpolateConcentration(r.timeH, band.calibrated, nowH)
              : interpolateConcentration(r.timeH, r.concentrations, nowH)) ??
          0.0;
      final matchedDrug = findDrugForOutput(r);
      final colorKey = resolveSubstanceColorKey(
        groupId: r.groupId,
        drugId: matchedDrug?.drugId,
        name: r.drugName,
      );
      final label = getDrugPrimaryNameFromParts(
        drugId: matchedDrug?.drugId ?? r.groupId,
        name: r.drugName,
        zhName: r.zhName ?? matchedDrug?.zhName,
        locale: loc,
      );

      double? bandMin;
      double? bandMax;
      if (activeTarget != null &&
          r.groupId.toLowerCase() == activeTarget.groupId.toLowerCase()) {
        final lo = convertConcentration(
          activeTarget.bands.midMin,
          activeTarget.unit,
          r.displayUnit,
        );
        final hi = convertConcentration(
          activeTarget.bands.midMax,
          activeTarget.unit,
          r.displayUnit,
        );
        if (lo > 0 && hi > 0 && scaleMax > 0) {
          bandMin = (lo / scaleMax).clamp(0.0, 1.0);
          bandMax = (hi / scaleMax).clamp(0.0, 1.0);
        }
      }

      tracks.add(
        VerticalCurveTrack(
          id: 'pk-${r.groupId}',
          label: label,
          color: ctrl.colors.getSubstanceFlutterColor(colorKey),
          points: pts,
          currentNorm: (curConc / math.max(scaleMax, 1e-6)).clamp(0.0, 1.0),
          currentReadout: formatConcentration(curConc, r.displayUnit),
          scaleMaxLabel: formatConcentration(scaleMax, r.displayUnit),
          bandMinNorm: bandMin,
          bandMaxNorm: bandMax,
        ),
      );
    }
  }

  return tracks;
}

/// Builds smooth normalized `[0, 1]` Valence (pleasure) and Arousal (energy)
/// waveforms for feelings-only / drug-free vertical timeline views.
List<VerticalCurveTrack> buildVerticalMoodTracks({
  required List<FeelingEntry> feelings,
  required TimelineMoodTrackMode mode,
  required double nowH,
  required double minEpochH,
  required double maxEpochH,
  required Color valenceColor,
  required Color arousalColor,
  required String valenceLabel,
  required String arousalLabel,
}) {
  if (feelings.isEmpty) return const [];

  final sorted = List<FeelingEntry>.of(feelings)
    ..sort((a, b) => a.timeH.compareTo(b.timeH));
  final windowed = <FeelingEntry>[
    for (final f in sorted)
      if (f.timeH >= minEpochH - 72.0 && f.timeH <= maxEpochH + 72.0) f,
  ];
  if (windowed.isEmpty) return const [];

  String signedVal(double v) =>
      v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

  VerticalCurveTrack buildOne({
    required String id,
    required String label,
    required Color color,
    required double Function(FeelingEntry) pick,
  }) {
    final markers = <({double epochH, double normValue})>[
      for (final f in windowed)
        (epochH: f.timeH, normValue: ((pick(f) + 1.0) / 2.0).clamp(0.0, 1.0)),
    ];

    final pts = <({double epochH, double normValue})>[];
    if (markers.length == 1) {
      final only = markers.first;
      pts
        ..add((epochH: only.epochH - 0.2, normValue: only.normValue))
        ..add((epochH: only.epochH, normValue: only.normValue))
        ..add((epochH: only.epochH + 0.2, normValue: only.normValue));
    } else {
      // Smooth Catmull-Rom interpolation clamped strictly to [0, 1]
      const stepsPerSpan = 8;
      for (var i = 0; i < markers.length - 1; i++) {
        final p0 = markers[i > 0 ? i - 1 : i];
        final p1 = markers[i];
        final p2 = markers[i + 1];
        final p3 = markers[i + 2 < markers.length ? i + 2 : i + 1];
        final dt = p2.epochH - p1.epochH;
        if (dt <= 1e-6) continue;
        for (var s = 0; s < stepsPerSpan; s++) {
          final u = s / stepsPerSpan;
          final u2 = u * u;
          final u3 = u2 * u;
          final y =
              0.5 *
              ((2.0 * p1.normValue) +
                  (-p0.normValue + p2.normValue) * u +
                  (2.0 * p0.normValue -
                          5.0 * p1.normValue +
                          4.0 * p2.normValue -
                          p3.normValue) *
                      u2 +
                  (-p0.normValue +
                          3.0 * p1.normValue -
                          3.0 * p2.normValue +
                          p3.normValue) *
                      u3);
          pts.add((epochH: p1.epochH + dt * u, normValue: y.clamp(0.0, 1.0)));
        }
      }
      pts.add(markers.last);
    }

    // Current readout: interpolate if `nowH` falls inside [first, last], else use latest recent (<= 24h)
    var currentNorm = 0.0;
    var currentRaw = 0.0;
    if (nowH >= markers.first.epochH && nowH <= markers.last.epochH) {
      final tmp = VerticalCurveTrack(
        id: id,
        label: label,
        color: color,
        points: pts,
        currentNorm: 0.0,
        currentReadout: '',
      );
      currentNorm = tmp.normAt(nowH);
      currentRaw = currentNorm * 2.0 - 1.0;
    } else if ((nowH - markers.last.epochH).abs() <= 24.0) {
      currentNorm = markers.last.normValue;
      currentRaw = pick(windowed.last);
    }

    return VerticalCurveTrack(
      id: id,
      label: label,
      color: color,
      points: pts,
      markerPoints: markers,
      currentNorm: currentNorm,
      currentReadout: signedVal(currentRaw),
      neutralGuideNorm: 0.5,
    );
  }

  final result = <VerticalCurveTrack>[];
  if (mode == TimelineMoodTrackMode.both ||
      mode == TimelineMoodTrackMode.valence) {
    result.add(
      buildOne(
        id: 'mood-valence',
        label: valenceLabel,
        color: valenceColor,
        pick: (f) => f.valence,
      ),
    );
  }
  if (mode == TimelineMoodTrackMode.both ||
      mode == TimelineMoodTrackMode.arousal) {
    result.add(
      buildOne(
        id: 'mood-arousal',
        label: arousalLabel,
        color: arousalColor,
        pick: (f) => f.arousal,
      ),
    );
  }
  return result;
}

