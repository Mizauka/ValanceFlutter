import 'dart:math' as math;

import '../../../engine/index.dart';
import 'feeling_correlator.dart';
import 'feeling_models.dart';

/// Visual urgency / tone of a locally evaluated deterministic advice card.
enum FeelingAdviceSeverity {
  warning,
  caution,
  info,
  positive,
}

/// 31 deterministic, zero-LLM clinical, harm-reduction & mood-rhythm rule templates.
///
/// All rendered titles and bodies live in `lib/i18n/domains/feelings_messages.dart`.
enum FeelingAdviceRuleId {
  highRiskDdiActiveDistress,
  overdoseLoadAlert,
  stimulantOverstimulation,
  stimulantComedownCrash,
  depressantSedationHeavy,
  depressantReboundAnxiety,
  multiSubstanceHighSpread,
  highSpreadReflection,
  dissociationActiveWarning,
  ssriEarlyOnsetAdjustment,
  maintenanceTherapeuticBelow,
  maintenanceAboveCaution,
  hrtEstrogenTroughFatigue,
  hrtEstrogenPeakIrritability,
  highToleranceAttenuation,
  palpitationsAutonomicCheck,
  insomniaLateStimulant,
  nauseaGiComfort,
  headacheHydrationCheck,
  brainFogRecovery,
  statComedownPattern,
  statArousalBoostPattern,
  statCalmAnchorPattern,
  calmPositiveBaseline,
  energizedPositiveFlow,
  lowMoodUnmedicatedCare,
  moodSustainedLowStreak,
  moodLateNightAnxietyRhythm,
  moodIntradaySwingHigh,
  moodTriggerLowCorrelation,
  moodPositiveAnchorTag,
}

/// One triggered deterministic advice card with optional structured parameters.
class FeelingAdviceItem {
  const FeelingAdviceItem({
    required this.ruleId,
    required this.severity,
    required this.priority,
    this.subjectDrugId,
    this.subjectName,
    this.metricPercent,
    this.sampleCount,
  });

  final FeelingAdviceRuleId ruleId;
  final FeelingAdviceSeverity severity;

  /// Higher priority appears earlier in the insight feed.
  final int priority;

  /// Optional drug/group ID used by UI to resolve localized drug names.
  final String? subjectDrugId;
  final String? subjectName;
  final int? metricPercent;
  final int? sampleCount;

  FeelingAdviceItem withSubjectName(String? name) => FeelingAdviceItem(
    ruleId: ruleId,
    severity: severity,
    priority: priority,
    subjectDrugId: subjectDrugId,
    subjectName: name ?? subjectName,
    metricPercent: metricPercent,
    sampleCount: sampleCount,
  );
}

bool _isStimulantGroup(PdTargetGroup? g, String name) {
  if (g == PdTargetGroup.stimulant) {
    return true;
  }
  final lower = name.toLowerCase();
  return lower.contains('caffeine') ||
      lower.contains('nicotine') ||
      lower.contains('amphet') ||
      lower.contains('methylphenidate') ||
      lower.contains('modafinil') ||
      lower.contains('mdma');
}

bool _isDepressantGroup(PdTargetGroup? g, String name) {
  if (g == PdTargetGroup.gabaBzd || g == PdTargetGroup.opioid) return true;
  final lower = name.toLowerCase();
  return lower.contains('alcohol') ||
      lower.contains('ethanol') ||
      lower.contains('ghb') ||
      lower.contains('phenibut') ||
      lower.contains('pregabalin') ||
      lower.contains('zolpidem');
}

bool _isDissociativeOrPsychedelic(PdTargetGroup? g, String name) {
  if (g == PdTargetGroup.nmda || g == PdTargetGroup.ht2a) return true;
  final lower = name.toLowerCase();
  return lower.contains('thc') ||
      lower.contains('cannabis') ||
      lower.contains('ketamine') ||
      lower.contains('dxm');
}

bool _isEstrogen(FrozenSubstanceState s) {
  final g = s.groupId.toUpperCase();
  return g == 'E2' || s.drugId.startsWith('hrt_e');
}

String _pathwayBucketFor(FrozenSubstanceState s) {
  if (_isStimulantGroup(s.targetGroup, s.drugName)) return 'stimulant';
  if (_isDepressantGroup(s.targetGroup, s.drugName)) return 'depressant';
  if (_isDissociativeOrPsychedelic(s.targetGroup, s.drugName)) {
    return 'dissoc_psych';
  }
  if (_isEstrogen(s) || s.drugId.startsWith('hrt_')) return 'hormone';
  if (s.pdMode == PdMode.occupancy) return 'maintenance';
  final g = s.groupId.trim().toLowerCase();
  return g.isNotEmpty ? 'other:$g' : 'other:${s.drugId.toLowerCase()}';
}

/// Deduplicates active substances by canonical group/drug key, keeping the
/// highest-activity snapshot when multiple records map to the same substance.
List<FrozenSubstanceState> _deduplicateActiveSubstances(
  Iterable<FrozenSubstanceState> raw,
) {
  final byKey = <String, FrozenSubstanceState>{};
  for (final s in raw) {
    if (!s.isActive) continue;
    final key = (s.groupId.trim().isNotEmpty ? s.groupId : s.drugId)
        .trim()
        .toLowerCase();
    final prev = byKey[key];
    if (prev == null ||
        s.intensity > prev.intensity ||
        (s.intensity == prev.intensity &&
            s.concentration > prev.concentration)) {
      byKey[key] = s;
    }
  }
  return byKey.values.toList(growable: false);
}

/// Evaluates 31 deterministic local rules against the live [liveSnapshot] at
/// [nowH] (when provided) and recent/longitudinal [FeelingAnalyticsSummary].
///
/// - Live pharmacological safety rules (24h danger load, above-caution exposure,
///   active substance state) always reflect [liveSnapshot] at [nowH] so Status
///   Watch stays strictly aligned with "Now" and clears automatically as curves
///   decay, even when no feeling entry has been logged.
/// - Acute feeling-bound rules only fire when the latest feeling is fresh
///   (within 12 hours of [nowH] when [nowH] is supplied) so historical records
///   never masquerade as the current state.
///
/// Pure, instant, zero-network, and hallucination-free.
List<FeelingAdviceItem> evaluateFeelingAdvice({
  required FeelingAnalyticsSummary analytics,
  PharmacologicalSnapshot? liveSnapshot,
  double? nowH,
  int maxItems = 6,
}) {
  final latest = analytics.contexts.isEmpty ? null : analytics.contexts.last;
  final entry = latest?.entry;
  final effectiveSnap = liveSnapshot ?? latest?.liveSnapshot;
  if (entry == null && effectiveSnap == null) return const [];

  const double acuteFeelingMaxAgeH = 12.0;
  final hasFreshFeeling =
      entry != null &&
      (nowH == null || (nowH - entry.timeH).abs() <= acuteFeelingMaxAgeH);

  final rawSubs = liveSnapshot != null
      ? FrozenPkSnapshot.fromLive(liveSnapshot).substances
      : (latest?.effectiveSubstances ?? const <FrozenSubstanceState>[]);
  final subs = _deduplicateActiveSubstances(rawSubs);
  final tags = hasFreshFeeling ? entry.tags.toSet() : const <String>{};
  final triggered = <FeelingAdviceRuleId, FeelingAdviceItem>{};

  void emit(FeelingAdviceItem item) {
    final prev = triggered[item.ruleId];
    if (prev == null || item.priority > prev.priority) {
      triggered[item.ruleId] = item;
    }
  }

  final isDistressed = hasFreshFeeling && entry.valence <= -0.25;
  final isHighArousal = hasFreshFeeling && entry.arousal >= 0.30;
  final isLowArousal = hasFreshFeeling && entry.arousal <= -0.30;
  final isPositive = hasFreshFeeling && entry.valence >= 0.25;

  final hasLiveHighRiskDdi = liveSnapshot != null
      ? liveSnapshot.hasHighRiskDdi
      : (latest?.hasHighRiskDdi ?? false);
  final liveDangerLoads =
      effectiveSnap?.dangerDoseLoads ?? const <DrugDoseLoadPoint>[];
  final hasLiveDangerDose = liveSnapshot != null
      ? liveDangerLoads.isNotEmpty
      : (latest?.hasDangerDoseLoad ?? false);

  // 1. High-risk DDI active + acute distress/agitation (fresh feeling)
  if (hasLiveHighRiskDdi &&
      hasFreshFeeling &&
      (isDistressed || isHighArousal || tags.isNotEmpty)) {
    emit(
      const FeelingAdviceItem(
        ruleId: FeelingAdviceRuleId.highRiskDdiActiveDistress,
        severity: FeelingAdviceSeverity.warning,
        priority: 100,
      ),
    );
  }

  // 2. 24h overdose / danger dose load (live at nowH, even without feelings)
  final overdoseDrugIds = <String>{};
  if (hasLiveDangerDose) {
    final firstDanger = liveDangerLoads.isNotEmpty
        ? liveDangerLoads.first
        : null;
    for (final load in liveDangerLoads) {
      overdoseDrugIds.add(load.drugId.toLowerCase());
    }
    emit(
      FeelingAdviceItem(
        ruleId: FeelingAdviceRuleId.overdoseLoadAlert,
        severity: FeelingAdviceSeverity.warning,
        priority: 98,
        subjectDrugId: firstDanger?.drugId,
        subjectName: firstDanger?.drugName,
      ),
    );
  }

  // Per-substance acute & maintenance pharmacological checks (live at nowH)
  for (final sub in subs) {
    final isStim = _isStimulantGroup(sub.targetGroup, sub.drugName);
    final isDep = _isDepressantGroup(sub.targetGroup, sub.drugName);
    final isPeakOrRising =
        sub.phase == EffectPhase.peak ||
        sub.phase == EffectPhase.comeup ||
        sub.phase == EffectPhase.onset;
    final isComedown =
        sub.phase == EffectPhase.offset || sub.phase == EffectPhase.after;

    // 12. Live exposure above caution reference line (deduplicated against
    //     overdoseLoadAlert for the exact same drug so we never stack two
    //     near-identical red alerts for one substance).
    if (sub.aboveCaution &&
        !overdoseDrugIds.contains(sub.drugId.toLowerCase())) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.maintenanceAboveCaution,
          severity: FeelingAdviceSeverity.warning,
          priority: 92,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    if (!hasFreshFeeling) continue;

    // 3. Stimulant overstimulation
    if (isStim &&
        isPeakOrRising &&
        (isHighArousal && isDistressed ||
            tags.contains('palpitations') ||
            tags.contains('tremor') ||
            tags.contains('anxious'))) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.stimulantOverstimulation,
          severity: FeelingAdviceSeverity.caution,
          priority: 88,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 4. Stimulant comedown crash
    if (isStim &&
        isComedown &&
        (isDistressed ||
            tags.contains('irritable') ||
            tags.contains('body_heavy') ||
            tags.contains('anxious'))) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.stimulantComedownCrash,
          severity: FeelingAdviceSeverity.caution,
          priority: 84,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 5. Depressant heavy sedation
    if (isDep &&
        isPeakOrRising &&
        (isLowArousal ||
            tags.contains('drowsy') ||
            tags.contains('body_heavy'))) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.depressantSedationHeavy,
          severity: FeelingAdviceSeverity.caution,
          priority: 86,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 6. Depressant rebound anxiety during offset
    if (isDep &&
        isComedown &&
        (isHighArousal && isDistressed ||
            tags.contains('anxious') ||
            tags.contains('insomnia'))) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.depressantReboundAnxiety,
          severity: FeelingAdviceSeverity.caution,
          priority: 82,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 9. Dissociation with NMDA/5-HT2A/CB1 active
    if (tags.contains('dissociation') &&
        _isDissociativeOrPsychedelic(sub.targetGroup, sub.drugName)) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.dissociationActiveWarning,
          severity: FeelingAdviceSeverity.caution,
          priority: 85,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 11. Maintenance drug sub-therapeutic window
    if (sub.pdMode == PdMode.occupancy &&
        sub.therapeuticZone == TherapeuticZoneStatus.below &&
        isDistressed) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.maintenanceTherapeuticBelow,
          severity: FeelingAdviceSeverity.info,
          priority: 72,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }

    // 13 & 14. HRT Estradiol trough / peak correlation
    if (_isEstrogen(sub) && sub.unit.toLowerCase() == 'pg/ml') {
      if (sub.concentration > 0 &&
          sub.concentration < 80.0 &&
          (isDistressed || isLowArousal || tags.contains('body_heavy'))) {
        emit(
          FeelingAdviceItem(
            ruleId: FeelingAdviceRuleId.hrtEstrogenTroughFatigue,
            severity: FeelingAdviceSeverity.info,
            priority: 76,
            subjectDrugId: sub.drugId,
            subjectName: sub.drugName,
          ),
        );
      } else if (sub.concentration > 450.0 &&
          (isHighArousal ||
              tags.contains('irritable') ||
              tags.contains('anxious'))) {
        emit(
          FeelingAdviceItem(
            ruleId: FeelingAdviceRuleId.hrtEstrogenPeakIrritability,
            severity: FeelingAdviceSeverity.info,
            priority: 75,
            subjectDrugId: sub.drugId,
            subjectName: sub.drugName,
          ),
        );
      }
    }

    // 15. High receptor tolerance attenuation
    if (sub.toleranceFraction >= 0.35 &&
        (isDistressed || entry.valence < 0.1)) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.highToleranceAttenuation,
          severity: FeelingAdviceSeverity.info,
          priority: 74,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
          metricPercent: (sub.toleranceFraction * 100).round(),
        ),
      );
    }

    // 17. Insomnia + active stimulant
    if (tags.contains('insomnia') && isStim) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.insomniaLateStimulant,
          severity: FeelingAdviceSeverity.caution,
          priority: 79,
          subjectDrugId: sub.drugId,
          subjectName: sub.drugName,
        ),
      );
    }
  }

  // 10. Early clinical onset for SSRI/SNRI maintenance (live at nowH; requires
  //     substantial active occupancy >= 5% so faded ~1% residue never triggers).
  if (hasFreshFeeling && effectiveSnap != null) {
    for (final eff in effectiveSnap.activeEffects) {
      if (eff.pdMode == PdMode.occupancy &&
          eff.intensity >= 0.05 &&
          eff.clinicalOnset != null &&
          eff.clinicalOnset! < 0.60 &&
          (isDistressed || tags.contains('anxious'))) {
        emit(
          FeelingAdviceItem(
            ruleId: FeelingAdviceRuleId.ssriEarlyOnsetAdjustment,
            severity: FeelingAdviceSeverity.info,
            priority: 77,
            subjectDrugId: eff.drugId,
            subjectName: eff.name,
            metricPercent: (eff.clinicalOnset! * 100).round(),
          ),
        );
      }
    }
  }

  // 7 & 8. Emotional spread / mixed signals (only for fresh feeling entries;
  //        multiSubstanceHighSpread requires >= 2 clinically active substances
  //        spanning >= 2 distinct pharmacological pathways).
  if (hasFreshFeeling) {
    final distinctPathways = <String>{
      for (final s in subs) _pathwayBucketFor(s),
    };
    if (entry.spread >= 0.42 &&
        subs.length >= 2 &&
        distinctPathways.length >= 2) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.multiSubstanceHighSpread,
          severity: FeelingAdviceSeverity.caution,
          priority: 83,
          sampleCount: subs.length,
          metricPercent: (entry.spread * 100).round(),
        ),
      );
    } else if (entry.spread >= 0.48) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.highSpreadReflection,
          severity: FeelingAdviceSeverity.info,
          priority: 68,
          metricPercent: (entry.spread * 100).round(),
        ),
      );
    }

    // 9 fallback: Dissociation without matching substance
    if (tags.contains('dissociation') &&
        !triggered.containsKey(FeelingAdviceRuleId.dissociationActiveWarning)) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.dissociationActiveWarning,
          severity: FeelingAdviceSeverity.caution,
          priority: 78,
        ),
      );
    }

    // 16, 18, 19, 20. Somatic care rules
    if (tags.contains('palpitations') && isHighArousal) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.palpitationsAutonomicCheck,
          severity: FeelingAdviceSeverity.caution,
          priority: 81,
        ),
      );
    }
    if (tags.contains('nausea')) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.nauseaGiComfort,
          severity: FeelingAdviceSeverity.info,
          priority: 66,
        ),
      );
    }
    if (tags.contains('headache')) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.headacheHydrationCheck,
          severity: FeelingAdviceSeverity.info,
          priority: 64,
        ),
      );
    }
    if (tags.contains('brain_fog') && isLowArousal) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.brainFogRecovery,
          severity: FeelingAdviceSeverity.info,
          priority: 62,
        ),
      );
    }
  }

  // 21, 22, 23. Longitudinal phase-bucket statistical rules
  for (final bucket in analytics.phaseBuckets) {
    if (bucket.sampleCount < 2) continue;
    if (bucket.phase == FeelingPhaseKind.comedown &&
        bucket.deltaValence <= -0.22) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.statComedownPattern,
          severity: FeelingAdviceSeverity.caution,
          priority: 73,
          subjectDrugId: bucket.drugId,
          subjectName: bucket.drugName,
          metricPercent: (bucket.deltaValence.abs() * 100).round(),
          sampleCount: bucket.sampleCount,
        ),
      );
    }
    if ((bucket.phase == FeelingPhaseKind.peak ||
            bucket.phase == FeelingPhaseKind.onset) &&
        bucket.deltaArousal >= 0.25) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.statArousalBoostPattern,
          severity: FeelingAdviceSeverity.info,
          priority: 69,
          subjectDrugId: bucket.drugId,
          subjectName: bucket.drugName,
          metricPercent: (bucket.deltaArousal * 100).round(),
          sampleCount: bucket.sampleCount,
        ),
      );
    }
    if (bucket.phase == FeelingPhaseKind.steadyState &&
        bucket.meanValence >= 0.20 &&
        bucket.meanSpread <= 0.35) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.statCalmAnchorPattern,
          severity: FeelingAdviceSeverity.positive,
          priority: 58,
          subjectDrugId: bucket.drugId,
          subjectName: bucket.drugName,
          sampleCount: bucket.sampleCount,
        ),
      );
    }
  }

  // 24, 25, 26. Baseline / affect state anchors (fresh feelings only)
  if (hasFreshFeeling) {
    if (isPositive && entry.arousal <= 0.25 && entry.spread <= 0.35) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.calmPositiveBaseline,
          severity: FeelingAdviceSeverity.positive,
          priority: 54,
        ),
      );
    } else if (isPositive &&
        isHighArousal &&
        !hasLiveHighRiskDdi &&
        !hasLiveDangerDose) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.energizedPositiveFlow,
          severity: FeelingAdviceSeverity.positive,
          priority: 52,
        ),
      );
    } else if (isDistressed && isLowArousal && subs.isEmpty) {
      emit(
        const FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.lowMoodUnmedicatedCare,
          severity: FeelingAdviceSeverity.info,
          priority: 56,
        ),
      );
    }
  }

  // 27. Drug-free mood rhythm: sustained low mood across >= 2 calendar days in 72h
  if (entry != null) {
    final anchorH = nowH ?? entry.timeH;
    final recent72 = [
      for (final ctx in analytics.contexts)
        if (ctx.entry.timeH >= anchorH - 72.0 &&
            ctx.entry.timeH <= anchorH + 0.01)
          ctx.entry,
    ];
    if (recent72.length >= 3 && entry.valence <= -0.15) {
      final days = <String>{
        for (final e in recent72)
          '${e.timestamp.year}-${e.timestamp.month}-${e.timestamp.day}',
      };
      final meanV =
          recent72.fold<double>(0.0, (s, e) => s + e.valence) / recent72.length;
      if (days.length >= 2 && meanV <= -0.25) {
        emit(
          FeelingAdviceItem(
            ruleId: FeelingAdviceRuleId.moodSustainedLowStreak,
            severity: FeelingAdviceSeverity.caution,
            priority: 64,
            metricPercent: (meanV.abs() * 100).round().clamp(1, 100),
            sampleCount: recent72.length,
          ),
        );
      }
    }

    // 28. Drug-free mood rhythm: recurring late-night anxiety / insomnia (22:00–04:00)
    final recent14d = [
      for (final ctx in analytics.contexts)
        if (ctx.entry.timeH >= anchorH - 14.0 * 24.0 &&
            ctx.entry.timeH <= anchorH + 0.01)
          ctx.entry,
    ];
    var lateNightAnxiousCount = 0;
    for (final e in recent14d) {
      final hr = e.timestamp.hour;
      final isLateNight = hr >= 22 || hr < 4;
      if (!isLateNight) continue;
      final hasTension =
          (e.valence <= -0.20 && e.arousal >= 0.25) ||
          e.tags.contains('anxious') ||
          e.tags.contains('insomnia');
      if (hasTension) lateNightAnxiousCount++;
    }
    if (lateNightAnxiousCount >= 2) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.moodLateNightAnxietyRhythm,
          severity: FeelingAdviceSeverity.info,
          priority: 60,
          sampleCount: lateNightAnxiousCount,
        ),
      );
    }

    // 29. Drug-free mood rhythm: wide intraday swing on current/latest calendar day
    final refDay = nowH != null
        ? DateTime.fromMillisecondsSinceEpoch((nowH * 3600000.0).round())
        : entry.timestamp;
    final sameDayEntries = [
      for (final ctx in analytics.contexts)
        if (ctx.entry.timestamp.year == refDay.year &&
            ctx.entry.timestamp.month == refDay.month &&
            ctx.entry.timestamp.day == refDay.day)
          ctx.entry,
    ];
    if (sameDayEntries.length >= 2) {
      var minV = sameDayEntries.first.valence;
      var maxV = sameDayEntries.first.valence;
      var minA = sameDayEntries.first.arousal;
      var maxA = sameDayEntries.first.arousal;
      for (final e in sameDayEntries.skip(1)) {
        if (e.valence < minV) minV = e.valence;
        if (e.valence > maxV) maxV = e.valence;
        if (e.arousal < minA) minA = e.arousal;
        if (e.arousal > maxA) maxA = e.arousal;
      }
      final vSpan = maxV - minV;
      final aSpan = maxA - minA;
      if (vSpan >= 0.90 || aSpan >= 0.95) {
        emit(
          FeelingAdviceItem(
            ruleId: FeelingAdviceRuleId.moodIntradaySwingHigh,
            severity: FeelingAdviceSeverity.info,
            priority: 57,
            metricPercent: (math.max(vSpan, aSpan) * 50).round().clamp(1, 100),
            sampleCount: sameDayEntries.length,
          ),
        );
      }
    }
  }

  // 30 & 31. Context / custom tag co-occurrence triggers & positive anchors
  if (analytics.contexts.length >= 2) {
    final allValenceMean =
        analytics.contexts.fold<double>(0.0, (s, c) => s + c.entry.valence) /
        analytics.contexts.length;
    final refValence = analytics.baseline.sampleCount >= 2
        ? analytics.baseline.meanValence
        : allValenceMean;

    final tagSums = <String, double>{};
    final tagCounts = <String, int>{};
    for (final ctx in analytics.contexts) {
      final uniqueTags = ctx.entry.tags.toSet();
      for (final tag in uniqueTags) {
        if (!FeelingTagCatalog.isContextOrCustomTag(tag)) continue;
        tagSums[tag] = (tagSums[tag] ?? 0.0) + ctx.entry.valence;
        tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
      }
    }

    String? worstTag;
    var worstMean = 0.0;
    var worstDelta = 0.0;
    var worstCount = 0;

    String? bestTag;
    var bestMean = 0.0;
    var bestCount = 0;

    for (final kv in tagCounts.entries) {
      if (kv.value < 2) continue;
      final mean = tagSums[kv.key]! / kv.value;
      final delta = mean - refValence;
      if ((mean <= -0.20 && delta <= -0.20) || mean <= -0.35) {
        if (worstTag == null || mean < worstMean) {
          worstTag = kv.key;
          worstMean = mean;
          worstDelta = delta;
          worstCount = kv.value;
        }
      }
      if (mean >= 0.35) {
        if (bestTag == null || mean > bestMean) {
          bestTag = kv.key;
          bestMean = mean;
          bestCount = kv.value;
        }
      }
    }

    if (worstTag != null) {
      final dropPct = math
          .max(worstDelta.abs(), worstMean.abs())
          .clamp(0.01, 1.0);
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.moodTriggerLowCorrelation,
          severity: FeelingAdviceSeverity.info,
          priority: 55,
          subjectName: worstTag,
          metricPercent: (dropPct * 100).round().clamp(1, 100),
          sampleCount: worstCount,
        ),
      );
    }
    if (bestTag != null) {
      emit(
        FeelingAdviceItem(
          ruleId: FeelingAdviceRuleId.moodPositiveAnchorTag,
          severity: FeelingAdviceSeverity.positive,
          priority: 48,
          subjectName: bestTag,
          metricPercent: (bestMean * 100).round().clamp(1, 100),
          sampleCount: bestCount,
        ),
      );
    }
  }

  final ordered = triggered.values.toList()
    ..sort((a, b) => b.priority.compareTo(a.priority));
  return ordered.take(maxItems).toList(growable: false);
}
