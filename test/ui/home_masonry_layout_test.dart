import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';

import '../support/drug_data_test_loader.dart';
import 'package:valence_app/ui/charts/valence_effect_chart.dart';
import 'package:valence_app/ui/valence_shell.dart';

import '../support/test_app_harness.dart';

void main() {
  group('Home dashboard target occupancy & FlClash masonry layout', () {
    testWidgets(
      'Plan B renders an independent compact Target Occupancy card below Subjective Effect only when occupancy drugs exist, with separate molecule cards and NE pill',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final rxList = jsonDecode(
          readDrugDataTextSync(ValenceDrugAssets.journalPrescription),
        ) as List<dynamic>;
        final citRaw = Map<String, dynamic>.from(
          rxList.firstWhere(
            (d) => (d as Map)['drug_id'] == 'journal_citalopram',
          ) as Map,
        );
        final venRaw = Map<String, dynamic>.from(
          rxList.firstWhere(
            (d) => (d as Map)['drug_id'] == 'journal_venlafaxine',
          ) as Map,
        );

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        await tester.runAsync(
          () => ctrl.init(
            loadBundledAssets: false,
            presetDrugs: [
              {
                'drug_id': 'journal_dxm',
                'name': 'DXM',
                'zh_name': '右美沙芬',
                'group_id': 'DXM',
                'source': 'journal',
                'category': 'Dissociative',
                'ddi_class': 'dxm',
                'model_type': 'one_compartment',
                'dose_unit': 'mg',
                'display_unit': 'ng/mL',
                'molecular_weight': 271.4,
                'parameters': {
                  'ka': 1.1,
                  'ke': 0.12,
                  'vd_per_kg': 5.0,
                  'bioavailability': 0.9,
                },
                'routes': [
                  {'route': 'oral', 'unit': 'mg'},
                ],
              },
              citRaw,
              venRaw,
            ],
          ),
        );
        ctrl.locale.setLocale(VlLocalePreference.zhCN);
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);
        ctrl.workbench.updateViewportWidth(390);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        await tester.runAsync(() async {
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'planb-dxm',
              drugId: 'journal_dxm',
              doseAmount: 150.0,
              timestamp: nowH - 2.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
        });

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

        // 1. Acute-only doses: Subjective Effect chart renders, Target Occupancy card is hidden
        expect(
          find.byKey(const ValueKey('home-subjective-effect-chart')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('home-target-occupancy-chart')),
          findsNothing,
        );

        // 2. Add Citalopram (SSRI) + Venlafaxine 225mg/d (SNRI) over the past 5 days
        await tester.runAsync(() async {
          for (var day = 4; day >= 0; day--) {
            final ts = nowH - day * 24.0 - 2.0;
            await ctrl.engine.addDose(
              DoseRecord(
                doseId: 'occ-cit-$day',
                drugId: 'journal_citalopram',
                doseAmount: 30.0,
                timestamp: ts,
                route: 'oral',
                inputUnit: 'mg',
              ),
            );
            await ctrl.engine.addDose(
              DoseRecord(
                doseId: 'occ-ven-$day',
                drugId: 'journal_venlafaxine',
                doseAmount: 225.0,
                timestamp: ts,
                route: 'oral',
                inputUnit: 'mg',
              ),
            );
          }
        });
        await tester.pumpAndSettle();

        // Both Subjective Effect AND independent Target Occupancy chart cards render!
        final subjFinder = find.byKey(
          const ValueKey('home-subjective-effect-chart'),
        );
        final occFinder = find.byKey(
          const ValueKey('home-target-occupancy-chart'),
        );
        expect(subjFinder, findsOneWidget);
        expect(occFinder, findsOneWidget);
        expect(
          tester.widget<ValenceEffectChart>(subjFinder).kind,
          EffectChartKind.subjective,
        );
        expect(
          tester.widget<ValenceEffectChart>(occFinder).kind,
          EffectChartKind.occupancy,
        );

        // Merged chart series pools Citalopram + Venlafaxine into ONE 5-HT/SERT curve,
        // while individual molecule KPI cards remain separate (with NE xx% pill on Venlafaxine!)
        final occChartSeries = ctrl.engine.chartEffectSeries
            .where((s) => s.pdMode == PdMode.occupancy)
            .toList();
        expect(occChartSeries.length, 1);
        expect(occChartSeries.first.isMergedTarget, isTrue);
        expect(occChartSeries.first.targetGroup, PdTargetGroup.sert);

        expect(find.text('靶点占有率'), findsOneWidget);
        expect(find.textContaining('SERT'), findsWidgets);
        expect(find.textContaining('NE '), findsWidgets);
        expect(find.text('西酞普兰'), findsWidgets);
        expect(find.text('文拉法辛'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FlClash-style home layout customization: mobile top-right layout button, desktop 2-col/3-col curve breakpoints, reorder/resize/hide/add/reset persistence',
      (tester) async {
        // --- 1. Mobile (390x844): top-right button on Curve tab is "调整布局" ---
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mobileCtrl = await createSeededTestController(tester, width: 390);
        addTearDown(mobileCtrl.dispose);
        mobileCtrl.prefs.setMobileHomeStyle(MobileHomeStyle.dashboard);

        await tester.pumpWidget(
          ValenceScope(
            controller: mobileCtrl,
            child: MaterialApp(
              theme: mobileCtrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mobileLayoutBtn = find.byKey(
          const ValueKey('mobile-home-layout-btn'),
        );
        expect(mobileLayoutBtn, findsOneWidget);
        expect(find.text('调整布局'), findsOneWidget);
        expect(find.byKey(const ValueKey('home-layout-edit-bar')), findsNothing);
        // State Notes card is visible by default on Mobile Home dashboard
        expect(
          mobileCtrl.prefs.mobileHomeLayout.isHidden(HomeCardId.stateNotes),
          isFalse,
        );
        expect(
          find.byKey(const ValueKey('home-card-state_notes')),
          findsOneWidget,
        );

        // Tap "调整布局" -> enters edit mode, button flips to "完成"
        await tester.tap(mobileLayoutBtn);
        await tester.pumpAndSettle();
        expect(mobileCtrl.workbench.homeLayoutEditing, isTrue);
        expect(
          find.byKey(const ValueKey('home-layout-edit-bar')),
          findsOneWidget,
        );
        expect(find.text('单栏'), findsOneWidget);

        Future<void> scrollToCenter(Finder target) async {
          await Scrollable.ensureVisible(
            tester.element(target),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
        }

        // Move PK card down by 1 -> order swaps pk & subjectiveEffect
        final nextPkBtn = find.byKey(const ValueKey('home-card-next-pk'));
        await scrollToCenter(nextPkBtn);
        await tester.tap(nextPkBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.order.indexOf(HomeCardId.pk),
          greaterThan(
            mobileCtrl.prefs.mobileHomeLayout.order.indexOf(
              HomeCardId.subjectiveEffect,
            ),
          ),
        );

        // Hide usageStats card -> appears in "+ 添加卡片" tray, then restore it
        final hideUsageBtn = find.byKey(
          const ValueKey('home-card-hide-usage_stats'),
        );
        await scrollToCenter(hideUsageBtn);
        await tester.tap(hideUsageBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.isHidden(HomeCardId.usageStats),
          isTrue,
        );
        final addUsageChip = find.byKey(
          const ValueKey('home-layout-add-usage_stats'),
        );
        await scrollToCenter(addUsageChip);
        await tester.tap(addUsageChip);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.isHidden(HomeCardId.usageStats),
          isFalse,
        );

        // Reset restores default order; switching away from Curve exits edit mode
        final resetBtn = find.byKey(const ValueKey('home-layout-reset-btn'));
        await scrollToCenter(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(
          mobileCtrl.prefs.mobileHomeLayout.order.first,
          HomeCardId.pk,
        );
        mobileCtrl.workbench.setMobileTab(MobileTab.records);
        await tester.pumpAndSettle();
        expect(mobileCtrl.workbench.homeLayoutEditing, isFalse);
        expect(mobileLayoutBtn, findsNothing);

        // --- 2. Desktop (1440x900 -> 2-col medium, 1680x900 w/ right closed -> 3-col wide) ---
        tester.view.physicalSize = const Size(1440, 900);
        final deskCtrl = await createSeededTestController(tester, width: 1440);
        addTearDown(deskCtrl.dispose);

        await tester.pumpWidget(
          ValenceScope(
            controller: deskCtrl,
            child: MaterialApp(
              theme: deskCtrl.theme.materialTheme,
              home: const Scaffold(body: ValenceShell()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Medium desktop breakpoint (~756px center): PK & Subjective Effect sit SIDE-BY-SIDE,
        // and Masonry waterfall tucks the 3rd card directly below the shorter top card (no row void!).
        final pkRect = tester.getRect(
          find.byKey(const ValueKey('home-card-pk')),
        );
        final effRect = tester.getRect(
          find.byKey(const ValueKey('home-card-subjective_effect')),
        );
        final usageRect = tester.getRect(
          find.byKey(const ValueKey('home-card-usage_stats')),
        );
        final tolRect = tester.getRect(
          find.byKey(const ValueKey('home-card-tolerance_preview')),
        );
        expect((pkRect.top - effRect.top).abs(), lessThan(2.0));
        expect(effRect.left, greaterThan(pkRect.right));
        final shorterTopBottom = math.min(pkRect.bottom, effRect.bottom);
        expect(usageRect.top, closeTo(shorterTopBottom + 12.0, 2.0));
        // Waterfall staggering: left and right columns flow independently with zero rigid-row gap
        expect(
          (usageRect.top - tolRect.top).abs() > 1.0 ||
              (pkRect.bottom - effRect.bottom).abs() <= 1.0,
          isTrue,
        );

        // Every visible card renders a unified FlatSectionHeader title & meta in normal mode
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-pk')),
            matching: find.text('血药浓度'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-subjective_effect')),
            matching: find.text('主观药效'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-usage_stats')),
            matching: find.text('物质使用分布'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-tolerance_preview')),
            matching: find.text('耐受性预测'),
          ),
          findsOneWidget,
        );
        // State Notes card is also enabled by default on Desktop Home dashboard
        expect(
          deskCtrl.prefs.desktopHomeLayout.isHidden(HomeCardId.stateNotes),
          isFalse,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-card-state_notes')),
            matching: find.text('状态留意'),
          ),
          findsOneWidget,
        );

        // Open desktop layout editor from Curve tab bar action
        final deskLayoutBtn = find.byKey(
          const ValueKey('desktop-home-layout-btn'),
        );
        expect(deskLayoutBtn, findsOneWidget);
        await tester.tap(deskLayoutBtn);
        await tester.pumpAndSettle();
        expect(deskCtrl.workbench.homeLayoutEditing, isTrue);
        expect(find.text('双栏'), findsOneWidget);

        // Resize PK card from half -> full: PK now spans full width above Subjective Effect
        final spanPkBtn = find.byKey(const ValueKey('home-card-span-pk'));
        await tester.tap(spanPkBtn);
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.spanOf(HomeCardId.pk),
          HomeCardSpan.full,
        );
        final pkFullRect = tester.getRect(
          find.byKey(const ValueKey('home-card-pk')),
        );
        final effBelowRect = tester.getRect(
          find.byKey(const ValueKey('home-card-subjective_effect')),
        );
        expect(effBelowRect.top, greaterThan(pkFullRect.bottom - 1.0));

        // Add hidden "当日用药" card onto desktop independently of mobile layout
        final addTodayDesktop = find.byKey(
          const ValueKey('home-layout-add-today_doses'),
        );
        expect(addTodayDesktop, findsOneWidget);
        await tester.tap(addTodayDesktop);
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.isHidden(HomeCardId.todayDoses),
          isFalse,
        );

        // Widen desktop canvas (close right panel at 1680px -> >= 1060px wide 3-col breakpoint!)
        tester.view.physicalSize = const Size(1680, 900);
        deskCtrl.workbench.toggleRightPanel();
        await tester.pumpAndSettle();
        expect(find.text('三栏'), findsOneWidget);

        // Cycle PK span on wide breakpoint: full -> third (1/3)
        await tester.tap(find.byKey(const ValueKey('home-card-span-pk')));
        await tester.pumpAndSettle();
        expect(
          deskCtrl.prefs.desktopHomeLayout.spanOf(HomeCardId.pk),
          HomeCardSpan.third,
        );

        // Finish editing
        await tester.tap(find.byKey(const ValueKey('home-layout-done-btn')));
        await tester.pumpAndSettle();
        expect(deskCtrl.workbench.homeLayoutEditing, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
