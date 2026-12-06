import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/charts/valence_effect_chart.dart';
import 'package:valence_app/ui/charts/valence_pk_chart.dart';
import 'package:valence_app/ui/valence_shell.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';
import 'package:valence_app/ui/views/day_detail_view.dart';
import 'package:valence_app/ui/views/substance_stats_view.dart';
import 'package:valence_app/ui/views/tolerance_detail_view.dart';
import 'package:valence_app/ui/widgets/home_stats_cards.dart';
import 'package:valence_app/ui/widgets/tolerance_timeline_chart.dart';

import '../support/test_app_harness.dart';

void main() {
  group('Borderless timeline, DayDetailView, HomeStatsCards & ToleranceDetailView', () {
    testWidgets(
      'mobile history timeline is borderless & continuous across days; edit button edits dose; tapping day opens DayDetailView with PK + Effect + Tolerance; home cards open Stats & Tolerance push pages',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 390);
        addTearDown(ctrl.dispose);
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Home page shows borderless DoseDayTimelineBlock + modular 30d usage & tolerance preview cards
        expect(find.byType(CurveWorkspace), findsOneWidget);
        expect(find.byType(HomeMonthlyUsageCard), findsOneWidget);
        expect(find.byType(HomeTolerancePreviewCard), findsOneWidget);
        final usageCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        final tolCard = find.byKey(const ValueKey('home-tolerance-card'));
        expect(usageCard, findsOneWidget);
        expect(tolCard, findsOneWidget);
        // Preview cards must share identical height both stacked and side-by-side
        final stackedUsageRect = tester.getRect(usageCard);
        final stackedTolRect = tester.getRect(tolCard);
        expect(stackedUsageRect.height, closeTo(stackedTolRect.height, 0.5));
        ctrl.prefs.setHomeCardSpan(
          isDesktop: false,
          card: HomeCardId.usageStats,
          span: HomeCardSpan.half,
        );
        ctrl.prefs.setHomeCardSpan(
          isDesktop: false,
          card: HomeCardId.tolerancePreview,
          span: HomeCardSpan.half,
        );
        await tester.pumpAndSettle();
        final sideUsageRect = tester.getRect(usageCard);
        final sideTolRect = tester.getRect(tolCard);
        expect(sideUsageRect.top, closeTo(sideTolRect.top, 0.5));
        expect(sideUsageRect.height, closeTo(sideTolRect.height, 0.5));
        expect(sideUsageRect.bottom, closeTo(sideTolRect.bottom, 0.5));
        ctrl.prefs.resetHomeLayout(isDesktop: false);
        await tester.pumpAndSettle();
        await tester.ensureVisible(usageCard);
        await tester.tap(usageCard);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.substanceStats,
        );
        expect(find.byType(SubstanceStatsView), findsOneWidget);
        // Switch metric & window cleanly
        await tester.tap(find.text('使用记录'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('14天'));
        await tester.pumpAndSettle();
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // Tap tolerance preview card -> opens level-2 ToleranceDetailView VlPushPage
        await tester.ensureVisible(tolCard);
        await tester.tap(tolCard);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.toleranceDetail,
        );
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(find.text('完全耐受'), findsWidgets);
        expect(find.text('耐受性减半'), findsWidgets);
        expect(find.text('耐受性完全消退'), findsWidgets);
        expect(find.textContaining('解离剂'), findsWidgets);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 2. Switch to mobile Records tab -> verify continuous inter-day timeline flags
        ctrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();

        final now = DateTime.now();
        final todayKey = formatDayKey(DateTime(now.year, now.month, now.day));
        final prevKey = formatDayKey(DateTime(now.year, now.month, now.day - 2));
        final todayBlockFinder = find.byKey(ValueKey('history-day-$todayKey'));
        final prevBlockFinder = find.byKey(ValueKey('history-day-$prevKey'));
        expect(todayBlockFinder, findsOneWidget);
        expect(prevBlockFinder, findsOneWidget);

        final todayBlock = tester.widget<VlDayTimelineGroup>(todayBlockFinder);
        final prevBlock = tester.widget<VlDayTimelineGroup>(prevBlockFinder);
        expect(todayBlock.isFirstGroup, isTrue);
        expect(todayBlock.isLastGroup, isFalse);
        expect(prevBlock.isFirstGroup, isFalse);
        expect(prevBlock.isLastGroup, isTrue);

        // 3. Edit button opens editDose ONLY
        final editButtons = find.descendant(
          of: todayBlockFinder,
          matching: find.byWidgetPredicate(
            (w) =>
                w is VlIconButton &&
                w.icon == 'edit' &&
                w.size == VlIconButtonSize.md,
          ),
        );
        expect(editButtons, findsNWidgets(2));
        await tester.tap(editButtons.first);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.editDose);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 4. Clicking dose body inside day block opens level-2 DayDetailView with PK + Effect + Tolerance charts & drug cards
        await tester.tap(
          find
              .descendant(
                of: todayBlockFinder,
                matching: find.text('戊酸雌二醇'),
              )
              .first,
        );
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.dayDetail);
        expect(find.byType(DayDetailView), findsOneWidget);
        final dayPkFinder = find.descendant(
          of: find.byType(DayDetailView),
          matching: find.byType(ValencePkChart),
        );
        final dayEffFinder = find.descendant(
          of: find.byType(DayDetailView),
          matching: find.byType(ValenceEffectChart),
        );
        expect(dayPkFinder, findsOneWidget);
        expect(dayEffFinder, findsOneWidget);
        final dayPkWidget = tester.widget<ValencePkChart>(dayPkFinder);
        final dayEffWidget = tester.widget<ValenceEffectChart>(dayEffFinder);
        expect(dayPkWidget.showToolbar, isTrue);
        expect(dayPkWidget.showScrubber, isTrue);
        expect(
          dayPkWidget.windowOptions,
          equals(const [PkTimeWindow.day, PkTimeWindow.h48]),
        );
        expect(dayEffWidget.showToolbar, isTrue);
        expect(dayEffWidget.showScrubber, isTrue);
        expect(
          dayEffWidget.windowOptions,
          equals(const [EffectWindow.day, EffectWindow.h48]),
        );
        // Only Day / 48h options appear in DayDetailView charts (no 周 / 月 / 全部)
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('48h')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('周')),
          findsNothing,
        );
        expect(
          find.descendant(of: dayPkFinder, matching: find.text('全部')),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: dayPkFinder, matching: find.text('48h')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(DayDetailView),
            matching: find.byType(ToleranceTimelineChart),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(DayDetailView),
            matching: find.byType(CurveKpiTileCard),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desktop HomeStatsCards render side-by-side and open SubstanceStats & Tolerance tabs cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 1280);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final usageCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        final tolCard = find.byKey(const ValueKey('home-tolerance-card'));
        expect(usageCard, findsOneWidget);
        expect(tolCard, findsOneWidget);
        // Side-by-side bottom preview cards must align in top, bottom, and height
        final usageCardRect = tester.getRect(usageCard);
        final tolCardRect = tester.getRect(tolCard);
        expect(usageCardRect.top, closeTo(tolCardRect.top, 0.5));
        expect(usageCardRect.height, closeTo(tolCardRect.height, 0.5));
        expect(usageCardRect.bottom, closeTo(tolCardRect.bottom, 0.5));

        await tester.ensureVisible(usageCard);
        await tester.tap(usageCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.substanceStats);
        expect(find.byType(SubstanceStatsView), findsOneWidget);

        ctrl.workbench.openCurveTab();
        await tester.pumpAndSettle();

        await tester.ensureVisible(tolCard);
        await tester.tap(tolCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.toleranceDetail);
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(find.byType(ReceptorToleranceCurveChart), findsOneWidget);

        // Desktop Insights sidebar renders detailed tolerance analysis & opens full tab
        ctrl.workbench.openCurveTab();
        ctrl.workbench.setActivitySection(ActivitySection.help);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insights-tolerance-section')),
          findsOneWidget,
        );
        expect(find.byType(ReceptorToleranceCurveChart), findsWidgets);
        final openFullDesktop = find.byKey(
          const ValueKey('insights-open-tolerance-detail-btn'),
        );
        await tester.ensureVisible(openFullDesktop);
        await tester.tap(openFullDesktop);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.toleranceDetail);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'effect chart has no inline tolerance pill, Settings toggles tolerance attenuation & effect curve visibility, timeline hover avoids dark flash, and Insights shows PK/PD tolerance analysis',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 390);
        addTearDown(ctrl.dispose);
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: ctrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tolerance linkage & effect curve are enabled by default, with NO toolbar pill button on effect chart
        expect(ctrl.prefs.toleranceAttenuationEnabled, isTrue);
        expect(ctrl.prefs.showEffectCurve, isTrue);
        expect(find.byType(ValenceEffectChart), findsOneWidget);
        expect(find.text('耐受联动'), findsNothing);

        // Open Settings push page and verify both switches control preferences & home view
        ctrl.workbench.openSettingsPage(ctrl.locale.locale);
        await tester.pumpAndSettle();
        final showEffSwitch = find.byKey(
          const ValueKey('settings-show-effect-curve-switch'),
        );
        final tolAttenSwitch = find.byKey(
          const ValueKey('settings-tolerance-attenuation-switch'),
        );
        await tester.ensureVisible(tolAttenSwitch);
        await tester.tap(tolAttenSwitch);
        await tester.pumpAndSettle();
        expect(ctrl.prefs.toleranceAttenuationEnabled, isFalse);

        await tester.ensureVisible(showEffSwitch);
        await tester.tap(showEffSwitch);
        await tester.pumpAndSettle();
        expect(ctrl.prefs.showEffectCurve, isFalse);

        // Close Settings -> subjective effect chart is now hidden on Home
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();
        expect(find.byType(ValenceEffectChart), findsNothing);

        // Restore both preferences to true -> chart returns
        ctrl.prefs.setShowEffectCurve(true);
        ctrl.prefs.setToleranceAttenuationEnabled(true);
        await tester.pumpAndSettle();
        expect(find.byType(ValenceEffectChart), findsOneWidget);

        // 2. VlDayTimelineGroup rest AnimatedContainer uses alpha-0 bgHover (not black 0x00000000)
        final firstDayBlock = find
            .byWidgetPredicate((w) => w is VlDayTimelineGroup)
            .first;
        final animContainers = tester.widgetList<AnimatedContainer>(
          find.descendant(
            of: firstDayBlock,
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(animContainers, isNotEmpty);
        final dayBg =
            (animContainers.first.decoration as BoxDecoration?)?.color;
        expect(dayBg, isNotNull);
        expect(dayBg!.a, equals(0.0));
        // RGB channels must NOT all be 0 (Colors.transparent), preventing dark-gray hover flash
        expect(dayBg.r + dayBg.g + dayBg.b, greaterThan(0.0));

        // 3. Mobile Insights tab renders PK/PD Tolerance Analysis (curve + timeline + breakdown)
        ctrl.workbench.setMobileTab(MobileTab.calibration);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insights-tolerance-section')),
          findsOneWidget,
        );
        expect(find.byType(ReceptorToleranceCurveChart), findsOneWidget);
        expect(find.byType(ToleranceTimelineChart), findsOneWidget);
        expect(find.textContaining('EC50 ×'), findsWidgets);
        expect(find.textContaining('k_down'), findsWidgets);

        // Switch range cleanly (7天 / 60天)
        final range7 = find.text('7天');
        await tester.ensureVisible(range7);
        await tester.tap(range7);
        await tester.pumpAndSettle();
        await tester.tap(find.text('60天'));
        await tester.pumpAndSettle();

        // Open full ToleranceDetailView VlPushPage from Insights
        final openFullBtn = find.byKey(
          const ValueKey('insights-open-tolerance-detail-btn'),
        );
        await tester.ensureVisible(openFullBtn);
        await tester.tap(openFullBtn);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.toleranceDetail,
        );
        expect(find.byType(ToleranceDetailView), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

  });
}
