import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/features/feelings/domain/feeling_advice_engine.dart';
import 'package:valence_app/features/feelings/domain/feeling_correlator.dart';
import 'package:valence_app/features/feelings/domain/feeling_models.dart';
import 'package:valence_app/features/feelings/domain/feeling_prompt_builder.dart';
import 'package:valence_app/features/feelings/ui/feelings_insights_view.dart';
import 'package:valence_app/i18n/i18n.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/insights_tolerance_section.dart';

import '../support/drug_data_test_loader.dart';

List<dynamic> _presetDrugs() => [
  ...loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
  ...loadDrugDataListSync(ValenceDrugAssets.journalCommon),
  ...loadDrugDataListSync(ValenceDrugAssets.journalPrescription),
  ...loadDrugDataListSync(ValenceDrugAssets.journalChinaClass2),
];

Future<ValenceAppController> _bootController({bool accepted = true}) async {
  SharedPreferences.setMockInitialValues({
    if (accepted)
      'valence-app-preferences-v1': jsonEncode({
        'disclaimerAccepted': true,
        'onboardingCompletedVersion': 1,
        'journalDisclaimerAccepted': true,
        'showJournalDrugs': true,
        'journalGroups': ['common', 'prescription', 'china_class2'],
      }),
  });
  final ctrl = ValenceAppController();
  await ctrl.init(
    presetDrugs: _presetDrugs(),
    ddiConfigJson: loadBundledDdiConfigJsonSync(),
    loadBundledAssets: false,
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);
  return ctrl;
}

void main() {
  group('M2 Feelings domain: hybrid PK/PD coupling, trajectories & advice', () {
    test(
      'retroactive dose logging automatically updates live PK/PD analytics and trajectories',
      () async {
        final ctrl = await _bootController();
        addTearDown(ctrl.dispose);

        const baseH = 500000.0;
        // 1. Log feelings BEFORE any dose exists (all look like baseline initially)
        await ctrl.feelings.addFeeling(
          timeH: baseH - 1.0,
          valence: 0.1,
          arousal: -0.1,
          spread: 0.1,
          tags: const ['grounded'],
        );
        await ctrl.feelings.addFeeling(
          timeH: baseH + 1.5,
          valence: -0.45,
          arousal: 0.78,
          spread: 0.35,
          tags: const ['palpitations', 'anxious'],
        );
        await ctrl.feelings.addFeeling(
          timeH: baseH + 6.5,
          valence: -0.55,
          arousal: -0.35,
          spread: 0.25,
          tags: const ['body_heavy'],
        );

        expect(ctrl.feelings.analytics.trajectories, isEmpty);
        expect(ctrl.feelings.analytics.phaseBuckets, isEmpty);

        // 2. Retroactively log a caffeine dose at baseH -> live snapshotAt() joins automatically!
        await ctrl.engine.addDose(
          const DoseRecord(
            doseId: 'retro-caff-1',
            drugId: 'journal_caffeine',
            doseAmount: 200.0,
            timestamp: baseH,
            route: 'oral',
          ),
        );

        final analytics = ctrl.feelings.analytics;
        expect(analytics.trajectories, isNotEmpty);
        final traj = analytics.trajectories.first;
        expect(traj.drugId, 'journal_caffeine');
        expect(traj.waypoints.length, 3);
        expect(traj.waypoints.first.phase, FeelingPhaseKind.baseline);
        expect(analytics.phaseBuckets, isNotEmpty);
        expect(
          analytics.contexts.last.usedLiveEngine,
          isTrue,
        );
      },
    );

    test(
      'deterministic advice engine triggers accurate harm-reduction & clinical rules and all 26 rules localize in 4 languages',
      () {
        // Synthetic multi-substance + high-risk DDI + HRT trough + tolerance scenarios
        const baseH = 500100.0;
        const snap = PharmacologicalSnapshot(
          epochH: baseH,
          concentrations: [
            DrugConcentrationPoint(
              drugName: 'Estradiol',
              groupId: 'E2',
              unit: 'pg/mL',
              predicted: 55.0,
            ),
            DrugConcentrationPoint(
              drugName: 'Caffeine',
              groupId: 'caffeine',
              unit: 'mg/L',
              predicted: 3.2,
            ),
          ],
          effects: [
            DrugEffectPoint(
              drugId: 'journal_caffeine',
              name: 'Caffeine',
              pdMode: PdMode.acuteTolerance,
              targetGroup: PdTargetGroup.stimulant,
              intensity: 0.75,
              rawIntensity: 0.85,
              phase: EffectPhase.peak,
              receptorR: 0.55,
            ),
          ],
          tolerances: [
            DrugTolerancePoint(
              drugId: 'journal_caffeine',
              name: 'Caffeine',
              groupId: 'caffeine',
              receptorR: 0.55,
              toleranceFraction: 0.45,
            ),
          ],
          activeDdiWarnings: [
            ActiveDdiWarning(
              id: 'ddi-test-1',
              drugAId: 'a',
              drugAName: 'A',
              drugBId: 'b',
              drugBName: 'B',
              classA: 'dxm',
              classB: 'ssri',
              severity: DdiSeverity.danger,
              zhCnSummary: '危险',
              zhTwSummary: '危險',
              enSummary: 'Danger',
              jaSummary: '危険',
              activeUntilH: baseH + 12.0,
              sources: ['FDA'],
              reviewedAt: '2026-12',
            ),
          ],
          recentDosesWithin24h: [],
        );

        const entry = FeelingEntry(
          id: 'e1',
          timeH: baseH,
          valence: -0.6,
          arousal: 0.8,
          spread: 0.52,
          tags: ['palpitations', 'dissociation', 'insomnia'],
        );

        final summary = const FeelingAnalyticsSummary(
          contexts: [
            ResolvedFeelingContext(
              entry: entry,
              liveSnapshot: snap,
              usedLiveEngine: true,
            ),
          ],
          baseline: FeelingBaselineStats.empty,
          phaseBuckets: [
            FeelingPhaseBucket(
              drugId: 'journal_caffeine',
              drugName: 'Caffeine',
              groupId: 'caffeine',
              phase: FeelingPhaseKind.comedown,
              sampleCount: 3,
              meanValence: -0.4,
              meanArousal: -0.2,
              meanSpread: 0.3,
              deltaValence: -0.35,
              deltaArousal: -0.1,
            ),
          ],
          trajectories: [],
          tagFrequencies: {'palpitations': 1},
        );

        final advice = evaluateFeelingAdvice(analytics: summary, maxItems: 12);
        final ids = {for (final a in advice) a.ruleId};
        expect(ids, contains(FeelingAdviceRuleId.highRiskDdiActiveDistress));
        expect(ids, contains(FeelingAdviceRuleId.stimulantOverstimulation));
        expect(ids, contains(FeelingAdviceRuleId.multiSubstanceHighSpread));
        expect(ids, contains(FeelingAdviceRuleId.dissociationActiveWarning));
        expect(ids, contains(FeelingAdviceRuleId.highToleranceAttenuation));
        expect(ids, contains(FeelingAdviceRuleId.insomniaLateStimulant));
        expect(ids, contains(FeelingAdviceRuleId.statComedownPattern));
        // Highest priority warning comes first
        expect(advice.first.ruleId, FeelingAdviceRuleId.highRiskDdiActiveDistress);

        // Verify ALL 26 rules produce non-empty title & body in ALL 4 locales
        for (final loc in VlLocale.values) {
          final msg = getFeelingsMessages(loc);
          for (final ruleId in FeelingAdviceRuleId.values) {
            final copy = msg.adviceCopy(
              FeelingAdviceItem(
                ruleId: ruleId,
                severity: FeelingAdviceSeverity.info,
                priority: 50,
                subjectName: 'Caffeine',
                metricPercent: 40,
                sampleCount: 3,
              ),
            );
            expect(copy.title, isNotEmpty, reason: '$loc $ruleId empty title');
            expect(copy.body, isNotEmpty, reason: '$loc $ruleId empty body');
          }
        }
      },
    );

    test(
      'live Status Watch always anchors at nowH: clears decayed peak alerts, filters over/trace substances, deduplicates same-drug warnings, and works with 0 feelings',
      () {
        const peakH = 500100.0;
        const nowH = peakH + 14.0; // 14 hours later -> feeling is stale (>12h) and curves decayed

        // Historical feeling recorded during an earlier peak when BZD was above caution
        final oldPeakSnap = PharmacologicalSnapshot(
          epochH: peakH,
          concentrations: const [],
          effects: const [
            DrugEffectPoint(
              drugId: 'journal_flunitrazepam',
              name: 'Flunitrazepam',
              pdMode: PdMode.acuteTolerance,
              targetGroup: PdTargetGroup.gabaBzd,
              intensity: 0.92,
              rawIntensity: 0.96,
              phase: EffectPhase.peak,
              receptorR: 0.85,
              aboveCaution: true,
            ),
          ],
          tolerances: const [],
          activeDdiWarnings: const [],
          recentDosesWithin24h: const [],
          doseLoads24h: [
            DrugDoseLoadPoint(
              drugId: 'journal_flunitrazepam',
              drugName: 'Flunitrazepam',
              totalInTierUnit: 6.0,
              tierUnit: 'mg',
              doseCount24h: 2,
              evaluation: evaluateDoseSeverity(
                6.0,
                const DosageTiers(
                  unit: 'mg',
                  light: 0.5,
                  common: 1.0,
                  strong: 2.0,
                  danger: 4.0,
                ),
              ),
            ),
          ],
        );

        // Current snapshot at "now": Flunitrazepam decayed to 7% (NOT above caution),
        // Lorazepam is over (`已消退`), Fluvoxamine is 1% SERT trace (<5%).
        const liveNowDecayedSnap = PharmacologicalSnapshot(
          epochH: nowH,
          concentrations: [
            DrugConcentrationPoint(
              drugName: 'Flunitrazepam',
              groupId: 'flunitrazepam',
              unit: 'mg/L',
              predicted: 0.02,
            ),
            DrugConcentrationPoint(
              drugName: 'Lorazepam',
              groupId: 'lorazepam',
              unit: 'mg/L',
              predicted: 0.005,
            ),
            DrugConcentrationPoint(
              drugName: 'Fluvoxamine',
              groupId: 'fluvoxamine',
              unit: 'mg/L',
              predicted: 0.003,
            ),
          ],
          effects: [
            DrugEffectPoint(
              drugId: 'journal_flunitrazepam',
              name: 'Flunitrazepam',
              pdMode: PdMode.acuteTolerance,
              targetGroup: PdTargetGroup.gabaBzd,
              intensity: 0.07,
              rawIntensity: 0.12,
              phase: EffectPhase.after,
              receptorR: 0.72,
              aboveCaution: false,
            ),
            DrugEffectPoint(
              drugId: 'journal_lorazepam',
              name: 'Lorazepam',
              pdMode: PdMode.acuteTolerance,
              targetGroup: PdTargetGroup.gabaBzd,
              intensity: 0.0,
              rawIntensity: 0.0,
              phase: EffectPhase.over,
              receptorR: 0.90,
              aboveCaution: false,
            ),
            DrugEffectPoint(
              drugId: 'journal_fluvoxamine',
              name: 'Fluvoxamine',
              pdMode: PdMode.occupancy,
              targetGroup: PdTargetGroup.sert,
              intensity: 0.01,
              rawIntensity: 0.01,
              phase: EffectPhase.after,
              receptorR: 1.0,
              clinicalOnset: 0.16,
              aboveCaution: false,
            ),
          ],
          tolerances: [],
          activeDdiWarnings: [],
          recentDosesWithin24h: [],
        );

        const oldFeeling = FeelingEntry(
          id: 'old-f1',
          timeH: peakH,
          valence: -0.5,
          arousal: 0.4,
          spread: 0.66,
          tags: ['anxious'],
        );
        final staleSummary = FeelingAnalyticsSummary(
          contexts: [
            ResolvedFeelingContext(
              entry: oldFeeling,
              liveSnapshot: oldPeakSnap,
              usedLiveEngine: true,
            ),
          ],
          baseline: FeelingBaselineStats.empty,
          phaseBuckets: const [],
          trajectories: const [],
          tagFrequencies: const {'anxious': 1},
        );

        // 1. Anchored at `nowH`, stale peak alerts & faded-substance alerts MUST clear.
        final liveNowAdvice = evaluateFeelingAdvice(
          analytics: staleSummary,
          liveSnapshot: liveNowDecayedSnap,
          nowH: nowH,
          maxItems: 12,
        );
        final liveNowIds = {for (final a in liveNowAdvice) a.ruleId};
        expect(liveNowIds, isNot(contains(FeelingAdviceRuleId.maintenanceAboveCaution)));
        expect(liveNowIds, isNot(contains(FeelingAdviceRuleId.overdoseLoadAlert)));
        expect(liveNowIds, isNot(contains(FeelingAdviceRuleId.multiSubstanceHighSpread)));
        expect(liveNowIds, isNot(contains(FeelingAdviceRuleId.ssriEarlyOnsetAdjustment)));

        // 2. Even with a fresh high-spread feeling, over/1%-trace drugs + single active
        //    pathway must NOT trigger multiSubstanceHighSpread (falls back to highSpreadReflection).
        const freshFeeling = FeelingEntry(
          id: 'fresh-f2',
          timeH: nowH - 0.5,
          valence: -0.4,
          arousal: 0.2,
          spread: 0.66,
          tags: ['anxious'],
        );
        final freshSummary = const FeelingAnalyticsSummary(
          contexts: [
            ResolvedFeelingContext(
              entry: freshFeeling,
              liveSnapshot: liveNowDecayedSnap,
              usedLiveEngine: true,
            ),
          ],
          baseline: FeelingBaselineStats.empty,
          phaseBuckets: [],
          trajectories: [],
          tagFrequencies: {'anxious': 1},
        );
        final freshAdvice = evaluateFeelingAdvice(
          analytics: freshSummary,
          liveSnapshot: liveNowDecayedSnap,
          nowH: nowH,
          maxItems: 12,
        );
        final freshIds = {for (final a in freshAdvice) a.ruleId};
        expect(freshIds, isNot(contains(FeelingAdviceRuleId.multiSubstanceHighSpread)));
        expect(freshIds, isNot(contains(FeelingAdviceRuleId.ssriEarlyOnsetAdjustment)));
        expect(freshIds, contains(FeelingAdviceRuleId.highSpreadReflection));

        // 3. With ZERO feelings logged, live danger load at `nowH` STILL alerts,
        //    and deduplicates redundant maintenanceAboveCaution for the exact same drug.
        final zeroFeelingDanger = evaluateFeelingAdvice(
          analytics: FeelingAnalyticsSummary.empty,
          liveSnapshot: oldPeakSnap,
          nowH: peakH,
          maxItems: 12,
        );
        final zeroIds = {for (final a in zeroFeelingDanger) a.ruleId};
        expect(zeroIds, contains(FeelingAdviceRuleId.overdoseLoadAlert));
        expect(zeroIds, isNot(contains(FeelingAdviceRuleId.maintenanceAboveCaution)));
      },
    );

    test(
      'builds anonymized 7-day Markdown prompt and round-trips feelings inside v2 backup envelope',
      () async {
        final ctrl = await _bootController();
        addTearDown(ctrl.dispose);

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await ctrl.engine.addDose(
          DoseRecord(
            doseId: 'd-e2-1',
            drugId: 'hrt_ev',
            doseAmount: 5.0,
            timestamp: nowH - 4.0,
            route: 'injection',
          ),
        );
        await ctrl.feelings.addFeeling(
          timeH: nowH - 1.0,
          valence: 0.55,
          arousal: -0.25,
          spread: 0.18,
          points: const [VlQuadrantPoint(0.55, -0.25)],
          tags: const ['grounded', 'warmth'],
          note: 'Calm afternoon after injection',
          memberId: 'host-m3-preview',
        );

        final promptZh = buildWeeklyFeelingAnalysisPrompt(
          analytics: ctrl.feelings.analytics,
          msg: getFeelingsMessages(VlLocale.zhCN),
          nowH: nowH,
        );
        expect(promptZh, contains('D1 '));
        expect(promptZh, contains('+0.55'));
        expect(promptZh, contains('安定踏实'));
        expect(promptZh, contains('E2('));
        expect(promptZh, contains('指标说明：'));
        expect(promptZh, contains('n < 5'));
        expect(promptZh, isNot(contains('期间触发的联用风险')));

        // Backup v2 contract preserved (meta.version stays 2, feelings attached cleanly)
        final backupJson = ctrl.exportFullBackupJson();
        final decoded = jsonDecode(backupJson) as Map<String, dynamic>;
        expect((decoded['meta'] as Map)['version'], 2);
        expect(decoded['feelings'], isA<List>());
        expect((decoded['feelings'] as List).length, 1);

        final fresh = await _bootController();
        addTearDown(fresh.dispose);
        await fresh.importFullBackupJson(backupJson);

        expect(fresh.feelings.entries.length, 1);
        final restored = fresh.feelings.entries.first;
        expect(restored.valence, closeTo(0.55, 1e-3));
        expect(restored.arousal, closeTo(-0.25, 1e-3));
        expect(restored.tags, containsAll(['grounded', 'warmth']));
        expect(restored.note, 'Calm afternoon after injection');
        expect(restored.memberId, 'host-m3-preview');
      },
    );

    test(
      'prompt preserves ng/mL precision, shows SERT/eff% & 24h dose tier, flags resident drugs without fake Δ0, and lists caution+ DDIs',
      () {
        const nowH = 500200.0;
        const dxmTiers = DosageTiers(
          unit: 'mg',
          light: 100,
          common: 200,
          strong: 400,
          danger: 700,
        );
        const ddiDanger = ActiveDdiWarning(
          id: 'ddi-cit-dxm',
          drugAId: 'journal_citalopram',
          drugBId: 'journal_dextromethorphan',
          drugAName: 'Citalopram',
          drugBName: 'Dextromethorphan',
          classA: 'ssri',
          classB: 'dxm',
          severity: DdiSeverity.danger,
          zhCnSummary: '联用存在严重血清素综合征风险。',
          zhTwSummary: '聯用存在嚴重血清素症候群風險。',
          enSummary: 'High risk of serotonin syndrome.',
          jaSummary: 'セロトニン症候群の重大なリスクがあります。',
          activeUntilH: nowH + 12.0,
        );
        const ddiLow = ActiveDdiWarning(
          id: 'ddi-low-ignored',
          drugAId: 'a',
          drugBId: 'b',
          drugAName: 'A',
          drugBName: 'B',
          classA: 'a',
          classB: 'b',
          severity: DdiSeverity.lowRisk,
          zhCnSummary: '低风险不应出现',
          zhTwSummary: '低風險',
          enSummary: 'Low risk',
          jaSummary: '低リスク',
          activeUntilH: nowH + 12.0,
        );

        final snapWithDxm = PharmacologicalSnapshot(
          epochH: nowH - 2.0,
          concentrations: const [
            DrugConcentrationPoint(
              drugName: 'Citalopram',
              groupId: 'citalopram',
              unit: 'mg/L',
              predicted: 0.0447,
            ),
            DrugConcentrationPoint(
              drugName: 'Dextromethorphan',
              groupId: 'dxm',
              unit: 'mg/L',
              predicted: 0.20,
            ),
          ],
          effects: const [
            DrugEffectPoint(
              drugId: 'journal_citalopram',
              name: 'Citalopram',
              pdMode: PdMode.occupancy,
              targetGroup: PdTargetGroup.sert,
              intensity: 0.85,
              rawIntensity: 0.85,
              phase: EffectPhase.peak,
              receptorR: 1.0,
            ),
            DrugEffectPoint(
              drugId: 'journal_dextromethorphan',
              name: 'Dextromethorphan',
              pdMode: PdMode.acuteTolerance,
              targetGroup: PdTargetGroup.nmda,
              intensity: 0.72,
              rawIntensity: 0.82,
              phase: EffectPhase.peak,
              receptorR: 0.87,
            ),
          ],
          tolerances: const [
            DrugTolerancePoint(
              drugId: 'journal_dextromethorphan',
              name: 'Dextromethorphan',
              groupId: 'dxm',
              receptorR: 0.87,
              toleranceFraction: 0.13,
            ),
          ],
          activeDdiWarnings: const [ddiDanger, ddiLow],
          recentDosesWithin24h: const [],
          doseLoads24h: [
            DrugDoseLoadPoint(
              drugId: 'journal_dextromethorphan',
              drugName: 'Dextromethorphan',
              totalInTierUnit: 400.0,
              tierUnit: 'mg',
              doseCount24h: 1,
              evaluation: evaluateDoseSeverity(400.0, dxmTiers),
            ),
          ],
        );

        const snapResidentOnly = PharmacologicalSnapshot(
          epochH: nowH - 12.0,
          concentrations: [
            DrugConcentrationPoint(
              drugName: 'Citalopram',
              groupId: 'citalopram',
              unit: 'mg/L',
              predicted: 0.0447,
            ),
          ],
          effects: [
            DrugEffectPoint(
              drugId: 'journal_citalopram',
              name: 'Citalopram',
              pdMode: PdMode.occupancy,
              targetGroup: PdTargetGroup.sert,
              intensity: 0.85,
              rawIntensity: 0.85,
              phase: EffectPhase.peak,
              receptorR: 1.0,
            ),
          ],
          tolerances: [],
          activeDdiWarnings: [],
          recentDosesWithin24h: [],
        );

        final contexts = [
          const ResolvedFeelingContext(
            entry: FeelingEntry(
              id: 'f1',
              timeH: nowH - 24.0,
              valence: 0.10,
              arousal: -0.10,
              spread: 0.20,
            ),
            liveSnapshot: snapResidentOnly,
            usedLiveEngine: true,
          ),
          const ResolvedFeelingContext(
            entry: FeelingEntry(
              id: 'f2',
              timeH: nowH - 12.0,
              valence: 0.20,
              arousal: 0.00,
              spread: 0.30,
            ),
            liveSnapshot: snapResidentOnly,
            usedLiveEngine: true,
          ),
          ResolvedFeelingContext(
            entry: const FeelingEntry(
              id: 'f3',
              timeH: nowH - 2.0,
              valence: -0.30,
              arousal: 0.70,
              spread: 0.70,
              tags: ['dissociation'],
            ),
            liveSnapshot: snapWithDxm,
            usedLiveEngine: true,
          ),
        ];

        final summary = FeelingAnalyticsSummary(
          contexts: contexts,
          baseline: const FeelingBaselineStats(
            sampleCount: 3,
            meanValence: 0.0,
            meanArousal: 0.2,
            meanSpread: 0.4,
            hasDrugFreeBaseline: false,
          ),
          phaseBuckets: const [
            FeelingPhaseBucket(
              drugId: 'journal_citalopram',
              drugName: 'Citalopram',
              groupId: 'citalopram',
              phase: FeelingPhaseKind.steadyState,
              sampleCount: 3,
              meanValence: 0.0,
              meanArousal: 0.2,
              meanSpread: 0.4,
              deltaValence: 0.0,
              deltaArousal: 0.0,
              hasBaselineDelta: false,
            ),
          ],
          trajectories: const [],
          tagFrequencies: const {'dissociation': 1},
        );

        final promptZh = buildWeeklyFeelingAnalysisPrompt(
          analytics: summary,
          msg: getFeelingsMessages(VlLocale.zhCN),
          nowH: nowH,
        );

        // 1. Native concentration precision + PD occupancy / effect % + 24h dosage tier
        expect(promptZh, isNot(contains('0.0 mg/L')));
        expect(promptZh, contains('Citalopram(SERT:85% 44.7 ng/mL)'));
        expect(
          promptZh,
          contains(
            'Dextromethorphan(peak eff:72% 200.0 ng/mL 24h:400mg/重度 tol:13%)',
          ),
        );

        // 2. Metric legend included under summary
        expect(promptZh, contains('指标说明：'));
        expect(promptZh, contains('混杂度'));

        // 3. Resident drug replaces fake ΔV +0.00 / ΔA +0.00 with explicit note + n < 5 guardrail
        expect(promptZh, contains('全周期常驻，无非用药对照基线'));
        expect(promptZh, isNot(contains('ΔV +0.00, ΔA +0.00')));
        expect(promptZh, contains('n < 5'));

        // 4. Caution+ DDI section included; lowRisk excluded
        expect(promptZh, contains('## 期间触发的联用风险'));
        expect(
          promptZh,
          contains('[危险] Citalopram + Dextromethorphan — 联用存在严重血清素综合征风险。'),
        );
        expect(promptZh, isNot(contains('低风险不应出现')));

        // All 4 locales produce clean localized prompts
        for (final loc in VlLocale.values) {
          final p = buildWeeklyFeelingAnalysisPrompt(
            analytics: summary,
            msg: getFeelingsMessages(loc),
            nowH: nowH,
          );
          expect(p, contains('Citalopram(SERT:85% 44.7 ng/mL)'));
          expect(p, contains('Citalopram + Dextromethorphan'));
          expect(p, contains('n < 5'));
        }
      },
    );
  });

  group('M2 Feelings UI: Dock-to-Sheet half<->full morph, PK overlay & Insights', () {
    testWidgets(
      'mobile Dock-to-Sheet switches to Log Feeling, preserves canvas marks across half->full morph, saves cleanly, and renders Insights + Prompt copy',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copiedClipboard = (call.arguments as Map)['text']?.toString();
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final ctrl = await tester.runAsync(() => _bootController());
        await tester.runAsync(() async {
          final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
          await ctrl!.engine.addDose(
            DoseRecord(
              doseId: 'm2-dose-1',
              drugId: 'hrt_ev',
              doseAmount: 5.0,
              timestamp: nowH - 3.0,
              route: 'injection',
            ),
          );
        });

        await tester.pumpWidget(ValenceRootApp(controller: ctrl!));
        await tester.pumpAndSettle();

        // 1. Open Dock-to-Sheet in half detent and switch to "记感受"
        ctrl.workbench.setMobileDockDetent(VlDockDetent.half);
        await tester.pumpAndSettle();
        await tester.tap(find.text('记感受'));
        await tester.pumpAndSettle();

        final canvasFinder = find.byKey(const ValueKey('feeling-quadrant-canvas'));
        expect(canvasFinder, findsOneWidget);
        // Half-height Dock-to-Sheet keeps canvas compact so actions + Save fit without overflow
        final halfCanvasSize = tester.getSize(canvasFinder);
        expect(halfCanvasSize.height, lessThan(halfCanvasSize.width));
        expect(
          find.byKey(const ValueKey('feeling-datetime-picker')),
          findsOneWidget,
        );
        // Tags stay hidden before touching the canvas -> zero intake-form clutter
        expect(find.text('专注清晰'), findsNothing);

        // Tap inside canvas in half-height Dock-to-Sheet -> contextual quadrant tags appear
        final canvasCenter = tester.getCenter(canvasFinder);
        await tester.tapAt(canvasCenter + const Offset(45, -35));
        await tester.pumpAndSettle();
        expect(find.text('专注清晰'), findsOneWidget);

        // Expand Dock-to-Sheet to full detent (non-fullscreen!) -> morphs cleanly to a true 1:1 square
        ctrl.workbench.setMobileDockDetent(VlDockDetent.full);
        await tester.pumpAndSettle();
        final fullSheetCanvasSize = tester.getSize(canvasFinder);
        expect(fullSheetCanvasSize.width, closeTo(fullSheetCanvasSize.height, 1.0));

        // Verify tag tray stays flush-left aligned with time capsule in BOTH collapsed & expanded states
        // and smoothly animates extra tags via VlCollapse when toggling "+ 更多" / "收起".
        final pickerLeft = tester
            .getTopLeft(find.byKey(const ValueKey('feeling-datetime-picker')))
            .dx;
        final firstPrimaryTag = find.ancestor(
          of: find.text('专注清晰'),
          matching: find.byType(VlTag),
        );
        expect(tester.getTopLeft(firstPrimaryTag).dx, closeTo(pickerLeft, 1.0));
        final moreChip = find.byKey(const ValueKey('feeling-tags-more-chip'));
        await tester.ensureVisible(moreChip);
        await tester.pumpAndSettle();
        await tester.tap(moreChip);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(firstPrimaryTag).dx, closeTo(pickerLeft, 1.0));
        final firstExtraTag = find.ancestor(
          of: find.text('手抖'),
          matching: find.byType(VlTag),
        );
        expect(tester.getTopLeft(firstExtraTag).dx, closeTo(pickerLeft, 1.0));
        // Collapse extra tags: mid-way through VlCollapse (120ms), extra tag stays mounted while animating out
        await tester.tap(moreChip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('手抖'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.text('手抖'), findsNothing);
        expect(tester.getTopLeft(firstPrimaryTag).dx, closeTo(pickerLeft, 1.0));

        // 2. Tap Full-Screen button -> opens VlPushPage with full canvas preserving mark!
        final fullBtn = find.byKey(
          const ValueKey('feeling-canvas-fullscreen-btn'),
        );
        await tester.ensureVisible(fullBtn);
        await tester.pumpAndSettle();
        await tester.tap(fullBtn);
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingCanvas);
        final fullCanvasFinder = find.byKey(
          const ValueKey('feeling-fullscreen-canvas'),
        );
        expect(fullCanvasFinder, findsOneWidget);
        final fullCanvasSize = tester.getSize(fullCanvasFinder);
        expect(fullCanvasSize.width, closeTo(fullCanvasSize.height, 1.0));
        expect(find.textContaining('兴奋 / 愉悦'), findsWidgets);
        await tester.ensureVisible(
          find.byKey(const ValueKey('feeling-fullscreen-done-btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey('feeling-fullscreen-done-btn')),
        );
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet, isNull);

        // 3. Tap Note selector button (matching drug selector style) -> opens Note Editor PushPage!
        final noteBtn = find.byKey(const ValueKey('feeling-note-picker-btn'));
        await tester.ensureVisible(noteBtn);
        await tester.pumpAndSettle();
        await tester.tap(noteBtn);
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingNote);
        final editor = find.byKey(
          const ValueKey('feeling-note-editor-textarea'),
        );
        expect(editor, findsOneWidget);
        await tester.enterText(
          find.descendant(of: editor, matching: find.byType(EditableText)),
          '午后精力充沛',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('feeling-note-done-btn')));
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet, isNull);
        expect(find.textContaining('午后精力充沛'), findsOneWidget);

        // 4. Toggle somatic tag & save -> folds Dock cleanly
        await tester.ensureVisible(find.text('专注清晰'));
        await tester.tap(find.text('专注清晰'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('feeling-save-btn')));
        await tester.tap(find.byKey(const ValueKey('feeling-save-btn')));
        await tester.pumpAndSettle();

        expect(ctrl.feelings.entries.length, 1);
        expect(ctrl.feelings.entries.first.tags, contains('focused'));
        expect(ctrl.feelings.entries.first.note, '午后精力充沛');
        expect(ctrl.workbench.mobileDockDetent, VlDockDetent.docked);

        // 5. Switch to unified Records tab -> feeling entry & compact phase shifts share the Dose timeline!
        ctrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();
        expect(find.textContaining('兴奋 / 愉悦'), findsWidgets);
        expect(find.textContaining('午后精力充沛'), findsWidgets);
        expect(find.text('阶段情绪偏移'), findsOneWidget);

        // 5b. Timeline feeling entry uses an Inspect button (never Delete), opens
        //     FeelingInspectorView with quadrant canvas, tags, note, and update/delete.
        final feelingId = ctrl.feelings.entries.first.id;
        final feelingRow = find.byKey(ValueKey('feeling-entry-$feelingId'));
        expect(feelingRow, findsOneWidget);
        final rowIconButtons = tester.widgetList<VlIconButton>(
          find.descendant(of: feelingRow, matching: find.byType(VlIconButton)),
        );
        expect(rowIconButtons.length, 1);
        expect(rowIconButtons.first.icon, 'eye');

        await tester.tap(
          find.descendant(of: feelingRow, matching: find.byType(VlIconButton)),
        );
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingDetail);
        expect(ctrl.feelings.entries.length, 1);
        expect(
          find.byKey(const ValueKey('feeling-inspector-canvas')),
          findsOneWidget,
        );
        expect(find.text('午后精力充沛'), findsWidgets);

        final noteField = find.byKey(const ValueKey('feeling-inspector-note'));
        await tester.ensureVisible(noteField);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(of: noteField, matching: find.byType(EditableText)),
          '午后精力充沛，喝水后更平稳',
        );
        await tester.pumpAndSettle();

        final saveInspectorBtn = find.byKey(
          const ValueKey('feeling-inspector-save-btn'),
        );
        await tester.ensureVisible(saveInspectorBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveInspectorBtn);
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet, isNull);
        expect(ctrl.feelings.entries.first.note, '午后精力充沛，喝水后更平稳');
        expect(find.textContaining('喝水后更平稳'), findsWidgets);

        // 6. Switch to Insights tab -> Feelings section sits ABOVE Tolerance section + Prompt copy works
        ctrl.workbench.setMobileTab(MobileTab.calibration);
        await tester.pumpAndSettle();

        final feelingsTop = tester
            .getTopLeft(find.byType(FeelingsInsightsSection))
            .dy;
        final toleranceTop = tester
            .getTopLeft(find.byType(InsightsToleranceSection))
            .dy;
        expect(feelingsTop, lessThan(toleranceTop));

        final promptBtn = find.byKey(const ValueKey('feelings-copy-prompt-btn'));
        await tester.ensureVisible(promptBtn);
        await tester.pumpAndSettle();
        await tester.tap(promptBtn);
        await tester.pumpAndSettle();

        expect(copiedClipboard, isNotNull);
        expect(copiedClipboard, contains('The Valence Project'));
        expect(copiedClipboard, contains('专注清晰'));

        // 7. Re-open feeling inspector and verify two-step delete removes entry safely.
        ctrl.workbench.openFeelingInspector(feelingId, ctrl.locale.locale);
        await tester.pumpAndSettle();
        final deleteBtn = find.byKey(
          const ValueKey('feeling-inspector-delete-btn'),
        );
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(ctrl.feelings.entries.length, 1);
        expect(find.text('确认删除'), findsOneWidget);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(ctrl.feelings.entries, isEmpty);
        expect(ctrl.workbench.mobileSheet, isNull);

        // Drain the 5s undo toast auto-dismiss timer before test teardown
        await tester.pump(const Duration(seconds: 6));
      },
    );
  });
}
