import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/features/feelings/domain/feeling_models.dart';
import 'package:valence_app/features/feelings/domain/feeling_prompt_builder.dart';
import 'package:valence_app/features/feelings/ui/feeling_composer.dart';
import 'package:valence_app/i18n/domains/feelings_messages.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/insights_tolerance_section.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_cards.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_model.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_painter.dart';

import '../support/drug_data_test_loader.dart';

Future<ValenceAppController> _bootController({
  Map<String, Object>? prefsValues,
}) async {
  SharedPreferences.setMockInitialValues(prefsValues ?? const {});
  final ctrl = ValenceAppController();
  await ctrl.init(
    presetDrugs: loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
    ddiConfigJson: loadBundledDdiConfigJsonSync(),
    loadBundledAssets: false,
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);
  return ctrl;
}

void main() {
  group('Pure-Dart Mood Waveforms, Daily Trajectories & Drug-Free Prompt', () {
    test(
      'buildVerticalMoodTracks interpolates Valence & Arousal onto 0..1 with neutral midline and markers',
      () {
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final feelings = [
          FeelingEntry(
            id: 'f1',
            timeH: nowH - 8.0,
            valence: -0.6,
            arousal: -0.4,
            spread: 0.2,
            tags: const ['drowsy'],
            note: '早起困倦',
          ),
          FeelingEntry(
            id: 'f2',
            timeH: nowH - 4.0,
            valence: 0.2,
            arousal: 0.6,
            spread: 0.15,
            tags: const ['focused'],
            note: '上午专注',
          ),
          FeelingEntry(
            id: 'f3',
            timeH: nowH - 1.0,
            valence: 0.7,
            arousal: -0.2,
            spread: 0.1,
            tags: const ['grounded'],
            note: '散步后很平静',
          ),
        ];

        final both = buildVerticalMoodTracks(
          feelings: feelings,
          mode: TimelineMoodTrackMode.both,
          nowH: nowH,
          minEpochH: nowH - 24.0,
          maxEpochH: nowH + 12.0,
          valenceColor: const Color(0xFF10B981),
          arousalColor: const Color(0xFFF59E0B),
          valenceLabel: '愉悦度',
          arousalLabel: '唤醒度',
        );
        expect(both.length, 2);
        expect(both[0].id, 'mood-valence');
        expect(both[1].id, 'mood-arousal');
        expect(both[0].neutralGuideNorm, 0.5);
        expect(both[0].markerPoints.length, 3);
        expect(both[0].points.length, greaterThan(10));
        expect(both[0].markerPoints.first.normValue, closeTo(0.2, 1e-6));
        expect(both[0].markerPoints.last.normValue, closeTo(0.85, 1e-6));

        final valOnly = buildVerticalMoodTracks(
          feelings: feelings,
          mode: TimelineMoodTrackMode.valence,
          nowH: nowH,
          minEpochH: nowH - 24.0,
          maxEpochH: nowH + 12.0,
          valenceColor: const Color(0xFF10B981),
          arousalColor: const Color(0xFFF59E0B),
          valenceLabel: '愉悦度',
          arousalLabel: '唤醒度',
        );
        expect(valOnly.length, 1);
        expect(valOnly.single.id, 'mood-valence');

        final arOnly = buildVerticalMoodTracks(
          feelings: feelings,
          mode: TimelineMoodTrackMode.arousal,
          nowH: nowH,
          minEpochH: nowH - 24.0,
          maxEpochH: nowH + 12.0,
          valenceColor: const Color(0xFF10B981),
          arousalColor: const Color(0xFFF59E0B),
          valenceLabel: '愉悦度',
          arousalLabel: '唤醒度',
        );
        expect(arOnly.length, 1);
        expect(arOnly.single.id, 'mood-arousal');
      },
    );
  });

  group('Feelings-Only Onboarding, Dock, Mood Timeline & Insights UI', () {
    testWidgets(
      'Onboarding feelings-only focus skips substance libraries and hides medication toggles',
      (t) async {
        t.view.devicePixelRatio = 1.0;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);

        final ctrl = await t.runAsync(() => _bootController());
        addTearDown(ctrl!.dispose);

        await t.pumpWidget(ValenceRootApp(controller: ctrl));
        await t.pumpAndSettle();

        // Step 1: Disclaimer
        expect(
          find.byKey(const ValueKey('valence-onboarding-flow')),
          findsOneWidget,
        );
        await t.tap(
          find.byKey(const ValueKey('onboarding-accept-disclaimer-btn')),
        );
        await t.pumpAndSettle();

        // Step 2: Theme -> Next
        await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
        await t.pumpAndSettle();

        // Step 3: Select Feelings-Only focus
        final feelingsOnlyCard = find.byKey(
          const ValueKey('onboarding-focus-feelings-only'),
        );
        await t.ensureVisible(feelingsOnlyCard);
        await t.tap(feelingsOnlyCard);
        await t.pumpAndSettle();
        expect(ctrl.prefs.usageFocus, UsageFocus.feelingsOnly);
        expect(ctrl.prefs.isFeelingsOnlyMode, isTrue);
        expect(find.text('步骤 3 / 4'), findsOneWidget);

        // Step 4: Features (now final step -> Finish button, no medication toggles)
        await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
        await t.pumpAndSettle();
        expect(find.text('步骤 4 / 4'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('onboarding-feat-state-notes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('onboarding-feat-tolerance-card')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('onboarding-feat-auto-deduct')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('onboarding-finish-btn')),
          findsOneWidget,
        );

        await t.tap(find.byKey(const ValueKey('onboarding-finish-btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('valence-onboarding-flow')),
          findsNothing,
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'Feelings-only shell renders 3-tab dock, 1-step composer, mood waveforms, wide feeling cards, and mood insights',
      (t) async {
        t.view.devicePixelRatio = 1.0;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);

        final ctrl = await t.runAsync(
          () => _bootController(
            prefsValues: {
              'valence-app-preferences-v1': jsonEncode({
                'disclaimerAccepted': true,
                'onboardingCompletedVersion': 1,
                'usageFocus': 'feelings_only',
              }),
            },
          ),
        );
        addTearDown(ctrl!.dispose);

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await t.runAsync(() async {
          await ctrl.feelings.addFeeling(
            timeH: nowH - 6.0,
            valence: -0.45,
            arousal: 0.45,
            spread: 0.22,
            tags: const ['anxious'],
            note: '上午节奏有点赶',
          );
          await ctrl.feelings.addFeeling(
            timeH: nowH - 1.5,
            valence: 0.68,
            arousal: -0.25,
            spread: 0.14,
            tags: const ['grounded', 'focused'],
            note: '散步后状态很稳',
          );
        });

        // Verify daily calendar trajectories are populated even with 0 doses
        expect(ctrl.feelings.analytics.dayTrajectories, isNotEmpty);
        expect(ctrl.feelings.analytics.trajectories, isEmpty);

        // Verify drug-free Markdown prompt excludes medication columns
        final prompt = buildWeeklyFeelingAnalysisPrompt(
          analytics: ctrl.feelings.analytics,
          msg: getFeelingsMessages(VlLocale.zhCN),
          nowH: nowH,
          moodOnly: true,
        );
        expect(prompt, contains('| 时间 | 效价 V | 唤醒 A | 混杂度 | 标签与备注 |'));
        expect(prompt, contains('散步后状态很稳'));
        expect(prompt, isNot(contains('无活跃药物')));

        await t.pumpWidget(ValenceRootApp(controller: ctrl));
        await t.pumpAndSettle();

        // 1. Mobile title bar & 3-tab bottom dock (no Planning tab!)
        expect(find.text('感受时间轴'), findsOneWidget);
        final dock = t.widget<VlBottomDock>(find.byType(VlBottomDock));
        expect(dock.items.length, 3);
        expect(dock.items.map((i) => i.id).toList(), [
          MobileTab.curve.name,
          MobileTab.records.name,
          MobileTab.calibration.name,
        ]);
        expect(find.textContaining('上次感受'), findsOneWidget);

        // 2. Vertical timeline renders mood mode capsule, smooth Valence/Arousal
        //    tracks, and wide feeling cards (no pharmacology controls or tolerance card).
        expect(
          find.byKey(const ValueKey('timeline-mood-mode-capsule')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('timeline-track-mode-capsule')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('timeline-bottom-tolerance-card')),
          findsNothing,
        );
        final painter = t
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        expect(
          painter.tracks.map((tr) => tr.id).toList(),
          ['mood-valence', 'mood-arousal'],
        );
        final feelingCards = t
            .widgetList<TimelineFeelingCard>(find.byType(TimelineFeelingCard))
            .toList();
        expect(feelingCards.length, 2);
        expect(feelingCards.every((c) => c.wide), isTrue);

        // 3. Expanding bottom dock opens FeelingComposer directly (no dose/mood toggle)
        ctrl.workbench.setMobileDockDetent(VlDockDetent.half);
        await t.pumpAndSettle();
        expect(find.byType(FeelingComposer), findsOneWidget);
        expect(find.byKey(const ValueKey('dock-mode-switcher')), findsNothing);
        ctrl.workbench.setMobileDockDetent(VlDockDetent.docked);
        await t.pumpAndSettle();

        // 4. Insights tab adapts to 2-row mood hub, hides medication cards &
        //    tolerance section, and renders By Day / 7 Days quadrant canvas.
        ctrl.workbench.setMobileTab(MobileTab.calibration);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insight-hub-mood-avg')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('insight-hub-mood-stability')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('insight-hub-patterns')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('insight-hub-reports')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('insight-hub-usage')), findsNothing);
        expect(find.byKey(const ValueKey('insight-hub-inbody')), findsNothing);
        expect(
          find.byKey(const ValueKey('insight-hub-receptor-load')),
          findsNothing,
        );
        expect(find.byType(InsightsToleranceSection), findsNothing);
        expect(
          find.byKey(const ValueKey('feelings-trajectory-mode-seg')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('feelings-trajectory-canvas')),
          findsOneWidget,
        );

        // Switch quadrant trajectory to 7-day spread cleanly
        final weekOpt = find.descendant(
          of: find.byKey(const ValueKey('feelings-trajectory-mode-seg')),
          matching: find.text('近 7 天'),
        );
        await t.ensureVisible(weekOpt);
        await t.tap(weekOpt);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('feelings-trajectory-canvas')),
          findsOneWidget,
        );

        // 5. Switching UsageFocus back to comprehensive restores 4-tab dock
        ctrl.prefs.setUsageFocus(UsageFocus.comprehensive);
        await t.pumpAndSettle();
        final restoredDock = t.widget<VlBottomDock>(find.byType(VlBottomDock));
        expect(restoredDock.items.length, 4);
        expect(t.takeException(), isNull);
      },
    );
  });
}
