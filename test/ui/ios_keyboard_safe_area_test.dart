import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';

import '../support/drug_data_test_loader.dart';
import '../support/test_app_harness.dart';

void main() {
  testWidgets(
    'mobile bottom dock stays behind keyboard, sheet raises height, and back/close dismiss keyboard properly',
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


  testWidgets(
    'iOS numeric keyboard shows Done bar, dock sheet clears keyboard+bar so Save is reachable, and DDI avoids double viewInsets',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(393, 852);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      t.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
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
      await t.pumpAndSettle();

      // 1. Open Record dock sheet with a preset drug and focus the decimal dose input.
      final firstDrug = c.engine.allDrugs.first;
      c.workbench.openAddDoseTab(
        presetDrugId: firstDrug.drugId,
        locale: c.locale.locale,
      );
      await t.pumpAndSettle();

      final doseField = find
          .descendant(
            of: find.byType(VlDockSheet),
            matching: find.byType(TextField),
          )
          .first;
      await t.tap(doseField);
      await t.pump();
      final doseFocus = FocusManager.instance.primaryFocus;
      expect(doseFocus, isNotNull);
      expect(doseFocus!.hasFocus, isTrue);

      // Simulate iOS numeric keyboard opening (336px height).
      t.view.viewInsets = const FakeViewPadding(bottom: 336);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 0);
      await t.pumpAndSettle();

      // iOS Done accessory bar must appear docked directly above the 336px keyboard.
      final doneBtn = find.byKey(const ValueKey('vl-ios-keyboard-done-btn'));
      expect(doneBtn, findsOneWidget);
      final doneRect = t.getRect(doneBtn);
      expect(doneRect.bottom, lessThanOrEqualTo(852.0 - 336.0 + 1.0));
      expect(doneRect.top, greaterThanOrEqualTo(852.0 - 336.0 - 41.0));

      // Scroll the dock sheet to its bottom while keyboard + Done bar are open:
      // the primary Save button MUST stay completely above the Done bar (y <= 852 - 336 - 40 = 476).
      final dockScroll = t
          .widget<SingleChildScrollView>(
            find
                .descendant(
                  of: find.byType(VlDockSheet),
                  matching: find.byType(SingleChildScrollView),
                )
                .first,
          )
          .controller!;
      dockScroll.jumpTo(dockScroll.position.maxScrollExtent);
      await t.pumpAndSettle();

      final saveBtn = find.descendant(
        of: find.byType(VlDockSheet),
        matching: find.text(c.messages.doseForm.saveAndViewBtn),
      );
      expect(saveBtn, findsOneWidget);
      final saveRect = t.getRect(saveBtn);
      expect(saveRect.bottom, lessThanOrEqualTo(852.0 - 336.0 - 40.0 + 1.0));

      // Tapping iOS Done button dismisses focus and hides the accessory bar cleanly.
      await t.tap(doneBtn);
      await t.pump();
      expect(doseFocus.hasFocus, isFalse);
      expect(find.byKey(const ValueKey('vl-ios-keyboard-done-btn')), findsNothing);

      // Close keyboard and collapse dock sheet.
      t.view.viewInsets = FakeViewPadding.zero;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      c.workbench.setMobileDockDetent(VlDockDetent.docked);
      await t.pumpAndSettle();

      // 2. Open DDI Interactions list VlPushPage and open keyboard in search input.
      c.workbench.openInteractionsSheet(
        c.messages.help.interactionsTitle(c.visibleDdiInteractions.length),
      );
      await t.pumpAndSettle();

      final ddiSearch = find
          .descendant(
            of: find.byType(VlPushPage),
            matching: find.byType(TextField),
          )
          .first;
      await t.tap(ddiSearch);
      await t.pump();

      t.view.viewInsets = const FakeViewPadding(bottom: 336);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 0);
      await t.pumpAndSettle();

      // Standard single-line text search already has iOS native Done key -> no extra numeric Done bar.
      expect(find.byKey(const ValueKey('vl-ios-keyboard-done-btn')), findsNothing);

      // DDI ListView MUST NOT be double-padded by viewInsets.bottom: it keeps generous height above the keyboard.
      final ddiList = find.descendant(
        of: find.byType(VlPushPage),
        matching: find.byType(ListView),
      );
      expect(ddiList, findsOneWidget);
      final ddiListRect = t.getRect(ddiList);
      expect(ddiListRect.height, greaterThan(220.0));
      expect(ddiListRect.bottom, closeTo(852.0 - 336.0, 2.0));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'iOS Settings weight field commits via Done bar onSubmitted and dismisses cleanly',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(393, 852);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      t.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(t.view.reset);

      final c = await createHrtTestController(t);
      addTearDown(c.dispose);
      await t.pumpWidget(ValenceRootApp(controller: c));
      await t.pumpAndSettle();

      c.workbench.openSettingsPage(c.locale.locale);
      await t.pumpAndSettle();

      final weightField = find
          .descendant(
            of: find.byType(VlPushPage),
            matching: find.byType(TextField),
          )
          .first;
      await t.ensureVisible(weightField);
      await t.tap(weightField);
      await t.pump();
      final weightFocus = FocusManager.instance.primaryFocus!;
      expect(weightFocus.hasFocus, isTrue);

      await t.enterText(weightField, '65');
      t.view.viewInsets = const FakeViewPadding(bottom: 336);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 0);
      await t.pumpAndSettle();

      final doneBtn = find.byKey(const ValueKey('vl-ios-keyboard-done-btn'));
      expect(doneBtn, findsOneWidget);
      await t.tap(doneBtn);
      await t.pumpAndSettle();

      expect(weightFocus.hasFocus, isFalse);
      expect(c.engine.weight, closeTo(65.0, 0.01));
      expect(find.byKey(const ValueKey('vl-ios-keyboard-done-btn')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'iOS VlIosKeyboardAccessoryHost serves multiline VlTextarea and VlDialog numeric inputs while dialog clears keyboard+bar',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(393, 852);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      t.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(t.view.reset);

      final themeCtrl = VlThemeController(defaultTheme: VlThemePreference.light);
      late BuildContext hostCtx;
      await t.pumpWidget(
        MaterialApp(
          theme: themeCtrl.materialTheme,
          builder: (context, child) => VlIosKeyboardAccessoryHost(
            doneLabel: '完成',
            child: child ?? const SizedBox.shrink(),
          ),
          home: VlScaleScope(
            scale: VlScaleMetrics.fromWidth(393),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Builder(
                builder: (ctx) {
                  hostCtx = ctx;
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: VlTextarea(placeholder: 'Notes'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      // 1. Multiline VlTextarea gets the iOS Done bar and unfocuses on tap.
      await t.tap(find.byType(TextField));
      await t.pump();
      final notesFocus = FocusManager.instance.primaryFocus!;
      t.view.viewInsets = const FakeViewPadding(bottom: 336);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 0);
      await t.pumpAndSettle();

      final doneBtn = find.byKey(const ValueKey('vl-ios-keyboard-done-btn'));
      expect(doneBtn, findsOneWidget);
      await t.tap(doneBtn);
      await t.pump();
      expect(notesFocus.hasFocus, isFalse);

      t.view.viewInsets = FakeViewPadding.zero;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      await t.pumpAndSettle();

      // 2. Numeric VlInput inside showVlDialog gets the iOS Done bar above the
      // dialog route AND dialog clears both the 336px keyboard + 40px bar.
      unawaited(
        showVlDialog<void>(
          context: hostCtx,
          title: 'Quick Numeric',
          builder: (_) => const VlInput(
            placeholder: 'Amount',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
          ),
        ),
      );
      await t.pumpAndSettle();

      final dialogField = find.descendant(
        of: find.byType(VlDialogCard),
        matching: find.byType(TextField),
      );
      await t.tap(dialogField);
      await t.pump();
      final dlgFocus = FocusManager.instance.primaryFocus!;

      t.view.viewInsets = const FakeViewPadding(bottom: 336);
      t.view.padding = const FakeViewPadding(top: 59, bottom: 0);
      await t.pumpAndSettle();

      expect(doneBtn, findsOneWidget);
      final dlgRect = t.getRect(find.byType(VlDialogCard));
      expect(dlgRect.bottom, lessThanOrEqualTo(852.0 - 336.0 - 40.0 + 1.0));

      // Tapping Done dismisses keyboard without closing the dialog.
      await t.tap(doneBtn);
      await t.pump();
      expect(dlgFocus.hasFocus, isFalse);
      expect(find.byType(VlDialogCard), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
