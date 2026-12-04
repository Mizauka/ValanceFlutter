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

/// 26 deterministic, zero-LLM clinical & harm-reduction advice rule templates.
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

/// Evaluates 26 deterministic local rules against the latest feeling context
/// and longitudinal [FeelingAnalyticsSummary].
///
/// Pure, instant, zero-network, and hallucination-free.
List<FeelingAdviceItem> evaluateFeelingAdvice({
  required FeelingAnalyticsSummary analytics,
  int maxItems = 6,
}) {
  if (analytics.contexts.isEmpty) return const [];

  final latest = analytics.contexts.last;
  final entry = latest.entry;
  final subs = latest.effectiveSubstances.where((s) => s.isActive).toList();
  final tags = entry.tags.toSet();
  final triggered = <FeelingAdviceRuleId, FeelingAdviceItem>{};

  void emit(FeelingAdviceItem item) {
    final prev = triggered[item.ruleId];
    if (prev == null || item.priority > prev.priority) {
      triggered[item.ruleId] = item;
    }
  }

  final isDistressed = entry.valence <= -0.25;
  final isHighArousal = entry.arousal >= 0.30;
  final isLowArousal = entry.arousal <= -0.30;
  final isPositive = entry.valence >= 0.25;

  // 1. High-risk DDI active + acute distress/agitation
  if (latest.hasHighRiskDdi && (isDistressed || isHighArousal || tags.isNotEmpty)) {
    emit(
      const FeelingAdviceItem(
        ruleId: FeelingAdviceRuleId.highRiskDdiActiveDistress,
        severity: FeelingAdviceSeverity.warning,
        priority: 100,
      ),
    );
  }

  // 2. 24h overdose / danger dose load + negative state or somatic tags
  if (latest.hasDangerDoseLoad) {
    final firstDanger = latest.liveSnapshot.dangerDoseLoads.isNotEmpty
        ? latest.liveSnapshot.dangerDoseLoads.first
        : null;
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

  // Per-substance acute & maintenance pharmacological checks
  for (final sub in subs) {
    final isStim = _isStimulantGroup(sub.targetGroup, sub.drugName);
    final isDep = _isDepressantGroup(sub.targetGroup, sub.drugName);
    final isPeakOrRising =
        sub.phase == EffectPhase.peak ||
        sub.phase == EffectPhase.comeup ||
        sub.phase == EffectPhase.onset;
    final isComedown =
        sub.phase == EffectPhase.offset || sub.phase == EffectPhase.after;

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

    // 12. Above caution exposure
    if (sub.aboveCaution) {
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
          (isHighArousal || tags.contains('irritable') || tags.contains('anxious'))) {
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
    if (sub.toleranceFraction >= 0.35 && (isDistressed || entry.valence < 0.1)) {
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

  // 10. Early clinical onset for SSRI/SNRI maintenance (read from liveSnapshot)
  for (final eff in latest.liveSnapshot.activeEffects) {
    if (eff.pdMode == PdMode.occupancy &&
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

  // 7 & 8. Emotional spread / mixed signals
  if (entry.spread >= 0.42 && subs.length >= 2) {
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

  // 24, 25, 26. Baseline / affect state anchors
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
      !latest.hasHighRiskDdi &&
      !latest.hasDangerDoseLoad) {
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

  final ordered = triggered.values.toList()
    ..sort((a, b) => b.priority.compareTo(a.priority));
  return ordered.take(maxItems).toList(growable: false);
}
