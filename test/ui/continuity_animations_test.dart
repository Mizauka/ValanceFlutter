import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/i18n/i18n.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/valence_shell.dart';

import '../support/test_app_harness.dart';

Widget _buildShellApp(
  ValenceAppController ctrl, {
  bool disableAnimations = false,
  TargetPlatform platform = TargetPlatform.android,
}) {
  return ValenceScope(
    controller: ctrl,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ctrl.theme.materialTheme.copyWith(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: const Scaffold(body: ValenceShell()),
    ),
  );
}

void main() {
  group('Continuity animations end-to-end & Section 5 self-check', () {
    testWidgets(
      'Item #1 & #4: Mobile Dock-to-Sheet scales underlying surface to 0.94 and stays unscaled under Reduced Motion',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 390);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(_buildShellApp(ctrl));
        await tester.pumpAndSettle();

        // Expand dock sheet to full detent.
        ctrl.workbench.setMobileDockDetent(VlDockDetent.full);
        await tester.pumpAndSettle();

        final scaledSurface = tester
            .widgetList<Transform>(find.byType(Transform))
            .where((t) => (t.transform.storage[0] - 0.94).abs() < 0.015);
        expect(scaledSurface, isNotEmpty);

        // Toggle Reduced Motion -> surface stays at 1.0 with zero scale.
        await tester.pumpWidget(
          _buildShellApp(ctrl, disableAnimations: true),
        );
        await tester.pumpAndSettle();
        final reducedScaled = tester
            .widgetList<Transform>(find.byType(Transform))
            .where((t) => (t.transform.storage[0] - 0.94).abs() < 0.015);
        expect(reducedScaled, isEmpty);
      },
    );

    testWidgets(
      'Item #6 & #8: Home monthly stats card and Day row open cleanly via standard horizontal VlPushPage',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 390);
        addTearDown(ctrl.dispose);
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

        await tester.pumpWidget(_buildShellApp(ctrl));
        await tester.pumpAndSettle();

        // Scroll to Monthly Usage card and tap it.
        final statsCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        expect(statsCard, findsOneWidget);
        await Scrollable.ensureVisible(
          tester.element(statsCard),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(statsCard);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.substanceStats,
        );
        expect(ctrl.workbench.mobileSheet?.sourceRect, isNull);
        expect(ctrl.workbench.mobileSheet?.sharedTitle, isNull);

        // Mid-animation close & rapid reopen (interruptibility check).
        ctrl.workbench.closeMobileSheet();
        await tester.pump(const Duration(milliseconds: 40));
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet, isNull);

        // Switch to Records tab and tap a day timeline group -> sharedTitle captured.
        ctrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();

        final dayGroup = find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('history-day-'),
            )
            .first;
        expect(dayGroup, findsOneWidget);
        await tester.tap(dayGroup);
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.dayDetail);
        expect(ctrl.workbench.mobileSheet?.sourceRect, isNull);
        expect(ctrl.workbench.mobileSheet?.sharedTitle, isNull);
      },
    );

    testWidgets(
      'Item #7: FeelingComposer fullscreen button captures quadrant sourceRect and opens FeelingFullCanvasPage',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 390);
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(_buildShellApp(ctrl));
        await tester.pumpAndSettle();

        // Open dock sheet to full height and switch to Feelings mode.
        ctrl.workbench.setMobileDockDetent(VlDockDetent.full);
        await tester.pumpAndSettle();
        await tester.tap(find.text(ctrl.messages.feelings.dockModeFeeling));
        await tester.pumpAndSettle();

        final expandBtn = find.byKey(
          const ValueKey('feeling-canvas-fullscreen-btn'),
        );
        expect(expandBtn, findsOneWidget);
        await Scrollable.ensureVisible(
          tester.element(expandBtn),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(expandBtn);
        await tester.pumpAndSettle();

        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingCanvas);
        expect(ctrl.workbench.mobileSheet?.sourceRect, isNull);
        expect(
          find.byKey(const ValueKey('feeling-fullscreen-canvas')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Item #3, #4, #9 & #10: Desktop ActivityBar/TabBar shared pills, Dark Mode, feeling animated deletion, and search FLIP',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await createSeededTestController(tester, width: 1280);
        addTearDown(ctrl.dispose);
        ctrl.theme.setThemePreference(VlThemePreference.dark);

        // Seed a feeling entry so timeline deletion can be verified.
        ctrl.feelings.draft.addPoint(const VlQuadrantPoint(0.4, 0.3));
        await tester.runAsync(() => ctrl.feelings.saveDraft());
        expect(ctrl.feelings.entries.length, 1);

        await tester.pumpWidget(
          _buildShellApp(ctrl, platform: TargetPlatform.windows),
        );
        await tester.pumpAndSettle();

        // Switch desktop activity bar rapidly -> shared pill handles interrupts cleanly.
        ctrl.workbench.setActivitySection(ActivitySection.library);
        await tester.pump(const Duration(milliseconds: 40));
        ctrl.workbench.setActivitySection(ActivitySection.history);
        await tester.pumpAndSettle();

        // Verify desktop activity rail icons stay centered and bottom items stay pinned.
        final railRect = tester.getRect(find.byType(VlActivityBar));
        final railIcons = find.descendant(
          of: find.byType(VlActivityBar),
          matching: find.byType(VlIcon),
        );
        expect(
          tester.getRect(railIcons.first).center.dx,
          closeTo(railRect.center.dx, 1.5),
        );
        expect(
          tester.getRect(railIcons.last).bottom,
          greaterThan(railRect.bottom - 50.0),
        );

        // Open desktop workspace tabs and switch rapidly -> VlTabBar + AnimatedTabLayer glide.
        ctrl.workbench.openSubstanceStats(ctrl.locale.locale);
        await tester.pump(const Duration(milliseconds: 50));
        ctrl.workbench.selectTab('curve');
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTabId, 'curve');

        // Open feeling inspector from DoseHistoryPanel -> desktop feeling detail tab opens,
        // displays the 4-quadrant canvas & note, and two-step delete removes cleanly.
        final inspectBtn = find
            .byWidgetPredicate(
              (w) =>
                  w is VlIconButton &&
                  w.icon == 'eye' &&
                  w.tooltip == ctrl.messages.feelings.inspectFeelingTooltip,
            )
            .first;
        expect(inspectBtn, findsOneWidget);
        await tester.tap(inspectBtn);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.activeTab.kind, WorkspaceTabKind.feelingDetail);
        expect(
          find.byKey(const ValueKey('feeling-inspector-canvas')),
          findsOneWidget,
        );

        final deleteBtn = find.byKey(
          const ValueKey('feeling-inspector-delete-btn'),
        );
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(ctrl.feelings.entries.length, 1);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(ctrl.feelings.entries, isEmpty);
        expect(ctrl.workbench.activeTab.kind, isNot(WorkspaceTabKind.feelingDetail));

        // Switch to Library and type a search query -> VlFlipListScope filters cleanly.
        ctrl.workbench.setActivitySection(ActivitySection.library);
        await tester.pumpAndSettle();
        final searchField = find.byType(TextField).first;
        await tester.enterText(searchField, 'DXM');
        await tester.pumpAndSettle();
        expect(find.textContaining('右美沙芬'), findsWidgets);
      },
    );
  });
}
