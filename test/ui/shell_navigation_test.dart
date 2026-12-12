import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/i18n/i18n.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';

import '../support/drug_data_test_loader.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/charts/valence_effect_chart.dart';
import 'package:valence_app/ui/charts/valence_pk_chart.dart';
import 'package:valence_app/ui/panels/drug_library_panel.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';
import 'package:valence_app/ui/views/timeline/mobile_vertical_timeline_home.dart';

void main() {
  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('interact $size', (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });
      List l(String f) {
        if (f == 'journalDrugs.json') {
          final j = jsonDecode(
            File('test/fixtures/journalDrugs.json').readAsStringSync(),
          );
          return j is List ? j : j['drugs'] as List;
        }
        return loadDrugDataListSync(
          '${ValenceDrugAssets.packagePrefix}assets/data/$f',
        );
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
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });

      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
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
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({
        'disclaimerAccepted': true,
        'onboardingCompletedVersion': 1,
      }),
    });

    final hrt = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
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
      'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
    });

    final hrt = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
    );
    final rx = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.journalPrescription),
    );
    final c = ValenceAppController();
    await t.runAsync(
      () => c.init(
        presetDrugs: [if (hrt is List) ...hrt, ...rx as List],
        ddiConfigJson: loadBundledDdiConfigJsonSync(),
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


  testWidgets('mobile sidebar DDI page VlSelect dropdowns and search work cleanly', (
    t,
  ) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
    });

    final hrt = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
    );
    final rx = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.journalPrescription),
    );
    final c = ValenceAppController();
    await t.runAsync(
      () => c.init(
        presetDrugs: [if (hrt is List) ...hrt, ...rx as List],
        ddiConfigJson: loadBundledDdiConfigJsonSync(),
        loadBundledAssets: false,
      ),
    );
    c.locale.setLocale(VlLocalePreference.zhCN);
    await t.pumpWidget(ValenceRootApp(controller: c));
    await t.pump(const Duration(milliseconds: 400));

    // Insights tab no longer embeds the manual DDI lookup button.
    c.workbench.setMobileTab(MobileTab.calibration);
    await t.pumpAndSettle();
    expect(find.textContaining('查看全部相互作用风险'), findsNothing);

    // Open the Tools page inside the mobile left sidebar drawer, then tap the
    // Interactions card to open the DDI Lookup VlPushPage.
    c.workbench.setMobileDrawerOpen(true);
    c.workbench.setMobileDrawerSection(MobileDrawerSection.tools);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('tool-card-interactions')));
    await t.pumpAndSettle();
    expect(c.workbench.mobileSheet?.kind, MobileSheetKind.interactions);

    // When Journal mode is OFF, journal-only classes are hidden.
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
    await t.ensureVisible(find.textContaining('SSRI').last);
    await t.tap(find.textContaining('SSRI').last);
    await t.pumpAndSettle();
    expect(find.textContaining('SSRI'), findsWidgets);

    // Search by a specific drug name -> matches its ddi_class interaction cards.
    final searchInput = find.byKey(const ValueKey('ddi-lookup-search-input'));
    expect(searchInput, findsOneWidget);
    await t.enterText(
      find.descendant(of: searchInput, matching: find.byType(EditableText)),
      '雌二醇',
    );
    await t.pumpAndSettle();

    // Tap the first interaction card to expand its accordion example drugs & provenance.
    final cardFinder = find.textContaining('HRT').last;
    await t.ensureVisible(cardFinder);
    await t.tap(cardFinder);
    await t.pumpAndSettle();
    expect(find.textContaining('包含药物'), findsWidgets);
    expect(find.textContaining('最后复核：2026-12'), findsWidgets);

    // Closing the pushed DDI page returns directly to the open Tools sidebar.
    await t.tap(find.byKey(const ValueKey('vl-push-page-back-btn')));
    await t.pumpAndSettle();
    expect(c.workbench.mobileSheet, isNull);
    expect(c.workbench.mobileDrawerOpen, isTrue);
    expect(c.workbench.mobileDrawerSection, MobileDrawerSection.tools);

    expect(t.takeException(), isNull);
  });

  testWidgets(
    'SettingsPanel theme/accent taps and desktop sash drag work cleanly',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });

      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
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
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });

      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
      );
      final c = ValenceAppController();
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      c.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);
      c.prefs.setMobileDockStyle(MobileDockStylePreference.floating);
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

      // Auto mode on zero/missing device corner radius defaults to flush
      // edge-to-edge non-floating dock & sheet, and Settings switches live.
      expect(
        MobileDockStylePreference.auto.resolve(deviceCornerRadius: 0.0),
        VlDockStyle.flush,
      );
      expect(
        MobileDockStylePreference.auto.resolve(deviceCornerRadius: 42.0),
        VlDockStyle.floating,
      );
      c.prefs.setMobileDockStyle(MobileDockStylePreference.auto);
      t.view.padding = FakeViewPadding.zero;
      t.view.viewPadding = FakeViewPadding.zero;
      await t.pumpAndSettle();
      final flushDockRect = t.getRect(find.byType(VlBottomDock));
      expect(flushDockRect.left, closeTo(0.0, 0.5));
      expect(flushDockRect.right, closeTo(390.0, 0.5));
      expect(flushDockRect.bottom, closeTo(844.0, 0.5));
      expect(
        find.byKey(const ValueKey('vl-bottom-dock-flush-accent-bar')),
        findsOneWidget,
      );

      // Open Settings push page -> verify back button is circular and
      // switching dock style in Settings updates the live bottom dock.
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();
      final backBtn = t.widget<VlTitleToggleButton>(
        find.byKey(const ValueKey('vl-push-page-back-btn')),
      );
      expect(backBtn.circular, isTrue);

      final dockStyleSeg = find.byKey(
        const ValueKey('settings-mobile-dock-style-seg'),
      );
      await t.ensureVisible(dockStyleSeg);
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: dockStyleSeg,
          matching: find.text(c.messages.timelineHome.mobileDockStyleFloating),
        ),
      );
      await t.pumpAndSettle();
      expect(c.prefs.mobileDockStyle, MobileDockStylePreference.floating);
      c.workbench.closeMobileSheet();
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('vl-bottom-dock-flush-accent-bar')),
        findsNothing,
      );
      expect(t.getRect(find.byType(VlBottomDock)).left, greaterThan(10.0));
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
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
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
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });
      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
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
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 90)),
        );
        final p = TestPointer(id, PointerDeviceKind.mouse, null, kBackMouseButton);
        await t.sendEventToBinding(p.down(const Offset(180, 220)));
        await t.sendEventToBinding(p.up());
        await t.pump(const Duration(milliseconds: 100));
        await t.pumpAndSettle();
      }

      // 1. Mobile: Level-3 -> Level-2 -> Home push pages.
      //    Hold the mouse side button for 150ms, release, AND simulate a
      //    trailing WM_APPCOMMAND ('onSystemBack') on release: back must fire
      //    strictly ONCE (never once on down + once on up).
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();
      c.workbench.openCreditsTab(c.locale.locale);
      await t.pumpAndSettle();
      expect(c.workbench.mobileSheetStack.length, 2);

      final holdPtr = TestPointer(
        90,
        PointerDeviceKind.mouse,
        null,
        kBackMouseButton,
      );
      await t.sendEventToBinding(holdPtr.down(const Offset(180, 220)));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await t.pump(const Duration(milliseconds: 50));
      await t.sendEventToBinding(holdPtr.up());
      await t.runAsync(() async {
        await TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .handlePlatformMessage(
              'valence/window',
              const StandardMethodCodec().encodeMethodCall(
                const MethodCall('onSystemBack'),
              ),
              (_) {},
            );
      });
      await t.pump(const Duration(milliseconds: 100));
      await t.pumpAndSettle();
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
    'mobile bottom dock tab switches preserve ScrollController identity, scroll offsets mid-slide and after returning, and top bar divider state',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 620);
      addTearDown(t.view.reset);

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });
      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
      );
      final c = ValenceAppController();
      await t.runAsync(() async {
        await c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        );
        final first = c.engine.allDrugs.first;
        for (var i = 0; i < 6; i++) {
          await c.engine.addDose(
            DoseRecord(
              doseId: 'tab$i',
              drugId: first.drugId,
              doseAmount: 4.0,
              timestamp: dateTimeToEpochHours(
                DateTime.now().subtract(Duration(hours: i * 12)),
              ),
              route: first.routes.first.route,
              inputUnit: 'mg',
            ),
          );
        }
      });
      addTearDown(c.dispose);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      ScrollController curveScrollCtrl() => t
          .widget<SingleChildScrollView>(
            find
                .descendant(
                  of: find.byKey(
                    ValueKey('snap-page-${MobileTab.curve.name}'),
                    skipOffstage: false,
                  ),
                  matching: find.byType(
                    SingleChildScrollView,
                    skipOffstage: false,
                  ),
                  skipOffstage: false,
                )
                .first,
          )
          .controller!;

      final curveScBefore = curveScrollCtrl();
      final maxCurve = curveScBefore.position.maxScrollExtent;
      final curveTarget = maxCurve > 900.0
          ? (curveScBefore.offset + 120.0).clamp(420.0, maxCurve - 420.0)
          : maxCurve.clamp(30.0, 140.0);
      curveScBefore.jumpTo(curveTarget);
      await t.pumpAndSettle();
      expect(curveScBefore.offset, closeTo(curveTarget, 0.5));

      // Switch bottom tab from Curve -> Insights (calibration):
      // mid-transition frames MUST NOT reset or unmount Curve's ScrollController!
      c.workbench.setMobileTab(MobileTab.calibration);
      await t.pump(const Duration(milliseconds: 16));
      expect(identical(curveScrollCtrl(), curveScBefore), isTrue);
      expect(curveScBefore.offset, closeTo(curveTarget, 0.5));

      await t.pump(const Duration(milliseconds: 64));
      expect(identical(curveScrollCtrl(), curveScBefore), isTrue);
      expect(curveScBefore.offset, closeTo(curveTarget, 0.5));

      await t.pumpAndSettle();
      expect(identical(curveScrollCtrl(), curveScBefore), isTrue);
      expect(curveScBefore.offset, closeTo(curveTarget, 0.5));

      // Scroll Insights tab independently
      ScrollController insightsScrollCtrl() => t
          .widget<SingleChildScrollView>(
            find
                .descendant(
                  of: find.byKey(
                    ValueKey('snap-page-${MobileTab.calibration.name}'),
                    skipOffstage: false,
                  ),
                  matching: find.byType(
                    SingleChildScrollView,
                    skipOffstage: false,
                  ),
                  skipOffstage: false,
                )
                .first,
          )
          .controller!;
      final insightsScBefore = insightsScrollCtrl();
      final insightsTarget = insightsScBefore.position.maxScrollExtent.clamp(
        30.0,
        90.0,
      );
      insightsScBefore.jumpTo(insightsTarget);
      await t.pumpAndSettle();
      expect(insightsScBefore.offset, closeTo(insightsTarget, 0.5));

      // Switch back to Curve: exact offset & ScrollController preserved,
      // and top-bar hairline divider restored because Curve is scrolled!
      c.workbench.setMobileTab(MobileTab.curve);
      await t.pumpAndSettle();
      expect(identical(curveScrollCtrl(), curveScBefore), isTrue);
      expect(curveScBefore.offset, closeTo(curveTarget, 0.5));
      expect(identical(insightsScrollCtrl(), insightsScBefore), isTrue);
      expect(insightsScBefore.offset, closeTo(insightsTarget, 0.5));

      final homeBar = t.widget<VlCollapsibleMobileBar>(
        find.byType(VlCollapsibleMobileBar).first,
      );
      expect(homeBar.controller!.scrolled, isTrue);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'flush dock removes vertical timeline bottom gap and expanded floating sheet header icons align with 16px body content',
    (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(390, 844);
      t.view.padding = const FakeViewPadding(bottom: 24);
      t.view.viewPadding = const FakeViewPadding(bottom: 24);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
          'mobileDockStyle': 'flush',
          'mobileHomeStyle': 'timeline',
        }),
      });

      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
      );
      final c = ValenceAppController();
      addTearDown(c.dispose);
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // 1. In flush mode, vertical timeline dockBottomPad equals the exact
      //    docked flush sheet height (zero extra gap above the flush bar).
      final tlWidget = t.widget<MobileVerticalTimelineHome>(
        find.byType(MobileVerticalTimelineHome),
      );
      final flushHeaderTop = t
          .getRect(find.byKey(const ValueKey('vl-dock-sheet-header')))
          .top;
      expect(tlWidget.dockBottomPad, closeTo(844.0 - flushHeaderTop, 1.5));

      // 2. Switch to floating mode and expand the dock sheet: left/right header
      //    icons align flush at 16px with the DockEntrySheetContent edges.
      c.prefs.setMobileDockStyle(MobileDockStylePreference.floating);
      c.workbench.setMobileDockDetent(VlDockDetent.half);
      await t.pumpAndSettle();

      final modeSwitcherRect = t.getRect(
        find.byKey(const ValueKey('dock-mode-switcher')),
      );
      final detentBtnRect = t.getRect(
        find.byKey(const ValueKey('vl-dock-detent-btn')),
      );
      expect(detentBtnRect.right, closeTo(modeSwitcherRect.right, 0.5));
      expect(modeSwitcherRect.left, closeTo(16.0, 0.5));
      // Expanded floating sheet top corner radius is strictly concentric with
      // the circular header buttons (`16 + buttonSize / 2 == 36px`), independent
      // of deviceCornerRadius (0px on test host).
      final sheetClip = t.widget<ClipRRect>(
        find
            .descendant(
              of: find.byType(VlDockSheet),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      final sheetRadius = sheetClip.borderRadius as BorderRadius;
      expect(
        sheetRadius.topLeft.x,
        closeTo(16.0 + detentBtnRect.width / 2.0, 0.5),
      );
      expect(
        sheetRadius.topRight.x,
        closeTo(16.0 + detentBtnRect.width / 2.0, 0.5),
      );

      // 3. Close dock sheet, open mobile drawer (Drug Library), and tap the
      //    pill search input with a realistic multi-frame touch press: soft
      //    keyboard must open on first tap and stay visible after elastic rebound.
      c.workbench.setMobileDockDetent(VlDockDetent.docked);
      await t.pumpAndSettle();
      c.workbench.setMobileDrawerOpen(true);
      await t.pumpAndSettle();

      final drawerSearch = find.descendant(
        of: find.byType(DrugLibraryPanel),
        matching: find.byType(VlInput),
      );
      expect(drawerSearch, findsOneWidget);
      final searchTap = await t.startGesture(t.getCenter(drawerSearch));
      await t.pump(const Duration(milliseconds: 64));
      await searchTap.up();
      await t.pump(const Duration(milliseconds: 16));
      expect(t.testTextInput.isVisible, isTrue);
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Windows three window-control buttons extend hit targets flush to edges without shifting visual style',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(1280, 800);
      addTearDown(t.view.reset);

      final invokedMethods = <String>[];
      const windowChannel = MethodChannel('valence/window');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(windowChannel, (call) async {
        invokedMethods.add(call.method);
        if (call.method == 'isMaximized') return false;
        if (call.method == 'toggleMaximize') return true;
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(windowChannel, null);
      });

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });
      final hrt = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
      );
      final c = ValenceAppController();
      addTearDown(c.dispose);
      await t.runAsync(
        () => c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        ),
      );

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      Future<void> verifyControlsAtWidth(double width) async {
        invokedMethods.clear();
        final boxes = find.descendant(
          of: find.byType(VlWindowControls),
          matching: find.byType(AnimatedContainer),
        );
        expect(boxes, findsNWidgets(3));

        final minVisual = t.getRect(boxes.at(0));
        final maxVisual = t.getRect(boxes.at(1));
        final closeVisual = t.getRect(boxes.at(2));

        // Visual geometry is untouched: 28x28 boxes, 7px right inset, 6px gaps.
        expect(minVisual.size, const Size(28, 28));
        expect(maxVisual.size, const Size(28, 28));
        expect(closeVisual.size, const Size(28, 28));
        expect(width - closeVisual.right, closeTo(7.0, 0.01));
        expect(closeVisual.left - maxVisual.right, closeTo(6.0, 0.01));
        expect(maxVisual.left - minVisual.right, closeTo(6.0, 0.01));

        // Extreme top-right corner hits Close (NOT drag/maximize).
        await t.tapAt(Offset(width - 0.5, 0.5));
        await t.pumpAndSettle();
        expect(invokedMethods, contains('close'));
        expect(invokedMethods, isNot(contains('startDragging')));

        // Top edge directly above Maximize & Minimize hit them cleanly.
        invokedMethods.clear();
        await t.tapAt(Offset(maxVisual.center.dx, 0.5));
        await t.pumpAndSettle();
        expect(invokedMethods, contains('toggleMaximize'));

        invokedMethods.clear();
        await t.tapAt(Offset(minVisual.center.dx, 0.5));
        await t.pumpAndSettle();
        expect(invokedMethods, contains('minimize'));
      }

      // 1. Desktop wide ShellTitleBar (1280px)
      await verifyControlsAtWidth(1280.0);

      // 2. Narrow Windows MobileWindowBar (390px, 42px height w/ 1px bottom border)
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      await verifyControlsAtWidth(390.0);

      expect(t.takeException(), isNull);
    },
  );
}

Object? tester(WidgetTester t) => t.takeException();
