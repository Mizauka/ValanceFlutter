import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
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
import 'package:valence_app/ui/widgets/dose_day_timeline_block.dart';
import 'package:valence_app/ui/widgets/home_stats_cards.dart';
import 'package:valence_app/ui/widgets/tolerance_timeline_chart.dart';

Future<ValenceAppController> _createSeededController(
  WidgetTester tester, {
  required double width,
}) async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
  });
  final ctrl = ValenceAppController();
  await tester.runAsync(
    () => ctrl.init(
      loadBundledAssets: false,
      presetDrugs: [
        {
          'drug_id': 'estradiol_valerate',
          'name': 'Estradiol Valerate',
          'zh_name': '戊酸雌二醇',
          'group_id': 'E2',
          'source': 'hrt',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'display_unit': 'pg/mL',
          'molecular_weight': 356.5,
          'parameters': {
            'ka': 0.05,
            'ke': 0.012,
            'vd_per_kg': 1.2,
            'bioavailability': 1.0,
          },
          'routes': [
            {'route': 'injection', 'unit': 'mg'},
            {'route': 'oral', 'unit': 'mg'},
          ],
        },
        {
          'drug_id': 'journal_dxm',
          'name': 'DXM',
          'zh_name': '右美沙芬',
          'group_id': 'DXM',
          'source': 'journal',
          'category': 'Dissociative',
          'ddi_class': 'dxm',
          'model_type': '1-compartment',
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
          'duration_phases': {
            'oral': {
              'onset_h': 0.5,
              'comeup_h': 1.0,
              'peak_h': 3.0,
              'offset_h': 2.5,
              'total_h': 7.0,
            },
          },
        },
      ],
    ),
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);
  ctrl.workbench.updateViewportWidth(width);

  final now = DateTime.now();
  final todayMorning = DateTime(now.year, now.month, now.day, 8, 30);
  final todayNoon = DateTime(now.year, now.month, now.day, 12, 15);
  final twoDaysAgo = DateTime(now.year, now.month, now.day - 2, 10, 0);

  await tester.runAsync(() async {
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-ev-today',
        drugId: 'estradiol_valerate',
        doseAmount: 4.0,
        timestamp: dateTimeToEpochHours(todayMorning),
        route: 'injection',
        inputUnit: 'mg',
      ),
    );
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-dxm-today',
        drugId: 'journal_dxm',
        doseAmount: 150.0,
        timestamp: dateTimeToEpochHours(todayNoon),
        route: 'oral',
        inputUnit: 'mg',
      ),
    );
    await ctrl.engine.addDose(
      DoseRecord(
        doseId: 'd-ev-prev',
        drugId: 'estradiol_valerate',
        doseAmount: 2.0,
        timestamp: dateTimeToEpochHours(twoDaysAgo),
        route: 'oral',
        inputUnit: 'mg',
      ),
    );
  });

  return ctrl;
}

void main() {
  group('Tolerance prediction engine (PK/PD Receptor Downregulation ODE)', () {
    test(
      'excludes HRT, simulates receptor downregulation 1 - R(t), stacked accumulation, exponential recovery, cross-tolerance pooling, and Hill effect attenuation',
      () {
        final hrt = DrugRecord.fromRawJson({
          'drug_id': 'estradiol_valerate',
          'name': 'Estradiol Valerate',
          'source': 'hrt',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'injection', 'unit': 'mg'},
          ],
          'parameters': {'ka': 0.05, 'ke': 0.01},
        });
        final dxm = DrugRecord.fromRawJson({
          'drug_id': 'journal_dxm',
          'name': 'DXM',
          'zh_name': '右美沙芬',
          'category': 'Dissociative',
          'ddi_class': 'dxm',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'oral', 'unit': 'mg'},
          ],
          'parameters': {'ka': 1.0, 'ke': 0.1},
        });
        final ket = DrugRecord.fromRawJson({
          'drug_id': 'journal_ketamine',
          'name': 'Ketamine',
          'zh_name': '氯胺酮',
          'category': 'Dissociative',
          'ddi_class': 'dissociative',
          'model_type': '1-compartment',
          'dose_unit': 'mg',
          'routes': [
            {'route': 'insufflated', 'unit': 'mg'},
          ],
          'parameters': {'ka': 1.0, 'ke': 0.2},
        });

        expect(isToleranceTrackedDrug(hrt), isFalse);
        expect(isToleranceTrackedDrug(dxm), isTrue);

        final drugs = {
          hrt.drugId: hrt,
          dxm.drugId: dxm,
          ket.drugId: ket,
        };

        const t0 = 10000.0;
        final singleDoses = [
          const DoseRecord(
            doseId: '1',
            drugId: 'estradiol_valerate',
            doseAmount: 4.0,
            timestamp: t0,
            route: 'injection',
          ),
          const DoseRecord(
            doseId: '2',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0,
            route: 'oral',
          ),
        ];
        final stackedDoses = [
          ...singleDoses,
          const DoseRecord(
            doseId: '3',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0 + 24.0,
            route: 'oral',
          ),
          const DoseRecord(
            doseId: '4',
            drugId: 'journal_dxm',
            doseAmount: 150.0,
            timestamp: t0 + 48.0,
            route: 'oral',
          ),
        ];

        // 1. Single dose produces realistic partial receptor downregulation (0 < 1-R < 1)
        final afterSingle = computeToleranceStates(
          doses: singleDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 12.0,
        );
        expect(afterSingle.length, 1); // HRT excluded
        final singleState = afterSingle.first;
        expect(singleState.drugId, 'journal_dxm');
        expect(singleState.currentTolerance, greaterThan(0.05));
        expect(singleState.currentTolerance, lessThan(0.8));
        expect(
          singleState.currentReceptorR + singleState.currentTolerance,
          closeTo(1.0, 1e-6),
        );
        expect(
          singleState.ec50Multiplier,
          closeTo(1.0 / singleState.currentReceptorR, 1e-6),
        );
        expect(singleState.curveTimeH.length, greaterThan(20));

        // 2. Stacked repeated dosing accumulates strictly higher tolerance than a single dose
        final afterStacked = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 60.0,
        );
        final stackedState = afterStacked.first;
        expect(
          stackedState.currentTolerance,
          greaterThan(singleState.currentTolerance * 1.5),
        );
        expect(stackedState.ec50Multiplier, greaterThan(singleState.ec50Multiplier));
        // Journal merged bar segments remain intact (1 merged full + 1 trailing half)
        expect(
          stackedState.segments
              .where((s) => s.level == ToleranceBarLevel.full)
              .length,
          1,
        );
        expect(
          stackedState.segments
              .where((s) => s.level == ToleranceBarLevel.half)
              .length,
          1,
        );

        // 3. Exponential recovery: after halfDays (5d) without stimulus, tolerance drops ~50%
        final washoutBaseH = t0 + 48.0 + 48.0; // after acute pulse ends
        final atWashoutBase = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: washoutBaseH,
        ).first.currentTolerance;
        final atHalfLater = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: washoutBaseH + 5.0 * 24.0,
        ).first.currentTolerance;
        expect(atHalfLater / atWashoutBase, closeTo(0.5, 0.08));

        // Long washout clears tolerance below active threshold
        final atLongWashout = computeToleranceStates(
          doses: stackedDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 48.0 + 35.0 * 24.0,
        ).first;
        expect(atLongWashout.currentTolerance, lessThan(0.02));
        expect(atLongWashout.isActive, isFalse);

        // 4. Cross-tolerance pooling: co-dosing Ketamine reduces DXM R(t) further than DXM alone
        final crossDoses = [
          ...stackedDoses,
          const DoseRecord(
            doseId: '5',
            drugId: 'journal_ketamine',
            doseAmount: 50.0,
            timestamp: t0 + 48.0,
            route: 'insufflated',
          ),
        ];
        final crossStates = computeToleranceStates(
          doses: crossDoses,
          resolveDrug: (id) => drugs[id],
          referenceTimeH: t0 + 60.0,
        );
        expect(crossStates.length, 2);
        final dxmWithCross = crossStates.firstWhere(
          (s) => s.drugId == 'journal_dxm',
        );
        expect(
          dxmWithCross.currentTolerance,
          greaterThan(stackedState.currentTolerance),
        );
        expect(dxmWithCross.crossTolerantDrugNames, contains('氯胺酮'));

        // 5. Effect attenuation linkage: E_adj(t) = E_raw(t) * R(t) <= E_raw(t)
        final rawEff = EffectSeries(
          drugId: 'journal_dxm',
          name: 'DXM',
          zhName: '右美沙芬',
          hasExactDuration: true,
          doses: const [],
          timeH: [t0 + 48.0, t0 + 51.0, t0 + 54.0, t0 + 60.0],
          intensity: [0.0, 0.85, 0.70, 0.25],
          rawIntensity: [0.0, 0.85, 0.70, 0.25],
        );
        final adjEffList = applyToleranceToEffectSeries([rawEff], afterStacked);
        final adjEff = adjEffList.first;
        expect(adjEff.rawIntensity, equals(rawEff.rawIntensity));
        expect(adjEff.receptorR.length, equals(rawEff.timeH.length));
        expect(adjEff.intensity[1], lessThan(adjEff.rawIntensity[1]));
        expect(
          adjEff.intensity[1],
          closeTo(adjEff.rawIntensity[1] * adjEff.receptorR[1], 1e-6),
        );
      },
    );
  });

  group('Borderless timeline, DayDetailView, HomeStatsCards & ToleranceDetailView', () {
    testWidgets(
      'mobile history timeline is borderless & continuous across days; edit button edits dose; tapping day opens DayDetailView with PK + Effect + Tolerance; home cards open Stats & Tolerance push pages',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await _createSeededController(tester, width: 390);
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

        // 1. Home page shows borderless DoseDayTimelineBlock + HomeStatsCards (30d usage bar card & tolerance preview card)
        expect(find.byType(CurveWorkspace), findsOneWidget);
        expect(find.byType(HomeStatsCards), findsOneWidget);
        final usageCard = find.byKey(const ValueKey('home-monthly-usage-card'));
        final tolCard = find.byKey(const ValueKey('home-tolerance-card'));
        expect(usageCard, findsOneWidget);
        expect(tolCard, findsOneWidget);

        // Tap 30-day usage preview card -> opens level-2 SubstanceStatsView VlPushPage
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

        final todayBlock = tester.widget<DoseDayTimelineBlock>(todayBlockFinder);
        final prevBlock = tester.widget<DoseDayTimelineBlock>(prevBlockFinder);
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

        final ctrl = await _createSeededController(tester, width: 1280);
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

        final ctrl = await _createSeededController(tester, width: 390);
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

        // 2. DoseDayTimelineBlock rest AnimatedContainer uses alpha-0 bgHover (not black 0x00000000)
        final firstDayBlock = find.byType(DoseDayTimelineBlock).first;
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
