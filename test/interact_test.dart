import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/charts/valence_effect_chart.dart';
import 'package:valence_app/ui/charts/valence_pk_chart.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';

void main() {
  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('interact $size', (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });
      List l(String f) {
        final path = f == 'journalDrugs.json'
            ? 'test/fixtures/journalDrugs.json'
            : 'assets/data/$f';
        final j = jsonDecode(File(path).readAsStringSync());
        return j is List ? j : j['drugs'] as List;
      }

      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: [...l('hrtDrugs.json'), ...l('journalDrugs.json')],
          loadBundledAssets: false,
        ),
      );
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pump(const Duration(milliseconds: 400));
      final wb = c.workbench;
      final loc = c.locale.locale;
      Future<void> step(String n, void Function() f) async {
        f();
        await t.pump(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 400));
        debugPrint('step: $n -> ${t.takeException()}');
      }

      if (size.width > 700) {
        for (final s in ActivitySection.values) {
          await step('section ${s.name}', () => wb.setActivitySection(s));
        }
        await step('addDose', () => wb.openAddDoseTab(locale: loc));
        await step('plan', () => wb.startNewPlan(loc));
        await step('lab', () => wb.openLabSheet(locale: loc));
        await step('credits', () => wb.openCreditsTab(loc));
        await step('help', () => wb.openHelpTab(loc));
        await step('curve', wb.openCurveTab);
      } else {
        for (final m in MobileTab.values) {
          await step('tab ${m.name}', () => wb.setMobileTab(m));
        }
        await step(
          'dock half',
          () => wb.setMobileDockDetent(VlDockDetent.half),
        );
        await step('drawer', () => wb.setMobileDrawerOpen(true));
        await step('plan sheet', () => wb.startNewPlan(loc));
        await step('credits sheet', () => wb.openCreditsTab(loc));
      }
      expect(tester(t), isNull);
    });
  }

  testWidgets(
    'same-tier desktop resize fires zero WorkbenchStore notifications',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });

      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pump(const Duration(milliseconds: 400));

      var wbNotifications = 0;
      c.workbench.addListener(() => wbNotifications++);

      for (final nextSize in [
        const Size(1360, 880),
        const Size(1280, 840),
        const Size(1220, 820),
      ]) {
        t.view.physicalSize = nextSize;
        await t.pump();
        await t.pump(const Duration(milliseconds: 30));
      }

      expect(wbNotifications, 0);
      expect(c.workbench.viewportTier, ViewportTier.desktop);
      expect(t.takeException(), isNull);

      t.view.physicalSize = const Size(900, 820);
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(c.workbench.viewportTier, ViewportTier.dual);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('desktop chart hover and sidebar collapse animate cleanly', (
    t,
  ) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(1440, 900);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});

    final hrt = jsonDecode(
      File('assets/data/hrtDrugs.json').readAsStringSync(),
    );
    final jr = jsonDecode(
      File('test/fixtures/journalDrugs.json').readAsStringSync(),
    );
    List<dynamic> list(dynamic j) => j is List ? j : (j['drugs'] as List);
    final c = ValenceAppController();
    await t.runAsync(
      () => c.init(
        presetDrugs: [...list(hrt), ...list(jr)],
        loadBundledAssets: false,
      ),
    );
    c.prefs.setShowJournalDrugs(true);

    final firstHrt = c.engine.allDrugs.firstWhere(
      (d) => d.source == DrugSource.hrt,
      orElse: () => c.engine.allDrugs.first,
    );
    final dxm = c.engine.allDrugs.firstWhere(
      (d) => d.name.toLowerCase().contains('dextromethorphan'),
      orElse: () => c.engine.allDrugs.last,
    );
    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    await t.runAsync(() async {
      await c.engine.addDose(
        DoseRecord(
          doseId: generateUuid(),
          drugId: firstHrt.drugId,
          doseAmount: 2.0,
          timestamp: nowH - 4.0,
          route: firstHrt.routes.first.route,
          inputUnit: 'mg',
        ),
      );
      await c.engine.addDose(
        DoseRecord(
          doseId: generateUuid(),
          drugId: dxm.drugId,
          doseAmount: 300.0,
          timestamp: nowH - 2.0,
          route: dxm.routes.first.route,
          inputUnit: 'mg',
        ),
      );
    });

    await t.pumpWidget(ValenceRootApp(controller: c));
    await t.pump(const Duration(milliseconds: 450));

    final pkFinder = find.byType(ValencePkChart);
    final effFinder = find.byType(ValenceEffectChart);
    expect(pkFinder, findsOneWidget);
    expect(effFinder, findsOneWidget);

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    for (final finder in [pkFinder, effFinder]) {
      final box = t.getRect(finder);
      await t.sendEventToBinding(
        pointer.hover(box.centerLeft + const Offset(24, 0)),
      );
      await t.pump(const Duration(milliseconds: 16));
      await t.sendEventToBinding(pointer.hover(box.center));
      await t.pump(const Duration(milliseconds: 16));
      await t.sendEventToBinding(
        pointer.hover(box.centerRight - const Offset(24, 0)),
      );
      await t.pump(const Duration(milliseconds: 16));
    }
    await t.sendEventToBinding(pointer.removePointer());
    await t.pump(const Duration(milliseconds: 16));

    c.workbench.toggleLeftPanel();
    await t.pump(const Duration(milliseconds: 80));
    await t.pump(const Duration(milliseconds: 400));
    c.workbench.toggleRightPanel();
    await t.pump(const Duration(milliseconds: 80));
    await t.pump(const Duration(milliseconds: 400));

    expect(t.takeException(), isNull);
  });

  testWidgets('mobile sheet closes smoothly through animation', (t) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
    });

    final hrt = jsonDecode(
      File('assets/data/hrtDrugs.json').readAsStringSync(),
    );
    final rx = jsonDecode(
      File('assets/data/journal/prescription_psychiatric.json')
          .readAsStringSync(),
    );
    final c = ValenceAppController();
    await t.runAsync(
      () => c.init(
        presetDrugs: [if (hrt is List) ...hrt, ...rx as List],
        loadBundledAssets: false,
      ),
    );
    await t.pumpWidget(ValenceRootApp(controller: c));
    await t.pump(const Duration(milliseconds: 400));

    c.workbench.openCreditsTab(c.locale.locale);
    await t.pump(const Duration(milliseconds: 400));
    expect(c.workbench.mobileSheet, isNotNull);

    c.workbench.closeMobileSheet();
    await t.pump(const Duration(milliseconds: 80));
    await t.pump(const Duration(milliseconds: 400));
    expect(c.workbench.mobileSheet, isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'mobile bottom dock stays behind keyboard, sheet raises height, and back/close dismiss keyboard properly',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });

      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      final firstDrug = c.engine.allDrugs.first;
      c.workbench.openAddDoseTab(
        presetDrugId: firstDrug.drugId,
        locale: c.locale.locale,
      );
      await t.pumpAndSettle();
      expect(c.workbench.mobileDockDetent, VlDockDetent.half);
      expect(find.byType(VlBottomDock), findsOneWidget);

      final dockRectBefore = t.getRect(find.byType(VlBottomDock));
      final sheetTitleBefore = t
          .getTopLeft(find.byKey(const ValueKey('vl-dock-sheet-header')))
          .dy;

      // Focus the dose amount input inside the dock sheet.
      await t.tap(find.byType(TextField).first);
      await t.pump();
      final doseFocus = FocusManager.instance.primaryFocus;
      expect(doseFocus, isNotNull);
      expect(doseFocus!.hasFocus, isTrue);

      // Simulate soft keyboard opening.
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();

      // 1. Bottom dock stays mounted at the real screen bottom (under keyboard).
      expect(find.byType(VlBottomDock), findsOneWidget);
      final dockRectAfter = t.getRect(find.byType(VlBottomDock));
      expect(dockRectAfter.bottom, closeTo(dockRectBefore.bottom, 0.5));

      // 2. Expanded dock sheet raises its height to preserve workspace.
      final sheetTitleAfter = t
          .getTopLeft(find.byKey(const ValueKey('vl-dock-sheet-header')))
          .dy;
      expect(sheetTitleAfter, lessThan(sheetTitleBefore - 80));

      // 3. First Back dismisses keyboard without collapsing the sheet.
      await t.binding.handlePopRoute();
      await t.pump();
      expect(doseFocus.hasFocus, isFalse);
      expect(c.workbench.mobileDockDetent, VlDockDetent.half);

      // Once IME closes, second Back collapses the dock sheet.
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      expect(find.byType(VlBottomDock), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(c.workbench.mobileDockDetent, VlDockDetent.docked);

      // 4. Collapsing dock sheet via button dismisses keyboard together.
      c.workbench.openAddDoseTab(
        presetDrugId: firstDrug.drugId,
        locale: c.locale.locale,
      );
      await t.pumpAndSettle();
      await t.tap(find.byType(TextField).first);
      await t.pump();
      final doseFocus2 = FocusManager.instance.primaryFocus;
      expect(doseFocus2?.hasFocus, isTrue);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();

      // Cycle half -> full -> collapse via icon button.
      await t.tap(find.byKey(const ValueKey('vl-dock-detent-btn')));
      await t.pumpAndSettle();
      expect(c.workbench.mobileDockDetent, VlDockDetent.full);
      expect(doseFocus2?.hasFocus, isTrue);

      await t.tap(find.byKey(const ValueKey('vl-dock-detent-btn')));
      await t.pumpAndSettle();
      expect(c.workbench.mobileDockDetent, VlDockDetent.docked);
      expect(doseFocus2?.hasFocus, isFalse);

      // 5. VlPushPage: Back closes keyboard first, back button dismisses keyboard + page.
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      c.workbench.openLabSheet(locale: c.locale.locale);
      await t.pumpAndSettle();
      expect(c.workbench.mobileSheet, isNotNull);

      final labField = find
          .descendant(
            of: find.byType(VlPushPage),
            matching: find.byType(TextField),
          )
          .first;
      await t.tap(labField);
      await t.pump();
      final labFocus = FocusManager.instance.primaryFocus;
      expect(labFocus?.hasFocus, isTrue);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();

      await t.binding.handlePopRoute();
      await t.pump();
      expect(labFocus?.hasFocus, isFalse);
      expect(c.workbench.mobileSheet, isNotNull);

      // Re-focus and tap the VlPushPage back button.
      await t.tap(labField);
      await t.pump();
      expect(labFocus?.hasFocus, isTrue);
      final backBtn = find.descendant(
        of: find.byType(VlPushPage),
        matching: find.byKey(const ValueKey('vl-push-page-back-btn')),
      );
      await t.tap(backBtn);
      await t.pumpAndSettle();
      expect(labFocus?.hasFocus, isFalse);
      expect(c.workbench.mobileSheet, isNull);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('mobile HelpView VlSelect dropdowns open and select cleanly', (
    t,
  ) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
    });

    final hrt = jsonDecode(
      File('assets/data/hrtDrugs.json').readAsStringSync(),
    );
    final rx = jsonDecode(
      File('assets/data/journal/prescription_psychiatric.json')
          .readAsStringSync(),
    );
    final c = ValenceAppController();
    await t.runAsync(
      () => c.init(
        presetDrugs: [if (hrt is List) ...hrt, ...rx as List],
        loadBundledAssets: false,
      ),
    );
    c.locale.setLocale(VlLocalePreference.zhCN);
    await t.pumpWidget(ValenceRootApp(controller: c));
    await t.pump(const Duration(milliseconds: 400));

    c.workbench.setMobileTab(MobileTab.calibration);
    await t.pumpAndSettle();

    // When Journal mode is OFF, journal-only classes are hidden from HelpView.
    expect(find.textContaining('右美沙芬'), findsNothing);
    expect(find.textContaining('阿片类'), findsNothing);

    // Non-journal classes remain selectable when Journal mode is OFF.
    await t.tap(find.textContaining('HRT').first);
    await t.pumpAndSettle();
    expect(find.textContaining('HRT').first, findsOneWidget);

    // Once Journal mode is ON, journal-only classes appear cleanly.
    c.prefs.setShowJournalDrugs(true);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(4, 4));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('HRT').first);
    await t.pumpAndSettle();
    await t.ensureVisible(find.textContaining('SSRI').first);
    await t.tap(find.textContaining('SSRI').first);
    await t.pumpAndSettle();
    expect(find.textContaining('SSRI'), findsWidgets);

    // Open the Interactions Lookup Sheet from inside the checker card.
    final browseBtn = find.textContaining('查看全部相互作用风险');
    expect(browseBtn, findsOneWidget);
    await t.ensureVisible(browseBtn);
    await t.tap(browseBtn);
    await t.pumpAndSettle();

    // Search by a specific drug name -> matches its ddi_class interaction cards.
    final searchField = find.byType(EditableText).last;
    await t.enterText(searchField, '雌二醇');
    await t.pumpAndSettle();

    // Tap the first interaction card to expand its accordion example drugs.
    final cardFinder = find.textContaining('HRT').last;
    await t.tap(cardFinder);
    await t.pumpAndSettle();
    expect(find.textContaining('包含药物'), findsWidgets);

    expect(t.takeException(), isNull);
  });

  testWidgets(
    'SettingsPanel theme/accent taps and desktop sash drag work cleanly',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });

      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      c.locale.setLocale(VlLocalePreference.zhCN);
      c.theme.setThemePreference(VlThemePreference.light);
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pump(const Duration(milliseconds: 400));

      c.workbench.setActivitySection(ActivitySection.settings);
      await t.pumpAndSettle();

      await t.tap(find.text('暗色'));
      await t.pump();
      await t.pumpAndSettle();
      expect(c.theme.resolvedTheme, VlResolvedTheme.dark);

      await t.tap(find.text('亮色'));
      await t.pump();
      await t.pumpAndSettle();
      expect(c.theme.resolvedTheme, VlResolvedTheme.light);

      await t.tap(find.text('对调'));
      await t.pump();
      await t.pumpAndSettle();
      expect(c.theme.accentScheme, VlAccentScheme.swapped);

      final startW = c.workbench.leftWidth;
      final sashX = 50.0 + startW + 5.0;
      await t.dragFrom(Offset(sashX, 450), const Offset(60, 0));
      await t.pumpAndSettle();
      // The layout persistence debounce is a Timer, not a frame-driven
      // animation, so pump past it before the invariant check.
      await t.pump(const Duration(milliseconds: 300));
      expect(c.workbench.leftWidth, greaterThan(startW));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile floating dock and fixed dock both lift above safeBottom while lists clear dock height',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      t.view.padding = const FakeViewPadding(bottom: 24);
      t.view.viewPadding = const FakeViewPadding(bottom: 24);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });

      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // Floating dock: total bottomOffset = max(12, 24) = 24; VlBottomDock bottom = 844 - 24 - 7 = 813.
      final dockRectDocked = t.getRect(find.byType(VlBottomDock));
      expect(dockRectDocked.bottom, closeTo(813.0, 1.0));

      // CurveWorkspace scroll area bottom padding must clear the floating dock top.
      final curveScrollFinder = find.ancestor(
        of: find.byType(CurveWorkspace),
        matching: find.byType(VlScrollArea),
      );
      final curveScroll24 = t.widget<VlScrollArea>(curveScrollFinder);
      final bottomPad24 = (curveScroll24.padding as EdgeInsets).bottom;
      final dockHeaderTop = t
          .getTopLeft(find.byKey(const ValueKey('vl-dock-sheet-header')))
          .dy;
      expect(bottomPad24, greaterThan(844.0 - dockHeaderTop));

      // Expanded dock keeps its reserved slot on the gesture safe area while fading out.
      c.workbench.setMobileDockDetent(VlDockDetent.half);
      await t.pumpAndSettle();
      final dockOpacity = t.widget<Opacity>(
        find
            .ancestor(
              of: find.byType(VlBottomDock),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(dockOpacity.opacity, equals(0.0));
      final dockPadFinder = find
          .ancestor(
            of: find.byType(VlBottomDock),
            matching: find.byType(Padding),
          )
          .first;
      expect(t.getRect(dockPadFinder).bottom, closeTo(844.0 - 24.0, 1.0));

      // Three-button navigation has a tall opaque inset: keep equal fixed margins.
      t.view.padding = const FakeViewPadding(bottom: 48);
      t.view.viewPadding = const FakeViewPadding(bottom: 48);
      await t.pumpAndSettle();
      expect(t.getRect(dockPadFinder).bottom, closeTo(844.0 - 48.0, 1.0));

      // Windows / desktop has no bottom safe area: keep the same fixed margin.
      t.view.padding = const FakeViewPadding();
      t.view.viewPadding = const FakeViewPadding();
      await t.pumpAndSettle();
      expect(t.getRect(dockPadFinder).bottom, closeTo(844.0, 1.0));

      t.view.padding = const FakeViewPadding(bottom: 24);
      t.view.viewPadding = const FakeViewPadding(bottom: 24);
      await t.pumpAndSettle();

      // Under tall 3-button Android nav (48dp > 36dp), floating dock and list clearance both lift.
      c.workbench.setMobileDockDetent(VlDockDetent.docked);
      t.view.padding = const FakeViewPadding(bottom: 48);
      t.view.viewPadding = const FakeViewPadding(bottom: 48);
      await t.pumpAndSettle();
      final dockRect3Btn = t.getRect(find.byType(VlBottomDock));
      expect(dockRect3Btn.bottom, closeTo(844.0 - 12.0 - 48.0 - 7.0, 1.0));
      final curveScroll48 = t.widget<VlScrollArea>(curveScrollFinder);
      final bottomPad48 = (curveScroll48.padding as EdgeInsets).bottom;
      final dockHeaderTop48 = t
          .getTopLeft(find.byKey(const ValueKey('vl-dock-sheet-header')))
          .dy;
      expect(bottomPad48, greaterThan(844.0 - dockHeaderTop48));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile Settings opens as level-2 VlPushPage and opens Credits as level-3 VlPushPage',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });
      final c = await t.runAsync(() async {
        final ctrl = ValenceAppController();
        await ctrl.init();
        return ctrl;
      });
      addTearDown(c!.dispose);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // Open mobile drawer and verify Settings opens a level-2 VlPushPage.
      c.workbench.setMobileDrawerOpen(true);
      await t.pumpAndSettle();
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();

      expect(c.workbench.mobileSheetStack.length, 1);
      expect(c.workbench.mobileSheet?.kind, MobileSheetKind.settings);
      expect(find.byType(VlPushPage), findsOneWidget);

      // Scroll to the Detailed Open-Source Credits button inside Settings and tap it.
      final creditsBtn = find.byKey(const ValueKey('settings-open-credits-btn'));
      await t.ensureVisible(creditsBtn);
      await t.pumpAndSettle();
      await t.tap(creditsBtn);
      await t.pumpAndSettle();

      // Now Level 3 (Credits) is stacked above Level 2 (Settings).
      expect(c.workbench.mobileSheetStack.length, 2);
      expect(c.workbench.mobileSheet?.kind, MobileSheetKind.credits);
      expect(find.byType(VlPushPage), findsNWidgets(2));

      // Pop Level 3 via back button -> returns to Settings (Level 2).
      await t.tap(find.byKey(const ValueKey('vl-push-page-back-btn')).last);
      await t.pumpAndSettle();
      expect(c.workbench.mobileSheetStack.length, 1);
      expect(c.workbench.mobileSheet?.kind, MobileSheetKind.settings);
      expect(find.byType(VlPushPage), findsOneWidget);

      // Pop Level 2 via back button -> stack is empty.
      await t.tap(find.byKey(const ValueKey('vl-push-page-back-btn')).last);
      await t.pumpAndSettle();
      expect(c.workbench.mobileSheetStack, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Windows mouse side-button (kBackMouseButton) reuses back logic across push pages, dock sheet, drawer, and desktop tabs',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });
      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      addTearDown(c.dispose);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      Future<void> clickMouseBack(int id) async {
        final p = TestPointer(id, PointerDeviceKind.mouse, null, kBackMouseButton);
        await t.sendEventToBinding(p.down(const Offset(180, 220)));
        await t.sendEventToBinding(p.up());
        await t.pump(const Duration(milliseconds: 100));
        await t.pumpAndSettle();
      }

      // 1. Mobile: Level-3 -> Level-2 -> Home push pages
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();
      c.workbench.openCreditsTab(c.locale.locale);
      await t.pumpAndSettle();
      expect(c.workbench.mobileSheetStack.length, 2);

      await clickMouseBack(90);
      expect(c.workbench.mobileSheetStack.length, 1);
      expect(c.workbench.mobileSheet?.kind, MobileSheetKind.settings);

      await clickMouseBack(91);
      expect(c.workbench.mobileSheetStack, isEmpty);

      // 2. Mobile: Expanded dock sheet collapses to docked
      c.workbench.setMobileDockDetent(VlDockDetent.half);
      await t.pumpAndSettle();
      await clickMouseBack(92);
      expect(c.workbench.mobileDockDetent, VlDockDetent.docked);

      // 3. Mobile: Open drawer closes
      c.workbench.setMobileDrawerOpen(true);
      await t.pumpAndSettle();
      await clickMouseBack(93);
      expect(c.workbench.mobileDrawerOpen, isFalse);

      // 4. Desktop: Back closes non-curve tab and returns to previous state
      t.view.physicalSize = const Size(1280, 860);
      await t.pumpAndSettle();
      c.workbench.openCreditsTab(c.locale.locale);
      await t.pumpAndSettle();
      expect(c.workbench.activeTab.kind, WorkspaceTabKind.credits);

      await clickMouseBack(94);
      expect(c.workbench.activeTab.id, 'curve');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile Home and VlPushPage share unified constant-bg top bar, scroll-only divider, and overscroll-at-top title expansion',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
      });
      final hrt = jsonDecode(
        File('assets/data/hrtDrugs.json').readAsStringSync(),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      c.locale.setLocale(VlLocalePreference.zhCN);
      addTearDown(c.dispose);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // 1. Mobile Home header: starts collapsed, divider hidden (opacity 0.0)
      final homeBarFinder = find.byType(VlCollapsibleMobileBar).first;
      expect(homeBarFinder, findsOneWidget);
      final collapsedH = t.getSize(homeBarFinder).height;
      AnimatedOpacity homeDivider() => t.widget<AnimatedOpacity>(
        find
            .descendant(
              of: homeBarFinder,
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(homeDivider().opacity, equals(0.0));

      final titleFinder = find
          .descendant(of: homeBarFinder, matching: find.byType(Text))
          .first;
      final collapsedTitlePos = t.getTopLeft(titleFinder);

      // Scroll up via mouse wheel while at top -> expands into two-row header
      final wheelPointer = TestPointer(98, PointerDeviceKind.mouse);
      await t.sendEventToBinding(wheelPointer.hover(const Offset(195, 360)));
      await t.sendEventToBinding(wheelPointer.scroll(const Offset(0, -48)));
      await t.pumpAndSettle();

      final expandedH = t.getSize(homeBarFinder).height;
      expect(expandedH, greaterThan(collapsedH + 70.0));
      final expandedTitlePos = t.getTopLeft(titleFinder);
      expect(expandedTitlePos.dy, greaterThan(collapsedTitlePos.dy + 35.0));
      expect(expandedTitlePos.dx, lessThan(collapsedTitlePos.dx - 16.0));
      expect(homeDivider().opacity, equals(0.0));

      // Scroll down via mouse wheel -> collapses back to single-row height
      await t.sendEventToBinding(wheelPointer.scroll(const Offset(0, 48)));
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));

      // 2. Open VlPushPage (Settings) -> same unified bar, divider hidden at top,
      //    appears when scrolled down, and expands on top overscroll without resizing ScrollView viewport
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();

      final pushBarFinder = find.descendant(
        of: find.byType(VlPushPage),
        matching: find.byType(VlCollapsibleMobileBar),
      );
      expect(pushBarFinder, findsOneWidget);
      final pushCollapsedH = t.getSize(pushBarFinder).height;
      final pushScrollFinder = find
          .descendant(
            of: find.byType(VlPushPage),
            matching: find.byType(VlScrollArea),
          )
          .first;
      final viewportHBefore = t.getSize(pushScrollFinder).height;
      AnimatedOpacity pushDivider() => t.widget<AnimatedOpacity>(
        find
            .descendant(
              of: pushBarFinder,
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(pushDivider().opacity, equals(0.0));

      // Pull down at top on Settings push page -> expands header cleanly while ScrollView viewport height stays invariant
      await t.drag(find.byType(VlPushPage), const Offset(0, 90));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, greaterThan(pushCollapsedH + 70.0));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushDivider().opacity, equals(0.0));

      // First quick swipe up while expanded -> ONLY collapses header; scroll stays pinned at top (zero double-scroll)
      await t.drag(find.byType(VlPushPage), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushDivider().opacity, equals(0.0));

      // Immediately pulling down again at top -> re-expands cleanly every time
      await t.drag(find.byType(VlPushPage), const Offset(0, 90));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, greaterThan(pushCollapsedH + 70.0));
      expect(pushDivider().opacity, equals(0.0));

      // Collapse once more, then scroll down into Settings -> reveals hairline divider
      await t.drag(find.byType(VlPushPage), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      await t.drag(find.byType(VlPushPage), const Offset(0, -220));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushDivider().opacity, equals(1.0));
      expect(t.takeException(), isNull);
    },
  );
}

Object? tester(WidgetTester t) => t.takeException();
