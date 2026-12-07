import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/date_time_utils.dart';
import 'package:valence_app/state/inventory_store.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/insights/insights_models.dart';
import 'package:valence_app/ui/views/tools/tools_math.dart';

import '../support/drug_data_test_loader.dart';

Future<ValenceAppController> _bootController({
  Map<String, Object>? prefsValues,
  bool includeJournal = true,
}) async {
  SharedPreferences.setMockInitialValues(prefsValues ?? const {});
  final hrt = loadDrugDataListSync(ValenceDrugAssets.hrtDrugs);
  final journalRaw = jsonDecode(
    File('test/fixtures/journalDrugs.json').readAsStringSync(),
  );
  final journal = journalRaw is List
      ? journalRaw
      : (journalRaw['drugs'] as List);
  final c = ValenceAppController();
  await c.init(
    presetDrugs: [...hrt, if (includeJournal) ...journal],
    ddiConfigJson: loadBundledDdiConfigJsonSync(),
    loadBundledAssets: false,
  );
  c.locale.setLocale(VlLocalePreference.zhCN);
  return c;
}

void _expectNoRoundedBoxDecoration(
  WidgetTester t,
  Finder root, {
  bool requireBorderless = true,
}) {
  final containers = t.widgetList<Container>(
    find.descendant(of: root, matching: find.byType(Container)),
  );
  for (final c in containers) {
    final dec = c.decoration;
    if (dec is BoxDecoration && dec.shape == BoxShape.rectangle) {
      expect(
        dec.borderRadius == null || dec.borderRadius == BorderRadius.zero,
        isTrue,
        reason: 'Sharp-corner component library rule violated: found ${dec.borderRadius}',
      );
      if (requireBorderless) {
        expect(
          dec.border,
          isNull,
          reason: 'Borderless flat card rule violated: found ${dec.border}',
        );
      }
    }
  }
}

void main() {
  group('Pure PK / Clinical Tool Math & Inventory Store', () {
    test('half-life, steady state, diazepam eq, opioid MME, solution math', () {
      expect(
        remainingAfterHours(
          initialDoseMg: 100,
          halfLifeH: 12,
          elapsedH: 24,
        ),
        closeTo(25.0, 1e-6),
      );
      expect(
        hoursToFraction(halfLifeH: 12, targetFraction: 0.25),
        closeTo(24.0, 1e-6),
      );

      final ss = computeSteadyState(
        doseMg: 20,
        intervalH: 24,
        halfLifeH: 24,
        bioavailability: 1.0,
      );
      expect(ss.accumulationR, closeTo(2.0, 1e-6));
      expect(ss.peakBodyMg, closeTo(40.0, 1e-6));
      expect(ss.troughBodyMg, closeTo(20.0, 1e-6));
      expect(ss.peakTroughRatio, closeTo(2.0, 1e-6));
      expect(ss.timeTo97H, closeTo(120.0, 1e-6));

      final alprazolam = kBenzodiazepineEquivalents.firstWhere(
        (e) => e.id == 'alprazolam',
      );
      final lorazepam = kBenzodiazepineEquivalents.firstWhere(
        (e) => e.id == 'lorazepam',
      );
      final diaz = convertToDiazepamMg(alprazolam, 0.5);
      expect(diaz, closeTo(10.0, 1e-6));
      expect(convertFromDiazepamMg(lorazepam, diaz), closeTo(1.0, 1e-6));

      final oxy = kOpioidMmeEntries.firstWhere((e) => e.id == 'oxycodone');
      expect(computeOpioidDailyMme(oxy, 20), closeTo(30.0, 1e-6));
      final methadone = kOpioidMmeEntries.firstWhere(
        (e) => e.id == 'methadone',
      );
      expect(computeOpioidDailyMme(methadone, 15), closeTo(60.0, 1e-6));
      expect(computeOpioidDailyMme(methadone, 30), closeTo(240.0, 1e-6));
      final fent = kOpioidMmeEntries.firstWhere(
        (e) => e.id == 'fentanyl_patch',
      );
      expect(computeOpioidDailyMme(fent, 25), closeTo(60.0, 1e-6));

      expect(
        computeConcentrationMgPerMl(massMg: 400, volumeMl: 10),
        closeTo(40.0, 1e-6),
      );
      expect(
        computeDoseVolumeMl(targetDoseMg: 4, concentrationMgPerMl: 40),
        closeTo(0.1, 1e-6),
      );
      final dil = computeDilutionVolumes(
        stockConcMgPerMl: 40,
        targetConcMgPerMl: 10,
        finalVolumeMl: 12,
      );
      expect(dil.stockMl, closeTo(3.0, 1e-6));
      expect(dil.diluentMl, closeTo(9.0, 1e-6));
    });

    test('InventoryStore converts tablet strength, auto-deducts, estimates days, and survives backup', () async {
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
          'inventoryAutoDeduct': true,
        }),
      });
      final ctrl = ValenceAppController();
      await ctrl.init(
        presetDrugs: loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
        loadBundledAssets: false,
      );
      addTearDown(ctrl.dispose);

      final item = InventoryItem(
        id: 'inv-e2-tabs',
        drugId: 'hrt_e2',
        drugName: 'Estradiol',
        quantity: 20,
        unit: '片',
        amountPerUnitMg: 2.0,
        lowStockThreshold: 19,
        batchNote: '2mg x 20',
        updatedAt: DateTime.now().toIso8601String(),
      );
      await ctrl.inventory.saveItem(item);
      expect(ctrl.inventory.items.length, 1);

      // Save a daily 2mg plan -> 1 tab/day -> 20 days remaining
      await ctrl.engine.savePlan(
        Plan(
          id: 'plan-e2',
          name: 'E2 Daily',
          description: '',
          createdAt: DateTime.now().toIso8601String(),
          updatedAt: DateTime.now().toIso8601String(),
          drugId: 'hrt_e2',
          drugName: 'Estradiol',
          route: 'oral',
          doseUnit: 'mg',
          weekdays: const [1, 2, 3, 4, 5, 6, 7],
          slots: [
            for (var d = 1; d <= 7; d++)
              PlanScheduleSlot(
                id: 's$d',
                weekday: d,
                time: '09:00',
                doseAmount: 2.0,
              ),
          ],
          reminderEnabled: false,
        ),
      );
      expect(
        ctrl.inventory.estimatedDaysRemaining(
          ctrl.inventory.items.first,
          ctrl.engine.plans,
          ctrl.engine.doses,
        ),
        20,
      );

      // Log 4mg dose -> deducts 2 tablets -> 18 left -> low stock triggered!
      await ctrl.engine.addDose(
        DoseRecord(
          doseId: generateUuid(),
          drugId: 'hrt_e2',
          doseAmount: 4.0,
          timestamp: dateTimeToEpochHours(DateTime.now()),
          route: 'oral',
          inputUnit: 'mg',
        ),
      );
      expect(ctrl.inventory.items.first.quantity, closeTo(18.0, 1e-6));
      expect(ctrl.inventory.items.first.isLowStock, isTrue);

      // Backup export & import restores inventory
      final backupJson = ctrl.exportFullBackupJson();
      await ctrl.inventory.deleteItem('inv-e2-tabs');
      expect(ctrl.inventory.items, isEmpty);
      await ctrl.importFullBackupJson(backupJson);
      expect(ctrl.inventory.items.length, 1);
      expect(ctrl.inventory.items.first.quantity, closeTo(18.0, 1e-6));
    });
  });

  group('Versioned Full-Screen Onboarding & Per-Library Disclaimers', () {
    testWidgets(
      'shows full-screen onboarding for upgraded users missing version key and gates each library with its disclaimer',
      (t) async {
        t.view.devicePixelRatio = 1.0;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);

        // Simulate user upgrading from an older version (disclaimerAccepted=true, no onboardingCompletedVersion)
        final c = await t.runAsync(
          () => _bootController(
            prefsValues: {
              'valence-app-preferences-v1': jsonEncode({
                'disclaimerAccepted': true,
              }),
            },
          ),
        );
        addTearDown(c!.dispose);

        expect(c.prefs.needsOnboarding, isTrue);
        await t.pumpWidget(ValenceRootApp(controller: c));
        await t.pumpAndSettle();

        // Full-screen onboarding appears (NOT a modal popup dialog)
        expect(
          find.byKey(const ValueKey('valence-onboarding-flow')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('onboarding-step-disclaimer')),
          findsOneWidget,
        );
        _expectNoRoundedBoxDecoration(
          t,
          find.byKey(const ValueKey('valence-onboarding-flow')),
          requireBorderless: false,
        );

        // Step 1 -> Accept Disclaimer -> Step 2 (Theme)
        await t.tap(
          find.byKey(const ValueKey('onboarding-accept-disclaimer-btn')),
        );
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding-step-theme')),
          findsOneWidget,
        );
        await t.tap(find.text('暗色'));
        await t.pumpAndSettle();
        expect(c.theme.resolvedTheme, VlResolvedTheme.dark);

        // Step 2 -> Step 3 (Usage Focus: only Hybrid vs Mood)
        await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding-step-focus')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('onboarding-focus-hrt')), findsNothing);
        expect(
          find.byKey(const ValueKey('onboarding-focus-medication')),
          findsNothing,
        );
        await t.tap(
          find.byKey(const ValueKey('onboarding-focus-comprehensive')),
        );
        await t.pumpAndSettle();
        expect(c.prefs.usageFocus, UsageFocus.comprehensive);
        expect(c.prefs.isFeelingsOnlyMode, isFalse);

        // Step 3 -> Step 4 (Feature Toggles)
        await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding-step-features')),
          findsOneWidget,
        );

        // Step 4 -> Step 5 (Substance Libraries + Per-Library Disclaimers)
        await t.tap(find.byKey(const ValueKey('onboarding-next-btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding-step-libraries')),
          findsOneWidget,
        );

        // Toggling 'prescription' ON shows its dedicated disclaimer BEFORE enabling
        final rxSwitch = find.byKey(
          const ValueKey('onboarding-lib-switch-prescription'),
        );
        await t.ensureVisible(rxSwitch);
        await t.tap(rxSwitch);
        await t.pumpAndSettle();
        expect(find.text('一般处方精神类药物'), findsWidgets);
        // Cancel -> remains OFF
        await t.tap(find.text('取消'));
        await t.pumpAndSettle();
        expect(c.prefs.isJournalGroupEnabled(JournalGroup.prescription), isFalse);

        // Tap again -> Confirm -> turns ON!
        await t.tap(rxSwitch);
        await t.pumpAndSettle();
        await t.tap(find.text('我理解并继续'));
        await t.pumpAndSettle();
        expect(c.prefs.isJournalGroupEnabled(JournalGroup.prescription), isTrue);

        // Finish onboarding -> workbench unlocks
        await t.tap(find.byKey(const ValueKey('onboarding-finish-btn')));
        await t.pumpAndSettle();
        expect(c.prefs.needsOnboarding, isFalse);
        expect(
          c.prefs.onboardingCompletedVersion,
          AppPreferencesStore.currentOnboardingVersion,
        );
        expect(
          find.byKey(const ValueKey('valence-onboarding-flow')),
          findsNothing,
        );
        expect(t.takeException(), isNull);
      },
    );
  });

  group('Sharp-Corner Cards, Piru Insights (7) & Tools (9) + Inventory UI', () {
    testWidgets(
      'dock record cards, Insights Hub, Tools Hub, and Inventory render strictly sharp corners with zero overflows on mobile',
      (t) async {
        t.view.devicePixelRatio = 1.0;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);

        final c = await t.runAsync(
          () => _bootController(
            prefsValues: {
              'valence-app-preferences-v1': jsonEncode({
                'disclaimerAccepted': true,
                'onboardingCompletedVersion': 1,
                'journalDisclaimerAccepted': true,
                'showJournalDrugs': true,
              }),
            },
          ),
        );
        addTearDown(c!.dispose);

        await t.runAsync(() async {
          await c.engine.savePlan(
            Plan(
              id: 'p1',
              name: '早间雌二醇',
              description: '',
              createdAt: DateTime.now().toIso8601String(),
              updatedAt: DateTime.now().toIso8601String(),
              drugId: 'hrt_e2',
              drugName: 'Estradiol',
              route: 'oral',
              doseUnit: 'mg',
              weekdays: const [1, 2, 3, 4, 5, 6, 7],
              slots: const [
                PlanScheduleSlot(
                  id: 's1',
                  weekday: 1,
                  time: '09:00',
                  doseAmount: 2.0,
                ),
              ],
              reminderEnabled: false,
            ),
          );
          await c.engine.addDose(
            DoseRecord(
              doseId: generateUuid(),
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: dateTimeToEpochHours(DateTime.now()) - 1.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
        });

        await t.pumpWidget(ValenceRootApp(controller: c));
        await t.pumpAndSettle();

        // 1. Verify dock entry sheet cards have ZERO rounded BoxDecorations
        c.workbench.setMobileDockDetent(VlDockDetent.half);
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('dock-plan-card-p1')), findsOneWidget);
        _expectNoRoundedBoxDecoration(
          t,
          find.byKey(const ValueKey('dock-dose-cards-hub')),
        );
        c.workbench.setMobileDockDetent(VlDockDetent.docked);
        await t.pumpAndSettle();

        // 2. Insights Tab: redundant modeled-tolerance hub card is removed
        //    (full Tolerance Analysis is inline below), and all 6 remaining
        //    cards lay out as 3 crisp 2-column sharp borderless rows.
        c.workbench.setMobileTab(MobileTab.calibration);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('insight-hub-tolerance')),
          findsNothing,
        );
        const hubRows = [
          ('insight-hub-usage', 'insight-hub-adherence'),
          ('insight-hub-inbody', 'insight-hub-receptor-load'),
          ('insight-hub-patterns', 'insight-hub-reports'),
        ];
        double? prevRowBottom;
        for (final (leftKey, rightKey) in hubRows) {
          final leftFinder = find.byKey(ValueKey(leftKey));
          final rightFinder = find.byKey(ValueKey(rightKey));
          expect(leftFinder, findsOneWidget);
          expect(rightFinder, findsOneWidget);
          _expectNoRoundedBoxDecoration(t, leftFinder);
          _expectNoRoundedBoxDecoration(t, rightFinder);
          final leftRect = t.getRect(leftFinder);
          final rightRect = t.getRect(rightFinder);
          expect(
            leftRect.top,
            closeTo(rightRect.top, 0.5),
            reason: '$leftKey and $rightKey must share the same row',
          );
          expect(
            leftRect.right,
            lessThan(rightRect.left),
            reason: '$leftKey must sit strictly to the left of $rightKey',
          );
          expect(
            leftRect.height,
            closeTo(rightRect.height, 0.5),
            reason: '$leftKey and $rightKey must match height via IntrinsicHeight',
          );
          if (prevRowBottom != null) {
            expect(leftRect.top, greaterThan(prevRowBottom));
          }
          prevRowBottom = leftRect.bottom;
        }

        // Open each Insights sub-page and close cleanly
        final insightOpeners = <VoidCallback>[
          () => c.workbench.openInsightAdherence(VlLocale.zhCN),
          () => c.workbench.openInsightInBody(VlLocale.zhCN),
          () => c.workbench.openInsightReceptorLoad(VlLocale.zhCN),
          () => c.workbench.openInsightPatterns(VlLocale.zhCN),
          () => c.workbench.openInsightReports(VlLocale.zhCN),
        ];
        for (final open in insightOpeners) {
          open();
          await t.pumpAndSettle();
          expect(c.workbench.mobileSheet, isNotNull);
          c.workbench.closeMobileSheet();
          await t.pumpAndSettle();
        }

        // 3. Planning Tab: verify Inventory card is at the TOP of Medication Planning
        //    and tapping it opens the Inventory VlPushPage cleanly.
        c.workbench.setMobileTab(MobileTab.help);
        await t.pumpAndSettle();
        final invCard = find.byKey(const ValueKey('planning-open-inventory-card'));
        expect(invCard, findsOneWidget);
        _expectNoRoundedBoxDecoration(t, invCard);
        expect(
          t.getTopLeft(invCard).dy,
          lessThan(t.getTopLeft(find.text(c.messages.plans.title).first).dy),
          reason: 'Medication Inventory card must sit above the Plans section',
        );
        await t.tap(invCard);
        await t.pumpAndSettle();
        expect(c.workbench.mobileSheet?.kind, MobileSheetKind.inventory);
        c.workbench.closeMobileSheet();
        await t.pumpAndSettle();

        // 4. Mobile Sidebar -> Tools: verify Interactions card + all 9 tool cards
        //    render sharp & borderless and tapping opens each card's own VlPushPage
        //    while keeping the sidebar drawer open underneath for easy Back return.
        c.workbench.setMobileDrawerOpen(true);
        c.workbench.setMobileDrawerSection(MobileDrawerSection.tools);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('planning-open-inventory-card')),
          findsOneWidget, // still mounted on Planning tab underneath, not in Tools
        );
        final toolsList = find.byType(VlScrollArea);
        expect(toolsList, findsWidgets);

        for (final k in const [
          'tool-card-interactions',
          'tool-card-pillbox',
          'tool-card-halflife',
          'tool-card-steadystate',
          'tool-card-injection',
          'tool-card-pharmacology',
          'tool-card-receptor',
          'tool-card-diazepam',
          'tool-card-mme',
          'tool-card-solution',
        ]) {
          final finder = find.byKey(ValueKey(k));
          await t.ensureVisible(finder);
          await t.pumpAndSettle();
          expect(finder, findsOneWidget);
          _expectNoRoundedBoxDecoration(t, finder);
        }

        // Tap the Interactions card directly in the Tools sidebar -> opens VlPushPage
        final ddiCard = find.byKey(const ValueKey('tool-card-interactions'));
        await t.ensureVisible(ddiCard);
        await t.pumpAndSettle();
        await t.tap(ddiCard);
        await t.pumpAndSettle();
        expect(c.workbench.mobileSheet?.kind, MobileSheetKind.interactions);
        expect(c.workbench.mobileDrawerOpen, isTrue);
        c.workbench.closeMobileSheet();
        await t.pumpAndSettle();
        expect(c.workbench.mobileSheet, isNull);
        expect(c.workbench.mobileDrawerOpen, isTrue);

        // Tap a pharmacology tool card directly -> opens its own VlPushPage
        final hlCard = find.byKey(const ValueKey('tool-card-halflife'));
        await t.ensureVisible(hlCard);
        await t.pumpAndSettle();
        await t.tap(hlCard);
        await t.pumpAndSettle();
        expect(c.workbench.mobileSheet?.kind, MobileSheetKind.toolHalfLife);
        c.workbench.closeMobileSheet();
        await t.pumpAndSettle();

        final toolOpeners = <VoidCallback>[
          () => c.workbench.openToolInteractions(VlLocale.zhCN),
          () => c.workbench.openToolPillbox(VlLocale.zhCN),
          () => c.workbench.openToolHalfLife(VlLocale.zhCN),
          () => c.workbench.openToolSteadyState(VlLocale.zhCN),
          () => c.workbench.openToolInjection(VlLocale.zhCN),
          () => c.workbench.openToolPharmacologySearch(VlLocale.zhCN),
          () => c.workbench.openToolReceptorSearch(VlLocale.zhCN),
          () => c.workbench.openToolDiazepamEq(VlLocale.zhCN),
          () => c.workbench.openToolOpioidMme(VlLocale.zhCN),
          () => c.workbench.openToolSolutionCalc(VlLocale.zhCN),
        ];
        for (final open in toolOpeners) {
          open();
          await t.pumpAndSettle();
          expect(c.workbench.mobileSheet, isNotNull);
          c.workbench.closeMobileSheet();
          await t.pumpAndSettle();
        }
        c.workbench.setMobileDrawerOpen(false);
        await t.pumpAndSettle();

        // Verify clinical markdown report builds cleanly
        final md = buildClinicalSummaryMarkdown(
          ctrl: c,
          windowDays: 30,
          sections: const {
            'usage',
            'adherence',
            'inBody',
            'labs',
            'feelings',
            'inventory',
          },
        );
        expect(md, contains('The Valence Project'));
        expect(t.takeException(), isNull);
      },
    );
  });
}
