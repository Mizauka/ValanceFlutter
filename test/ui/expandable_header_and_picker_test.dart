import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';

import '../support/drug_data_test_loader.dart';
import 'package:valence_app/state/date_time_utils.dart';

void main() {
  testWidgets(
    'mobile Home and VlPushPage share unified constant-bg top bar, scroll-only divider, and overscroll-at-top title expansion',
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
      c.locale.setLocale(VlLocalePreference.zhCN);
      addTearDown(c.dispose);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      // 1. Mobile Home header: starts collapsed, not scrolled
      final homeBarFinder = find.byType(VlCollapsibleMobileBar).first;
      expect(homeBarFinder, findsOneWidget);
      final collapsedH = t.getSize(homeBarFinder).height;
      bool homeScrolled() =>
          t.widget<VlCollapsibleMobileBar>(homeBarFinder).controller!.scrolled;
      expect(homeScrolled(), isFalse);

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
      expect(homeScrolled(), isFalse);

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
      bool pushScrolled() =>
          t.widget<VlCollapsibleMobileBar>(pushBarFinder).controller!.scrolled;
      expect(pushScrolled(), isFalse);

      // Pull down at top on Settings push page -> expands header cleanly while ScrollView viewport height stays invariant
      await t.drag(find.byType(VlPushPage), const Offset(0, 90));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, greaterThan(pushCollapsedH + 70.0));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushScrolled(), isFalse);

      // First quick swipe up while expanded -> ONLY collapses header; scroll stays pinned at top (zero double-scroll)
      await t.drag(find.byType(VlPushPage), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushScrolled(), isFalse);

      // Immediately pulling down again at top -> re-expands cleanly every time
      await t.drag(find.byType(VlPushPage), const Offset(0, 90));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, greaterThan(pushCollapsedH + 70.0));
      expect(pushScrolled(), isFalse);

      // Collapse once more, then scroll down into Settings -> marks header scrolled
      await t.drag(find.byType(VlPushPage), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      await t.drag(find.byType(VlPushPage), const Offset(0, -220));
      await t.pumpAndSettle();
      expect(t.getSize(pushBarFinder).height, closeTo(pushCollapsedH, 0.5));
      expect(t.getSize(pushScrollFinder).height, closeTo(viewportHBefore, 0.5));
      expect(pushScrolled(), isTrue);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Windows expandable header wheel gating, continuous mouse drag, and expanded VlPushPage exit',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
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
      await t.runAsync(() async {
        await c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        );
        final first = c.engine.allDrugs.first;
        for (var i = 0; i < 6; i++) {
          await c.engine.addDose(
            DoseRecord(
              doseId: 'w$i',
              drugId: first.drugId,
              doseAmount: 4.0,
              timestamp: dateTimeToEpochHours(
                DateTime.now().subtract(Duration(hours: i * 8)),
              ),
              route: first.routes.first.route,
              inputUnit: 'mg',
            ),
          );
        }
      });
      addTearDown(c.dispose);
      c.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      Future<void> sendWheel(Offset pos, double dy) async {
        final ptr = TestPointer(1, PointerDeviceKind.mouse);
        ptr.hover(pos);
        t.binding.handlePointerEvent(ptr.scroll(Offset(0, dy)));
        await t.pump();
      }

      final homeBarFinder = find.byType(VlCollapsibleMobileBar).first;
      final homeScrollFinder = find
          .descendant(
            of: find.byType(VlSnapPager),
            matching: find.byType(SingleChildScrollView),
          )
          .first;
      final homeSc = t
          .widget<SingleChildScrollView>(homeScrollFinder)
          .controller!;
      final collapsedH = t.getSize(homeBarFinder).height;
      const wheelPt = Offset(195, 360);

      // Wheel UP expands, wheel DOWN collapses with 0 scroll on every frame & monotonic height
      await sendWheel(wheelPt, -120);
      await t.pumpAndSettle();
      final expandedH = t.getSize(homeBarFinder).height;
      expect(expandedH, closeTo(collapsedH + 78.0, 0.5));
      expect(homeSc.offset, 0.0);

      await sendWheel(wheelPt, 120);
      var prevH = t.getSize(homeBarFinder).height;
      for (var f = 0; f < 18; f++) {
        await t.pump(const Duration(milliseconds: 16));
        final curH = t.getSize(homeBarFinder).height;
        if (f == 4 || f == 8) await sendWheel(wheelPt, 120);
        expect(homeSc.offset, 0.0);
        expect(curH <= prevH + 0.01, isTrue);
        prevH = curH;
      }
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      expect(homeSc.offset, 0.0);

      // Re-expand -> collapse -> normal scroll on next wheel down
      await sendWheel(wheelPt, -120);
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(expandedH, 0.5));
      await sendWheel(wheelPt, 120);
      await t.pumpAndSettle();
      expect(homeSc.offset, 0.0);
      await sendWheel(wheelPt, 120);
      await t.pumpAndSettle();
      expect(homeSc.offset, greaterThan(50.0));

      // Wheel UP from scrolled returns to 0 without expanding, then next wheel UP expands
      await sendWheel(wheelPt, -(homeSc.offset + 40));
      await t.pumpAndSettle();
      expect(homeSc.offset, 0.0);
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      await sendWheel(wheelPt, -120);
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(expandedH, 0.5));

      // Continuous mouse drag UP: zero scroll until collapse finishes, then normal scroll
      final drag = await t.startGesture(
        const Offset(195, 520),
        kind: PointerDeviceKind.mouse,
      );
      prevH = t.getSize(homeBarFinder).height;
      for (var i = 0; i < 24; i++) {
        await drag.moveBy(const Offset(0, -10));
        await t.pump(const Duration(milliseconds: 16));
        final curH = t.getSize(homeBarFinder).height;
        expect(curH <= prevH + 0.01, isTrue);
        prevH = curH;
        if (curH > collapsedH + 0.5) {
          expect(homeSc.offset, 0.0);
        }
      }
      await drag.up();
      await t.pumpAndSettle();
      expect(homeSc.offset, greaterThan(20.0));
      expect(homeSc.offset, lessThan(140.0));

      // VlPushPage: expand then exit mid-expand (Back), settled (mouse side-button), edge swipe, and VlScrollArea.scrollable
      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();
      final pushBar = find.descendant(
        of: find.byType(VlPushPage),
        matching: find.byType(VlCollapsibleMobileBar),
      );
      await sendWheel(wheelPt, -120);
      await t.pump(const Duration(milliseconds: 60));
      await t.tap(find.byKey(const ValueKey('vl-push-page-back-btn')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(c.workbench.mobileSheetStack, isEmpty);

      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();
      await t.drag(
        find.byType(VlPushPage),
        const Offset(0, 90),
        kind: PointerDeviceKind.mouse,
      );
      await t.pumpAndSettle();
      expect(t.getSize(pushBar).height, closeTo(expandedH, 0.5));
      final backMouse = TestPointer(
        2,
        PointerDeviceKind.mouse,
        null,
        kBackMouseButton,
      );
      t.binding.handlePointerEvent(
        backMouse.down(wheelPt, buttons: kBackMouseButton),
      );
      t.binding.handlePointerEvent(backMouse.up());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(c.workbench.mobileSheetStack, isEmpty);

      c.workbench.openDayDetail(DateTime.now(), c.locale.locale);
      await t.pumpAndSettle();
      await t.drag(
        find.byType(VlPushPage),
        const Offset(0, 90),
        kind: PointerDeviceKind.mouse,
      );
      await t.pumpAndSettle();
      expect(t.getSize(pushBar).height, closeTo(expandedH, 0.5));
      await t.dragFrom(const Offset(10, 400), const Offset(260, 0));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(c.workbench.mobileSheetStack, isEmpty);

      c.workbench.openInteractionsSheet('Interactions');
      await t.pumpAndSettle();
      await sendWheel(const Offset(195, 500), -120);
      await t.pumpAndSettle();
      expect(t.getSize(pushBar).height, closeTo(expandedH, 0.5));
      await sendWheel(const Offset(195, 500), 120);
      await t.pumpAndSettle();
      expect(t.getSize(pushBar).height, closeTo(collapsedH, 0.5));
      final ddiList = t.widget<ListView>(
        find
            .descendant(
              of: find.byType(VlPushPage),
              matching: find.byType(ListView),
            )
            .first,
      );
      expect(ddiList.controller!.offset, 0.0);
      await t.tap(find.byKey(const ValueKey('vl-push-page-back-btn')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(c.workbench.mobileSheetStack, isEmpty);
    },
  );

  testWidgets(
    'iOS VlTimePicker and VlDateTimePicker minute hand drag is never stolen by dialog scroll',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(375, 520); // forces dialog scroll overflow too
      addTearDown(t.view.reset);

      var value = DateTime(2026, 12, 3, 9, 0);
      final themeCtrl = VlThemeController();
      addTearDown(themeCtrl.dispose);

      await t.pumpWidget(
        MaterialApp(
          theme: themeCtrl.materialTheme,
          scrollBehavior: const VlScrollBehavior(),
          home: Scaffold(
            body: Center(
              child: VlDateTimePicker(
                value: value,
                onChanged: (next) => value = next,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.byType(VlDateTimePicker));
      await t.pumpAndSettle();
      await t.tap(find.text('09:00'));
      await t.pumpAndSettle();

      // Tap hour on dial -> switches to minute mode
      final dialFinder = find
          .descendant(
            of: find.byType(VlTimePicker),
            matching: find.byType(CustomPaint),
          )
          .first;
      final dialCenter = t.getCenter(dialFinder);
      await t.tapAt(dialCenter + const Offset(55, -32));
      await t.pump(const Duration(milliseconds: 40));

      // Drag minute hand vertically downward from 3 o'clock (15) to 6 o'clock (30)
      final g = await t.startGesture(
        dialCenter + const Offset(100, 0),
        kind: PointerDeviceKind.touch,
      );
      await t.pump(const Duration(milliseconds: 16));
      for (var i = 1; i <= 10; i++) {
        final x = 100.0 * (1.0 - i / 10.0);
        final y = 100.0 * (i / 10.0);
        await g.moveTo(dialCenter + Offset(x, y));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.pumpAndSettle();

      expect(value.minute, inInclusiveRange(28, 32));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'iOS BouncingScrollPhysics header settles negative pixels on expand and never twitches on subsequent downward scroll',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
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
      await t.runAsync(() async {
        await c.init(
          presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
          loadBundledAssets: false,
        );
        final first = c.engine.allDrugs.first;
        for (var i = 0; i < 4; i++) {
          await c.engine.addDose(
            DoseRecord(
              doseId: 'ios$i',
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
      c.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      final homeBarFinder = find.byType(VlCollapsibleMobileBar).first;
      final homeScrollFinder = find
          .descendant(
            of: find.byType(VlSnapPager),
            matching: find.byType(SingleChildScrollView),
          )
          .first;
      final homeSc = t
          .widget<SingleChildScrollView>(homeScrollFinder)
          .controller!;
      final collapsedH = t.getSize(homeBarFinder).height;

      // 1. Pull down on iOS (BouncingScrollPhysics goes into negative pixels to trigger expand)
      await t.dragFrom(const Offset(195, 480), const Offset(0, 120));
      await t.pumpAndSettle();
      final expandedH = t.getSize(homeBarFinder).height;
      expect(expandedH, closeTo(collapsedH + 78.0, 0.5));
      // Negative overscroll pixels MUST have bounced cleanly back to 0.0 (not stuck negative!)
      expect(homeSc.offset, closeTo(0.0, 0.5));

      // 2. First swipe up collapses the header cleanly with zero scroll
      await t.dragFrom(const Offset(195, 520), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      expect(homeSc.offset, closeTo(0.0, 0.5));

      // 3. Next swipe up (scrolling down) MUST NOT twitch or re-expand the header on any frame!
      final scrollDrag = await t.startGesture(const Offset(195, 520));
      for (var i = 0; i < 16; i++) {
        await scrollDrag.moveBy(const Offset(0, -12));
        await t.pump(const Duration(milliseconds: 16));
        expect(
          t.getSize(homeBarFinder).height,
          closeTo(collapsedH, 0.5),
          reason: 'Header twitched on frame $i while scrolling down after collapse',
        );
      }
      await scrollDrag.up();
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      expect(homeSc.offset, greaterThan(40.0));

      // 4. Fast fling back to top (bounces into negative pixels on iOS) must NOT falsely expand header
      await t.flingFrom(const Offset(195, 480), const Offset(0, 260), 1800);
      await t.pumpAndSettle();
      expect(homeSc.offset, closeTo(0.0, 0.5));
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));

      // 5. Re-expand, then immediately (without waiting for settle) swipe up to collapse, then scroll down -> still zero twitch!
      await t.dragFrom(const Offset(195, 480), const Offset(0, 120));
      await t.pump(const Duration(milliseconds: 16));
      await t.dragFrom(const Offset(195, 520), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      expect(homeSc.offset, closeTo(0.0, 0.5));

      final scrollDrag2 = await t.startGesture(const Offset(195, 520));
      for (var i = 0; i < 16; i++) {
        await scrollDrag2.moveBy(const Offset(0, -12));
        await t.pump(const Duration(milliseconds: 16));
        expect(t.getSize(homeBarFinder).height, closeTo(collapsedH, 0.5));
      }
      await scrollDrag2.up();
      await t.pumpAndSettle();
      expect(homeSc.offset, greaterThan(40.0));
      expect(t.takeException(), isNull);
    },
  );

}
