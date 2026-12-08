import 'dart:convert';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/i18n/i18n.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/engine_store.dart';
import 'package:valence_app/state/workbench_store.dart';
import 'package:valence_app/ui/views/curve_workspace.dart';
import 'package:valence_app/ui/views/day_detail_view.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';
import 'package:valence_app/ui/views/plan_editor_view.dart';
import 'package:valence_app/ui/views/timeline/mobile_vertical_timeline_home.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_cards.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_model.dart';
import 'package:valence_app/ui/views/timeline/vertical_timeline_painter.dart';

import '../support/drug_data_test_loader.dart';

List<dynamic> _presetDrugs() => [
  ...loadDrugDataListSync(ValenceDrugAssets.hrtDrugs),
  ...loadDrugDataListSync(ValenceDrugAssets.journalCommon),
  ...loadDrugDataListSync(ValenceDrugAssets.journalPrescription),
];

DisplayDose _makeDose(String id, String drugId, String name, DateTime at) {
  final tsSec = at.millisecondsSinceEpoch / 1000.0;
  return DisplayDose(
    doseId: id,
    drugId: drugId,
    doseAmount: 10.0,
    displayAmount: 10.0,
    displayUnit: 'mg',
    timestamp: tsSec,
    timeH: tsSec / 3600.0,
    routeOfAdministration: 'oral',
    drugName: name,
  );
}

Future<ValenceAppController> _bootSeededTimelineController() async {
  SharedPreferences.setMockInitialValues({
    'valence-app-preferences-v1': jsonEncode({
      'disclaimerAccepted': true,
      'onboardingCompletedVersion': 1,
      'journalDisclaimerAccepted': true,
      'showJournalDrugs': true,
      'journalGroups': ['common', 'prescription'],
    }),
  });
  final ctrl = ValenceAppController();
  await ctrl.init(
    presetDrugs: _presetDrugs(),
    ddiConfigJson: loadBundledDdiConfigJsonSync(),
    loadBundledAssets: false,
  );
  ctrl.locale.setLocale(VlLocalePreference.zhCN);

  final now = DateTime.now();
  final nowH = now.millisecondsSinceEpoch / 3600000.0;

  // Co-administered morning session (within 10 min): Estradiol + Citalopram + Caffeine
  await ctrl.engine.addDose(
    DoseRecord(
      doseId: 'tl-e2-1',
      drugId: 'hrt_e2',
      doseAmount: 2.0,
      timestamp: nowH - 2.0,
      route: 'oral',
      inputUnit: 'mg',
    ),
  );
  await ctrl.engine.addDose(
    DoseRecord(
      doseId: 'tl-cit-1',
      drugId: 'journal_citalopram',
      doseAmount: 20.0,
      timestamp: nowH - 1.9,
      route: 'oral',
      inputUnit: 'mg',
    ),
  );
  await ctrl.engine.addDose(
    DoseRecord(
      doseId: 'tl-caf-1',
      drugId: 'journal_caffeine',
      doseAmount: 150.0,
      timestamp: nowH - 1.85,
      route: 'oral',
      inputUnit: 'mg',
    ),
  );

  // An earlier-day dose to exercise multi-day compact cards on Week zoom
  await ctrl.engine.addDose(
    DoseRecord(
      doseId: 'tl-e2-prev',
      drugId: 'hrt_e2',
      doseAmount: 2.0,
      timestamp: nowH - 36.0,
      route: 'oral',
      inputUnit: 'mg',
    ),
  );

  // Four-quadrant feeling interleaved between sessions
  await ctrl.feelings.addFeeling(
    timeH: nowH - 0.8,
    valence: 0.45,
    arousal: 0.25,
    spread: 0.18,
    tags: const ['focused'],
    note: '思路很清晰',
  );

  // Daily plan with one past slot (already matched by today's dose) and one upcoming slot
  final pastTime = now.subtract(const Duration(hours: 2));
  final futureTime = now.add(const Duration(hours: 2));
  String fmtHm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  final slots = <PlanScheduleSlot>[];
  for (var wd = 1; wd <= 7; wd++) {
    slots.add(
      PlanScheduleSlot(
        id: 'e2-am-$wd',
        weekday: wd,
        time: fmtHm(pastTime),
        doseAmount: 2.0,
      ),
    );
    slots.add(
      PlanScheduleSlot(
        id: 'e2-pm-$wd',
        weekday: wd,
        time: fmtHm(futureTime),
        doseAmount: 2.0,
      ),
    );
  }
  await ctrl.engine.savePlan(
    Plan(
      id: 'plan-daily-e2',
      name: '每日早晚雌二醇',
      description: '',
      createdAt: '2026-12-01T00:00:00Z',
      updatedAt: '2026-12-01T00:00:00Z',
      drugId: 'hrt_e2',
      drugName: 'Estradiol',
      route: 'oral',
      doseUnit: 'mg',
      weekdays: const [1, 2, 3, 4, 5, 6, 7],
      slots: slots,
      reminderEnabled: false,
    ),
  );

  return ctrl;
}

void main() {
  group('Vertical timeline pure-Dart model', () {
    test('groupDosesIntoSessions clusters co-administered doses <=30min on same day and splits separated/cross-day doses', () {
      final d1 = _makeDose('1', 'a', 'A', DateTime(2026, 12, 6, 8, 0));
      final d2 = _makeDose('2', 'b', 'B', DateTime(2026, 12, 6, 8, 12));
      final d3 = _makeDose('3', 'c', 'C', DateTime(2026, 12, 6, 8, 25));
      final d4 = _makeDose('4', 'a', 'A', DateTime(2026, 12, 6, 12, 30));
      final dPrev = _makeDose('5', 'a', 'A', DateTime(2026, 12, 5, 23, 55));

      final groups = groupDosesIntoSessions([d1, d2, d3, d4, dPrev]);
      expect(groups.length, 3);
      expect(groups[0].doses.map((d) => d.doseId), ['4']);
      expect(groups[1].doses.map((d) => d.doseId), ['3', '2', '1']);
      expect(groups[2].doses.map((d) => d.doseId), ['5']);
    });

    test('resolveTimelineCardLayout eliminates overlap deterministically while keeping trueAnchorY intact', () {
      final items = [
        (
          id: 'a',
          anchorEpochH: 100.0,
          trueAnchorY: 120.0,
          estimatedHeight: 80.0,
          anchorColors: const [Color(0xFF0000FF)],
          payload: 'a',
        ),
        (
          id: 'b',
          anchorEpochH: 100.0,
          trueAnchorY: 120.0,
          estimatedHeight: 64.0,
          anchorColors: const [Color(0xFF00FF00)],
          payload: 'b',
        ),
        (
          id: 'c',
          anchorEpochH: 99.9,
          trueAnchorY: 126.0,
          estimatedHeight: 72.0,
          anchorColors: const [Color(0xFFFF0000)],
          payload: 'c',
        ),
      ];

      final placed = resolveTimelineCardLayout<String>(
        items: items,
        minTopY: 16.0,
        verticalGap: 12.0,
      );

      expect(placed.length, 3);
      expect(placed[0].trueAnchorY, 120.0);
      expect(placed[1].trueAnchorY, 120.0);
      expect(placed[2].trueAnchorY, 126.0);
      for (var i = 1; i < placed.length; i++) {
        final prevBottom =
            placed[i - 1].cardTopY + placed[i - 1].estimatedHeight;
        expect(placed[i].cardTopY, greaterThanOrEqualTo(prevBottom + 12.0));
      }
    });

    test('buildTodayPlanItems & findNextScheduledDose match taken slots and roll over cleanly across days', () {
      final now = DateTime(2026, 12, 6, 10, 0); // Sunday (weekday 7)
      final plan = Plan(
        id: 'p1',
        name: 'Daily E2',
        description: '',
        createdAt: '2026-12-01T00:00:00Z',
        updatedAt: '2026-12-01T00:00:00Z',
        drugId: 'hrt_e2',
        drugName: 'Estradiol',
        route: 'oral',
        doseUnit: 'mg',
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        slots: [
          for (var wd = 1; wd <= 7; wd++) ...[
            PlanScheduleSlot(
              id: 'am-$wd',
              weekday: wd,
              time: '08:00',
              doseAmount: 2.0,
            ),
            PlanScheduleSlot(
              id: 'pm-$wd',
              weekday: wd,
              time: '20:00',
              doseAmount: 2.0,
            ),
          ],
        ],
      );
      final morningDose = _makeDose(
        'd-am',
        'hrt_e2',
        'Estradiol',
        DateTime(2026, 12, 6, 8, 5),
      );

      final todayItems = buildTodayPlanItems([plan], [morningDose], now);
      expect(todayItems.length, 2);
      expect(todayItems[0].taken, isTrue);
      expect(todayItems[1].taken, isFalse);

      final next = findNextScheduledDose([plan], [morningDose], now);
      expect(next, isNotNull);
      expect(next!.slot.time, '20:00');
      expect(next.remaining.inHours, 10);

      // Once evening dose is also logged, next dose rolls over to tomorrow 08:00.
      final eveningDose = _makeDose(
        'd-pm',
        'hrt_e2',
        'Estradiol',
        DateTime(2026, 12, 6, 19, 58),
      );
      final nextTomorrow = findNextScheduledDose(
        [plan],
        [morningDose, eveningDose],
        DateTime(2026, 12, 6, 21, 0),
      );
      expect(nextTomorrow, isNotNull);
      expect(nextTomorrow!.slot.time, '08:00');
      expect(nextTomorrow.scheduledAt.day, 7);
    });

    test('buildVerticalCurveTracks normalizes HRT + occupancy + acute cleanly onto 0..1 across all 4 polymorphic modes', () async {
      final ctrl = await _bootSeededTimelineController();
      addTearDown(ctrl.dispose);

      final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
      final combined = buildVerticalCurveTracks(
        ctrl: ctrl,
        mode: TimelineTrackMode.combined,
        nowH: nowH,
        minEpochH: nowH - 48.0,
        maxEpochH: nowH + 6.0,
      );
      final conc = buildVerticalCurveTracks(
        ctrl: ctrl,
        mode: TimelineTrackMode.concentration,
        nowH: nowH,
        minEpochH: nowH - 48.0,
        maxEpochH: nowH + 6.0,
      );
      final occ = buildVerticalCurveTracks(
        ctrl: ctrl,
        mode: TimelineTrackMode.occupancy,
        nowH: nowH,
        minEpochH: nowH - 48.0,
        maxEpochH: nowH + 6.0,
      );
      final eff = buildVerticalCurveTracks(
        ctrl: ctrl,
        mode: TimelineTrackMode.effect,
        nowH: nowH,
        minEpochH: nowH - 48.0,
        maxEpochH: nowH + 6.0,
      );

      // Combined blends HRT PK + SERT occupancy + Caffeine acute effect into 3 normalized tracks
      expect(combined.length, 3);
      for (final tr in [...combined, ...conc, ...occ, ...eff]) {
        expect(tr.currentNorm, inInclusiveRange(0.0, 1.0));
        for (final pt in tr.points) {
          expect(pt.normValue, inInclusiveRange(0.0, 1.0));
        }
      }
      // Concentration mode includes PK series for Estradiol, Citalopram, and Caffeine
      expect(conc.length, greaterThanOrEqualTo(3));
      expect(conc.every((t) => t.id.startsWith('pk-')), isTrue);
      // Occupancy mode isolates steady-state occupancy (Citalopram)
      expect(occ.length, 1);
      expect(occ.first.isOccupancy, isTrue);
      // Effect mode isolates acute effect (Caffeine)
      expect(eff.length, 1);
      expect(eff.first.isOccupancy, isFalse);
    });
  });

  group('Mobile Vertical Timeline Home widget & Settings toggle', () {
    testWidgets(
      'mobile defaults to Vertical Timeline with polymorphic modes, zoom collapse, session/feeling navigation, and Settings toggle to Classic Dashboard',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await tester.runAsync(_bootSeededTimelineController);
        addTearDown(ctrl!.dispose);

        expect(ctrl.prefs.mobileHomeStyle, MobileHomeStyle.timeline);

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // 1. Default mobile Home renders MobileVerticalTimelineHome (not CurveWorkspace),
        // keeps all 4 bottom dock tabs, and shows "功能调整" (not "调整布局") in the top bar.
        expect(find.byType(MobileVerticalTimelineHome), findsOneWidget);
        expect(find.byType(CurveWorkspace), findsNothing);
        expect(
          find.byKey(const ValueKey('mobile-home-layout-btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('mobile-timeline-options-btn')),
          findsOneWidget,
        );
        expect(find.text('功能调整'), findsOneWidget);
        expect(find.byType(VlBottomDock), findsOneWidget);

        // Sticky standard-sized (md) polymorphic capsule + zoom pill + Today's checklist + Session + Feeling + Next dose bar
        final modeCapsuleFinder = find.byKey(
          const ValueKey('timeline-track-mode-capsule'),
        );
        final zoomBtnFinder = find.byKey(
          const ValueKey('timeline-zoom-cycle-btn'),
        );
        expect(modeCapsuleFinder, findsOneWidget);
        expect(zoomBtnFinder, findsOneWidget);
        expect(
          tester
              .widget<VlSegmentedControl<TimelineTrackMode>>(modeCapsuleFinder)
              .size,
          VlSegmentSize.md,
        );
        expect(tester.widget<VlButton>(zoomBtnFinder).size, VlButtonSize.md);
        // Zero manual "Load earlier" button — history extends seamlessly on scroll
        expect(find.textContaining('展开更早'), findsNothing);

        // Verify separated left time gutter & chronological top-to-bottom axis
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        expect(painter.topEpochH, lessThan(painter.bottomEpochH));
        expect(painter.railStartX, greaterThanOrEqualTo(60.0));
        expect(painter.railEndX, greaterThan(painter.railStartX + 40.0));
        expect(painter.cardLeftX, greaterThan(painter.railEndX));
        // Default 1D scale fits ~24h (±12h) cleanly inside one viewport
        expect(painter.pxPerHour, inInclusiveRange(16.0, 36.0));

        // Chronological order: earlier session (-36h) is strictly ABOVE
        // today's session (-2h), which sits naturally at its own timestamp
        // (since its natural Y is below the top sticky rail) while still
        // strictly ABOVE the later feeling (-0.8h).
        final morningSessionCard = find.byKey(
          const ValueKey('tl-card-session-tl-caf-1'),
        );
        final morningCardWidget = tester.widget<TimelineSessionCard>(
          find.descendant(
            of: morningSessionCard,
            matching: find.byType(TimelineSessionCard),
          ),
        );
        expect(morningCardWidget.isDocked, isFalse);
        final prevSessionTop = tester
            .getTopLeft(
              find.byKey(const ValueKey('tl-card-session-tl-e2-prev')),
            )
            .dy;
        final morningSessionTop = tester.getTopLeft(morningSessionCard).dy;
        // Dose cards are top-aligned at their anchor timestamp (`offset 0`),
        // whereas feeling cards are vertically centered on their anchor
        // (`offset 32.25`), so compare true anchor positions chronologically.
        final feelingAnchorY = tester
            .getCenter(find.byType(TimelineFeelingCard))
            .dy;
        expect(prevSessionTop, lessThan(morningSessionTop));
        expect(morningSessionTop, lessThan(feelingAnchorY));

        // Initial viewport auto-centers on `• Now` (scroll offset > 0 so scrolling UP reveals past!)
        final timelineScroll = tester
            .widgetList<SingleChildScrollView>(
              find.descendant(
                of: find.byType(MobileVerticalTimelineHome),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .firstWhere((s) => s.controller != null);
        expect(timelineScroll.controller!.offset, greaterThan(100.0));

        // Horizontal axis scale legend + sticky Now pill + Viewing Axis aligned on Now
        expect(
          find.byKey(const ValueKey('timeline-horizontal-axis-bar')),
          findsOneWidget,
        );
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('timeline-now-sticky-btn')),
          findsOneWidget,
        );
        final viewingAxisInitial = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        expect(viewingAxisInitial.isAlignedWithNow, isTrue);

        // Seamless upward auto-load: scrolling near top prepends earlier hours automatically,
        // separates Viewing Axis from Now, and pins Now button to the bottom (`↓ 现在`)
        final initialTopEpochH = painter.topEpochH;
        timelineScroll.controller!.jumpTo(120.0);
        await tester.pumpAndSettle();
        final painterAfterScrollUp = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        expect(
          painterAfterScrollUp.topEpochH,
          lessThan(initialTopEpochH - 24.0),
        );
        final viewingAxisPast = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        expect(viewingAxisPast.isAlignedWithNow, isFalse);
        expect(find.text('↓ 现在'), findsOneWidget);

        // Scroll far down into future -> Now pill docks to top (`↑ 现在`)
        timelineScroll.controller!.jumpTo(
          timelineScroll.controller!.position.maxScrollExtent,
        );
        await tester.pumpAndSettle();
        expect(find.text('↑ 现在'), findsOneWidget);

        // Tap sticky Now pill -> glides smoothly back so Viewing Axis coincides with Now again
        await tester.tap(find.byKey(const ValueKey('timeline-now-sticky-btn')));
        await tester.pumpAndSettle();
        final viewingAxisReturned = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        expect(viewingAxisReturned.isAlignedWithNow, isTrue);
        expect(find.text('• 现在'), findsOneWidget);

        expect(find.byType(TimelineTodayPlanCard), findsNothing);
        expect(find.byType(TimelineSessionCard), findsWidgets);
        expect(find.byType(TimelineFeelingCard), findsOneWidget);
        // Next-dose countdown replaces the VlDockSheet '记录' title directly
        // (no separate floating next-dose overlay bar above the dock!) and
        // aligns vertically with the 28x28 '+' action circle via even leading.
        final dockSheet = tester.widget<VlDockSheet>(find.byType(VlDockSheet));
        expect(dockSheet.title, contains('，'));
        expect(dockSheet.title, endsWith('后'));
        final dockHeader = find.byKey(const ValueKey('vl-dock-sheet-header'));
        final dockTitleFinder = find.descendant(
          of: dockHeader,
          matching: find.text(dockSheet.title),
        );
        final dockPlusIconFinder = find.descendant(
          of: dockHeader,
          matching: find.byType(VlIcon),
        );
        expect(dockTitleFinder, findsOneWidget);
        final titleDefaultStyle = DefaultTextStyle.of(
          tester.element(dockTitleFinder),
        ).style;
        final titleHeightBehavior = DefaultTextHeightBehavior.of(
          tester.element(dockTitleFinder),
        );
        expect(titleDefaultStyle.height, 1.0);
        expect(
          titleDefaultStyle.leadingDistribution,
          TextLeadingDistribution.even,
        );
        expect(titleHeightBehavior.applyHeightToFirstAscent, isTrue);
        expect(titleHeightBehavior.applyHeightToLastDescent, isTrue);
        expect(
          (tester.getCenter(dockTitleFinder).dy -
                  tester.getCenter(dockPlusIconFinder.first).dy)
              .abs(),
          lessThanOrEqualTo(0.5),
        );

        // Pressing floating VlBottomDock inside VlDockSheet must redirect
        // painting of the single live RenderObject (never duplicating labels)
        // and preserve exact icon-to-label gap even though VlDockSheet's outer
        // DefaultTextStyle sets height: 1.0 for the header title.
        ctrl.prefs.setMobileDockStyle(MobileDockStylePreference.floating);
        await tester.pumpAndSettle();
        final bottomDockFinder = find.byType(VlBottomDock);
        final idleCurveLabel = find.descendant(
          of: bottomDockFinder,
          matching: find.text('曲线'),
        );
        final idleCurveIcon = find
            .descendant(of: bottomDockFinder, matching: find.byType(VlIcon))
            .first;
        final idleIconRo = tester.renderObject<RenderBox>(idleCurveIcon);
        final idleLabelRo = tester.renderObject<RenderBox>(idleCurveLabel);
        final idleIconRect = tester.getRect(idleCurveIcon);
        final idleIconToLabelGap =
            tester.getTopLeft(idleCurveLabel).dy - idleIconRect.bottom;
        final dockPress = await tester.startGesture(
          tester.getCenter(idleCurveLabel),
        );
        await tester.pump(const Duration(milliseconds: 140));
        await tester.pump(const Duration(milliseconds: 140));
        expect(
          find.descendant(
            of: find.byType(VlDockSheet),
            matching: find.text('曲线'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(VlDockSheet),
            matching: find.byType(CompositedTransformFollower),
          ),
          findsOneWidget,
        );
        expect(
          identical(tester.renderObject<RenderBox>(idleCurveIcon), idleIconRo),
          isTrue,
        );
        expect(
          identical(
            tester.renderObject<RenderBox>(idleCurveLabel),
            idleLabelRo,
          ),
          isTrue,
        );
        final pressedIconRect = tester.getRect(idleCurveIcon);
        final pressScale = pressedIconRect.height / idleIconRect.height;
        final pressedIconToLabelGap =
            (tester.getTopLeft(idleCurveLabel).dy - pressedIconRect.bottom) /
            pressScale;
        expect(
          pressedIconToLabelGap,
          closeTo(idleIconToLabelGap, 0.01),
          reason:
              'Pressed bottom dock icon-to-label gap shifted inside VlDockSheet',
        );
        await dockPress.up();
        await tester.pumpAndSettle();
        expect(find.text('今日用药'), findsNothing);
        expect(find.text('思路很清晰'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Switching polymorphic track mode updates dose readouts smoothly
        await tester.tap(find.text('浓度'));
        await tester.pumpAndSettle();
        expect(find.textContaining(RegExp(r'pg/mL|ng/mL|mg/L')), findsWidgets);

        await tester.tap(find.text('占有率'));
        await tester.pumpAndSettle();
        expect(find.textContaining('5-HT'), findsWidgets);

        await tester.tap(find.text('综合'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. Cycling zoom preset (日 -> 3日 -> 周) collapses detail cards into TimelineCompactDayCard
        final zoomBtn = find.byKey(const ValueKey('timeline-zoom-cycle-btn'));
        await tester.tap(zoomBtn); // -> 3日
        await tester.pumpAndSettle();
        expect(find.text('3日'), findsOneWidget);

        await tester.tap(zoomBtn); // -> 周 (compact mode!)
        await tester.pumpAndSettle();
        expect(find.text('周'), findsOneWidget);
        expect(find.byType(TimelineCompactDayCard), findsWidgets);
        expect(find.byType(TimelineSessionCard), findsNothing);

        // Cycle back to 日 (周 -> 月 -> 日)
        await tester.tap(zoomBtn); // -> 月
        await tester.pumpAndSettle();
        await tester.tap(zoomBtn); // -> 日
        await tester.pumpAndSettle();
        expect(find.byType(TimelineSessionCard), findsWidgets);

        // 4. Compact dose card omits redundant '场次' / route / relative-time
        //    clutter; tapping a dose row opens Dose Inspector directly and
        //    long-pressing opens DayDetailView.
        expect(find.text('场次'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(TimelineSessionCard),
            matching: find.textContaining('小时前'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(TimelineSessionCard),
            matching: find.text('口服'),
          ),
          findsNothing,
        );
        // Tapping a dose card pushes DayDetailView (VlPushPage) rather than
        // opening the single-dose edit inspector directly.
        await tester.tap(morningSessionCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.dayDetail);
        expect(find.byType(VlPushPage), findsOneWidget);
        expect(find.byType(DayDetailView), findsOneWidget);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 5. Feeling card sits in the LEFT lane directly over the expanded
        //    curve rail with 100% (`railEndX`) flush to the feeling card's
        //    right edge, while dose cards occupy the RIGHT lane; tapping the
        //    feeling card opens Feeling Inspector directly.
        final feelingCard = find.byType(TimelineFeelingCard).first;
        final doseRect = tester.getRect(morningSessionCard);
        final feelingRect = tester.getRect(feelingCard);
        final tlPainter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final tlCanvasLeft = tester
            .getTopLeft(
              find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is VerticalTimelinePainter,
              ),
            )
            .dx;
        expect(feelingRect.right, lessThan(doseRect.left));
        expect((doseRect.width - feelingRect.width).abs(), lessThan(1.5));
        expect(
          feelingRect.left,
          greaterThan(tlCanvasLeft + tlPainter.railStartX),
        );
        expect(
          feelingRect.right,
          closeTo(tlCanvasLeft + tlPainter.railEndX, 0.5),
        );
        expect(tlPainter.railEndX - tlPainter.railStartX, greaterThan(120.0));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('timeline-horizontal-axis-bar')),
            matching: find.text('50%'),
          ),
          findsOneWidget,
        );
        await tester.tap(feelingCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingDetail);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // 6. Opening Settings lets user toggle to Classic Dashboard and back live
        ctrl.workbench.openSettingsPage(ctrl.locale.locale);
        await tester.pumpAndSettle();
        final homeStyleSeg = find.byKey(
          const ValueKey('settings-mobile-home-style-seg'),
        );
        await Scrollable.ensureVisible(
          tester.element(homeStyleSeg),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        expect(homeStyleSeg, findsOneWidget);

        await tester.tap(find.text('经典仪表盘'));
        await tester.pumpAndSettle();
        expect(ctrl.prefs.mobileHomeStyle, MobileHomeStyle.dashboard);

        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();
        expect(find.byType(CurveWorkspace), findsOneWidget);
        expect(find.byType(MobileVerticalTimelineHome), findsNothing);
        expect(
          find.byKey(const ValueKey('mobile-home-layout-btn')),
          findsOneWidget,
        );

        // Switch back to Vertical Timeline via prefs and confirm instant update
        ctrl.prefs.setMobileHomeStyle(MobileHomeStyle.timeline);
        await tester.pumpAndSettle();
        expect(find.byType(MobileVerticalTimelineHome), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desktop viewport always keeps the classic 3-pane CurveWorkspace regardless of MobileHomeStyle.timeline',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await tester.runAsync(_bootSeededTimelineController);
        addTearDown(ctrl!.dispose);

        expect(ctrl.prefs.mobileHomeStyle, MobileHomeStyle.timeline);
        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        expect(find.byType(CurveWorkspace), findsOneWidget);
        expect(find.byType(MobileVerticalTimelineHome), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    test('selectDockedActiveSessions pins only while natVpY < slotY, releases seamlessly at exact slotY with 0px jump (no Viewing-Axis wall), and cascades independently', () {
      final sOld = TimelineSessionGroup(
        id: 'session-old',
        anchorEpochH: 100.0,
        dayDate: DateTime(2026, 12, 4),
        doses: [_makeDose('old', 'hrt_e2', 'E2', DateTime(2026, 12, 4, 8))],
      );
      final sRecent = TimelineSessionGroup(
        id: 'session-recent',
        anchorEpochH: 130.0,
        dayDate: DateTime(2026, 12, 5),
        doses: [
          _makeDose(
            'rec',
            'journal_citalopram',
            'Cit',
            DateTime(2026, 12, 5, 14),
          ),
        ],
      );
      const unobstructedH = 480.0;
      const stickyTop = 8.0;
      const stackGap = 8.0;

      // 1. While sRecent's natural viewport Y (`+100`) is still strictly ABOVE
      //    its sticky slot (`8 + 102 + 8 = 118`), BOTH stay pinned!
      final bothPinned = selectDockedActiveSessions(
        allSessions: [sOld, sRecent],
        activeSubstanceKeys: const {'hrt_e2', 'journal_citalopram'},
        doseKeysOf: (d) => {d.drugId},
        viewingEpochH: 135.0,
        naturalViewportYOf: (s) => s.id == 'session-recent' ? 100.0 : -460.0,
        estimateHeightOf: (_) => 102.0,
        unobstructedH: unobstructedH,
        stickyTopPad: stickyTop,
        stackGap: stackGap,
      );
      expect(bothPinned.map((d) => d.session.id).toList(), [
        'session-old',
        'session-recent',
      ]);
      expect(bothPinned[0].topY, 8.0);
      expect(bothPinned[1].topY, 118.0);

      // 2. The exact pixel sRecent's natural viewport Y reaches its sticky
      //    slot (`118.0`) — EVEN BEFORE crossing the Viewing Axis (`240.0`) —
      //    sRecent releases seamlessly with 0px jump so it glides naturally
      //    down with scroll, while sOld stays pinned at `8.0`!
      final recentReleasedNaturally = selectDockedActiveSessions(
        allSessions: [sOld, sRecent],
        activeSubstanceKeys: const {'hrt_e2', 'journal_citalopram'},
        doseKeysOf: (d) => {d.drugId},
        viewingEpochH: 135.0,
        naturalViewportYOf: (s) => s.id == 'session-recent' ? 118.0 : -442.0,
        estimateHeightOf: (_) => 102.0,
        unobstructedH: unobstructedH,
        stickyTopPad: stickyTop,
        stackGap: stackGap,
      );
      expect(recentReleasedNaturally.map((d) => d.session.id).toList(), [
        'session-old',
      ]);
      expect(recentReleasedNaturally[0].topY, 8.0);

      // Live active tracking STILL includes BOTH sOld & sRecent while
      // sRecent rides naturally between slotY and the Viewing Axis!
      expect(
        selectLiveActiveSessionIds(
          allSessions: [sOld, sRecent],
          activeSubstanceKeys: const {'hrt_e2', 'journal_citalopram'},
          doseKeysOf: (d) => {d.drugId},
          viewingEpochH: 135.0,
        ),
        containsAll(['session-old', 'session-recent']),
      );

      // 3. Once sOld's natural viewport Y also reaches stickyTop (`8.0`),
      //    sOld releases cleanly too!
      final allReleased = selectDockedActiveSessions(
        allSessions: [sOld, sRecent],
        activeSubstanceKeys: const {'hrt_e2'},
        doseKeysOf: (d) => {d.drugId},
        viewingEpochH: 105.0,
        naturalViewportYOf: (s) => s.id == 'session-recent' ? 620.0 : 8.0,
        estimateHeightOf: (_) => 102.0,
        unobstructedH: unobstructedH,
        stickyTopPad: stickyTop,
        stackGap: stackGap,
      );
      expect(allReleased, isEmpty);

      // 4. Independent bottom-up collision cascade against homed cards at/below
      //    the Viewing Axis (topY >= viewLineY - 24 = 216): a homed card at 218
      //    nudges ONLY sRecent slightly from 118 -> 108 if bottom 220 > 210,
      //    and cascades cleanly to preserve stackGap.
      final pushed = selectDockedActiveSessions(
        allSessions: [sOld, sRecent],
        activeSubstanceKeys: const {'hrt_e2', 'journal_citalopram'},
        doseKeysOf: (d) => {d.drugId},
        viewingEpochH: 148.0,
        naturalViewportYOf: (s) => s.id == 'session-recent' ? -240.0 : -800.0,
        estimateHeightOf: (_) => 102.0,
        unobstructedH: unobstructedH,
        nonSessionVisibleRects: const [(topY: 218.0, bottomY: 280.0)],
        stickyTopPad: stickyTop,
        stackGap: stackGap,
      );
      expect(
        pushed.last.topY + pushed.last.estimatedHeight,
        closeTo(210.0, 0.5),
      );
      expect(
        pushed.first.topY + pushed.first.estimatedHeight + stackGap,
        closeTo(pushed.last.topY, 0.5),
      );

      // 5. Bounded safe zone (`stickyTopPad` + `maxStackBottomY`) keeps every
      //    docked card strictly between the top Status Watch and bottom
      //    Tolerance/Stats cards with zero overlap on either boundary!
      final bounded = selectDockedActiveSessions(
        allSessions: [sOld, sRecent],
        activeSubstanceKeys: const {'hrt_e2', 'journal_citalopram'},
        doseKeysOf: (d) => {d.drugId},
        viewingEpochH: 148.0,
        naturalViewportYOf: (s) => s.id == 'session-recent' ? -240.0 : -800.0,
        estimateHeightOf: (_) => 76.5,
        unobstructedH: unobstructedH,
        stickyTopPad: 72.0,
        stackGap: 6.0,
        maxStackBottomY: 200.0,
      );
      expect(bounded.length, 2);
      expect(bounded.first.topY, greaterThanOrEqualTo(72.0));
      expect(
        bounded.last.topY + bounded.last.estimatedHeight,
        lessThanOrEqualTo(200.01),
      );
    });

    testWidgets(
      'all active-concentration drugs dock their original card smoothly without overlay duplicates or shadow, stream live Viewing Axis data, and home sequentially on scroll-up',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription'],
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;

        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: _presetDrugs(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);
          // Session 1: 48h ago (Estradiol Valerate IM — still active concentration at Now!)
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dock-ev-48h',
              drugId: 'hrt_ev',
              doseAmount: 4.0,
              timestamp: nowH - 48.0,
              route: 'im',
              inputUnit: 'mg',
            ),
          );
          // Session 2: 18h ago (Citalopram — also still active concentration at Now!)
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dock-cit-18h',
              drugId: 'journal_citalopram',
              doseAmount: 20.0,
              timestamp: nowH - 18.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
        });

        // Verify arbitrary-time readout gives distinct values at dosing time vs Now
        final citDose = ctrl.engine.doses.firstWhere(
          (d) => d.doseId == 'dock-cit-18h',
        );
        final evDose = ctrl.engine.doses.firstWhere(
          (d) => d.doseId == 'dock-ev-48h',
        );
        final readoutAtDose = resolveDoseCardReadout(
          dose: citDose,
          ctrl: ctrl,
          mode: TimelineTrackMode.concentration,
          evalEpochH: citDose.timeH,
          defaultColor: const Color(0xFF00AAFF),
        );
        final readoutAtNow = resolveDoseCardReadout(
          dose: citDose,
          ctrl: ctrl,
          mode: TimelineTrackMode.concentration,
          evalEpochH: nowH,
          defaultColor: const Color(0xFF00AAFF),
        );
        expect(readoutAtDose.statusLabel, isNot(readoutAtNow.statusLabel));

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // 1. Single-instance continuity: exactly 2 TimelineSessionCard widgets total
        //    (NO separate overlay duplicate!), and ZERO boxShadow on any card.
        final allSessionCards = tester
            .widgetList<TimelineSessionCard>(find.byType(TimelineSessionCard))
            .toList();
        expect(allSessionCards.length, 2);
        for (final c
            in find
                .descendant(
                  of: find.byType(TimelineSessionCard),
                  matching: find.byType(Container),
                )
                .evaluate()) {
          final dec = (c.widget as Container).decoration;
          if (dec is BoxDecoration) {
            expect(dec.boxShadow, isNull);
          }
        }

        // BOTH active-concentration substances (EV 48h ago & Citalopram 18h ago)
        // are docked sequentially at top showing live `实时 · 现在` data!
        final evCardFinder = find.byKey(
          const ValueKey('tl-card-session-dock-ev-48h'),
        );
        final citCardFinder = find.byKey(
          const ValueKey('tl-card-session-dock-cit-18h'),
        );
        expect(evCardFinder, findsOneWidget);
        expect(citCardFinder, findsOneWidget);

        TimelineSessionCard sessionWidgetOf(Finder f) => tester.widget(
          find.descendant(of: f, matching: find.byType(TimelineSessionCard)),
        );
        expect(sessionWidgetOf(evCardFinder).isDocked, isTrue);
        expect(sessionWidgetOf(citCardFinder).isDocked, isTrue);
        // Docked cards keep the exact same hairline top border as homed cards
        // (no blue `secondary.base` top accent strip!).
        final dockedEvBox = tester.widget<Container>(
          find
              .descendant(of: evCardFinder, matching: find.byType(Container))
              .first,
        );
        final dockedEvBorder =
            (dockedEvBox.decoration as BoxDecoration).border as Border;
        expect(dockedEvBorder.top.width, 1.0);
        expect(dockedEvBorder.top.color, dockedEvBorder.bottom.color);
        expect(
          tester.getTopLeft(evCardFinder).dy,
          lessThan(tester.getTopLeft(citCardFinder).dy),
        );
        expect(tester.getSize(evCardFinder).height, closeTo(64.5, 0.5));
        expect(tester.getSize(citCardFinder).height, closeTo(64.5, 0.5));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('timeline-horizontal-axis-bar')),
            matching: find.text('实时 · 现在'),
          ),
          findsOneWidget,
        );

        // With no active notices at Now, Status Watch auto-hides cleanly.
        expect(
          find.byKey(const ValueKey('timeline-floating-state-notes')),
          findsNothing,
        );

        // 2. Scroll UP while Citalopram's natural Y is STILL above its sticky
        //    slot (`slotY = 80.5` when Status Watch is hidden, so `natY = 55px`)
        //    -> BOTH cards stay pinned cleanly!
        final timelineScroll = tester
            .widgetList<SingleChildScrollView>(
              find.descendant(
                of: find.byType(MobileVerticalTimelineHome),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .firstWhere((s) => s.controller != null);
        final viewAxis = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        final viewLineY = viewAxis.viewLineY;
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final citNatCanvasY =
            16.0 + (citDose.timeH - painter.topEpochH) * painter.pxPerHour;
        // Put Cit's natural viewport Y at `55.0` (`< 80.5` Slot 1!) -> STILL docked!
        timelineScroll.controller!.jumpTo(
          (citNatCanvasY - 55.0).clamp(0.0, 5000.0),
        );
        await tester.pumpAndSettle();
        expect(sessionWidgetOf(citCardFinder).isDocked, isTrue);
        expect(sessionWidgetOf(evCardFinder).isDocked, isTrue);

        // 3a. Scroll UP smoothly past Citalopram's sticky slot (`natY = 185px`,
        //     STILL ABOVE the center Viewing Axis `viewLineY`!) ->
        //     Cit releases naturally at `149.0` with 0px jump and glides down
        //     at 1:1 scroll velocity (Viewing Axis is NOT a teleporting wall!),
        //     while EV stays pinned at `78.5`!
        final viewingAxisPaintFinder = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is TimelineViewingAxisPainter,
        );
        final viewportTopScreenY = tester.getTopLeft(viewingAxisPaintFinder).dy;
        final viewAxisScreenY = viewportTopScreenY + viewLineY;

        timelineScroll.controller!.jumpTo(
          (citNatCanvasY - 185.0).clamp(0.0, 5000.0),
        );
        await tester.pumpAndSettle();
        expect(sessionWidgetOf(citCardFinder).isDocked, isFalse);
        expect(sessionWidgetOf(evCardFinder).isDocked, isTrue);
        final citScreenYBeforeAxis = tester.getTopLeft(citCardFinder).dy;
        expect(citScreenYBeforeAxis, closeTo(viewportTopScreenY + 185.0, 2.0));
        expect(citScreenYBeforeAxis, lessThan(viewAxisScreenY));

        // 3b. Keep scrolling UP right across the Viewing Axis (+0.1h -> -0.15h):
        //     Cit moves smoothly by exact 1:1 scroll distance with ZERO jump!
        final citBeforeCanvasY =
            16.0 +
            ((citDose.timeH - 0.15) - painter.topEpochH) * painter.pxPerHour;
        final prevOffset = timelineScroll.controller!.offset;
        final nextOffset = (citBeforeCanvasY - viewLineY).clamp(0.0, 5000.0);
        final scrollDelta = prevOffset - nextOffset;
        timelineScroll.controller!.jumpTo(nextOffset);
        await tester.pumpAndSettle();

        expect(sessionWidgetOf(citCardFinder).isDocked, isFalse);
        expect(sessionWidgetOf(evCardFinder).isDocked, isTrue);
        final citScreenYAfterAxis = tester.getTopLeft(citCardFinder).dy;
        expect(
          citScreenYAfterAxis - citScreenYBeforeAxis,
          closeTo(scrollDelta, 2.0),
        );
        expect(
          citScreenYAfterAxis,
          greaterThanOrEqualTo(viewAxisScreenY - 1.0),
        );

        // Layer isolation: heavy VerticalTimelinePainter paints static background
        // only (`paintLinksInline == false`), paired with featherweight
        // TimelineStaticLinksPainter, both isolated in RepaintBoundary layers.
        expect(painter.paintLinksInline, isFalse);
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is TimelineStaticLinksPainter,
          ),
          findsOneWidget,
        );

        // Mid-flight scroll reversal (released -> re-docked -> released) glides
        // smoothly with zero exceptions and exact final state.
        timelineScroll.controller!.jumpTo(
          (citNatCanvasY - 55.0).clamp(0.0, 5000.0),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(sessionWidgetOf(citCardFinder).isDocked, isTrue);
        timelineScroll.controller!.jumpTo(nextOffset);
        await tester.pumpAndSettle();
        expect(sessionWidgetOf(citCardFinder).isDocked, isFalse);
        expect(
          tester.getTopLeft(citCardFinder).dy,
          greaterThanOrEqualTo(viewAxisScreenY - 1.0),
        );

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('timeline-horizontal-axis-bar')),
            matching: find.textContaining('观察轴'),
          ),
          findsOneWidget,
        );

        // 4a. Scroll UP while EV's natural Y is still above Slot 0
        //     (`natY = -20px < 10.0` when Status Watch is hidden) -> EV stays pinned cleanly!
        final painterBeforeEv = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final evNatCanvasY =
            16.0 +
            (evDose.timeH - painterBeforeEv.topEpochH) *
                painterBeforeEv.pxPerHour;
        timelineScroll.controller!.jumpTo(
          (evNatCanvasY + 20.0).clamp(0.0, 5000.0),
        );
        await tester.pumpAndSettle();
        expect(sessionWidgetOf(evCardFinder).isDocked, isTrue);

        // 4b. Scroll UP past Slot 0 (`natY = 120px > 10.0`) -> EV releases
        //     smoothly onto its natural scroll coordinate!
        final painterNow = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final evNatCanvasYNow =
            16.0 + (evDose.timeH - painterNow.topEpochH) * painterNow.pxPerHour;
        timelineScroll.controller!.jumpTo(
          (evNatCanvasYNow - 120.0).clamp(0.0, 5000.0),
        );
        await tester.pumpAndSettle();

        expect(sessionWidgetOf(evCardFinder).isDocked, isFalse);
        expect(
          tester.getTopLeft(evCardFinder).dy,
          closeTo(viewportTopScreenY + 120.0, 2.0),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ValenceBootstrapApp boots directly without blank deferFirstFrame hang and absorption-window guard prevents premature homing even under a large historical peak',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription', 'china_class2'],
          }),
          'valence_doses_json': jsonEncode({
            'weight': 60.0,
            'events': [
              // Large historical dose 30 days ago (creates high all-time peak)
              {
                'id': 'hist-ev-30d',
                'timeH': nowH - 24.0 * 30.0,
                'doseMG': 12.0,
                'route': 'injection',
                'extras': {'drug_id': 'hrt_ev', 'input_unit': 'mg'},
              },
              // Smaller recent dose 130h ago (beyond initial 120h span -> exercises auto-extend!)
              {
                'id': 'recent-ev-130h',
                'timeH': nowH - 130.0,
                'doseMG': 3.0,
                'route': 'injection',
                'extras': {'drug_id': 'hrt_ev', 'input_unit': 'mg'},
              },
            ],
          }),
        });

        await tester.pumpWidget(const ValenceBootstrapApp());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        // App must boot cleanly straight into MobileVerticalTimelineHome without
        // requiring manual clicks or hot reloads.
        expect(find.byType(MobileVerticalTimelineHome), findsOneWidget);
        final evCard = find.byKey(
          const ValueKey('tl-card-session-recent-ev-130h'),
        );
        expect(evCard, findsOneWidget);
        TimelineSessionCard cardWidget() => tester.widget(
          find.descendant(
            of: evCard,
            matching: find.byType(TimelineSessionCard),
          ),
        );
        expect(cardWidget().isDocked, isTrue);

        // Trigger upward auto-extend by scrolling near top of initial 120h span:
        // the 130h-ago EV card MUST remain docked across the auto-extend shift!
        final scrollView = tester
            .widgetList<SingleChildScrollView>(
              find.descendant(
                of: find.byType(MobileVerticalTimelineHome),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .firstWhere((s) => s.controller != null);
        scrollView.controller!.jumpTo(200.0);
        await tester.pumpAndSettle();
        expect(cardWidget().isDocked, isTrue);

        // Scroll UP while 130h-ago EV's natural viewport Y is still above
        // Slot 0 (`natY = -20px < 10.0` when Status Watch is hidden), dwarfed
        // by the 30-day-old 12mg peak -> absorption-window guard keeps EV pinned cleanly!
        final viewAxis = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        final painterExt = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final recentEvH = nowH - 130.0;
        final evNatCanvasY =
            16.0 + (recentEvH - painterExt.topEpochH) * painterExt.pxPerHour;
        scrollView.controller!.jumpTo(
          (evNatCanvasY + 20.0).clamp(0.0, 10000.0),
        );
        await tester.pumpAndSettle();
        expect(cardWidget().isDocked, isTrue);

        // Scroll UP strictly past Slot 0 and across the Viewing Axis (-0.2h) ->
        // EV glides naturally downward onto its timeline slot with zero jump!
        final painterFinal = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final evBeforeCanvasY =
            16.0 +
            ((recentEvH - 0.2) - painterFinal.topEpochH) *
                painterFinal.pxPerHour;
        scrollView.controller!.jumpTo(
          (evBeforeCanvasY - viewAxis.viewLineY).clamp(0.0, 10000.0),
        );
        await tester.pumpAndSettle();
        expect(cardWidget().isDocked, isFalse);
        final axisPaint = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is TimelineViewingAxisPainter,
        );
        expect(
          tester.getTopLeft(evCard).dy,
          greaterThanOrEqualTo(
            tester.getTopLeft(axisPaint).dy + viewAxis.viewLineY - 1.0,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'dual half-width lanes keep dose & feeling cards identical compact size and inserting a feeling causes zero jump in left-lane dose cards',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription'],
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;

        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: _presetDrugs(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'dual-e2-1',
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: nowH - 6.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
          await ctrl.feelings.addFeeling(
            timeH: nowH - 3.0,
            valence: 0.4,
            arousal: 0.2,
            spread: 0.15,
            tags: const ['calm'],
            note: '状态平稳',
          );
        });

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // Without any scheduled plan, VlDockSheet falls back to default '记录'
        final dockSheet = tester.widget<VlDockSheet>(find.byType(VlDockSheet));
        expect(dockSheet.title, '记录');

        final doseCard = find.byKey(
          const ValueKey('tl-card-session-dual-e2-1'),
        );
        final feelingCard = find.byType(TimelineFeelingCard).first;
        final doseRect = tester.getRect(doseCard);
        final feelingRect = tester.getRect(feelingCard);
        final tlPainter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final tlCanvasLeft = tester
            .getTopLeft(
              find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is VerticalTimelinePainter,
              ),
            )
            .dx;

        // Equal half-width lanes: feeling on LEFT covering curve rail up to
        // exact 100% (`railEndX`), dose on RIGHT with zero overlap!
        expect(feelingRect.right, lessThan(doseRect.left));
        expect((doseRect.width - feelingRect.width).abs(), lessThan(1.5));
        expect(
          feelingRect.right,
          closeTo(tlCanvasLeft + tlPainter.railEndX, 0.5),
        );
        // Default dose card height matches feeling card height (`64.5px`),
        // with large readable typography and translucent surfaces over curves.
        expect(doseRect.height, closeTo(64.5, 0.5));
        expect(feelingRect.height, closeTo(64.5, 0.5));
        expect(doseRect.height, closeTo(feelingRect.height, 0.5));
        final doseContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(TimelineSessionCard),
                matching: find.byType(Container),
              )
              .first,
        );
        final feelingContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(TimelineFeelingCard),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          ((doseContainer.decoration as BoxDecoration).color!.a),
          lessThan(0.85),
        );
        expect(
          ((feelingContainer.decoration as BoxDecoration).color!.a),
          lessThan(0.85),
        );
        final doseTitleText = tester.widget<Text>(
          find
              .descendant(
                of: find.byType(TimelineSessionCard),
                matching: find.byType(Text),
              )
              .first,
        );
        final feelingTitleText = tester.widget<Text>(
          find
              .descendant(
                of: find.byType(TimelineFeelingCard),
                matching: find.byType(Text),
              )
              .first,
        );
        expect(doseTitleText.style?.fontSize, greaterThanOrEqualTo(15.0));
        expect(feelingTitleText.style?.fontSize, greaterThanOrEqualTo(15.0));

        // Top floating Status Watch & bottom Tolerance card in the dose lane:
        // Tolerance card matches feeling card height (`64.5px`) and dose lane
        // width, strictly avoided by dose cards (no 30d stats card!).
        final stateNotesFinder = find.byKey(
          const ValueKey('timeline-floating-state-notes'),
        );
        final tolCardFinder = find.byKey(
          const ValueKey('timeline-bottom-tolerance-card'),
        );
        expect(stateNotesFinder, findsOneWidget);
        expect(tolCardFinder, findsOneWidget);
        expect(
          find.byKey(const ValueKey('timeline-bottom-stats-card')),
          findsNothing,
        );

        final stateNotesRect = tester.getRect(stateNotesFinder);
        final tolRect = tester.getRect(tolCardFinder);
        expect(stateNotesRect.height, closeTo(feelingRect.height, 0.5));
        expect(doseRect.top, greaterThanOrEqualTo(stateNotesRect.bottom - 0.5));
        expect(doseRect.bottom, lessThanOrEqualTo(tolRect.top + 0.5));
        expect(tolRect.left, closeTo(doseRect.left, 0.5));
        expect(tolRect.width, closeTo(doseRect.width, 0.5));
        expect(tolRect.height, closeTo(feelingRect.height, 0.5));

        // Zero redundant metadata clutter inside compact cards
        expect(find.text('场次'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(TimelineSessionCard),
            matching: find.textContaining(RegExp(r'口服|小时前|分钟前|刚刚')),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(TimelineFeelingCard),
            matching: find.textContaining(RegExp(r'小时前|分钟前|刚刚')),
          ),
          findsNothing,
        );

        // Insert a brand-new feeling right near the active viewing window:
        // left-lane dose card MUST NOT jump by even 0.1px on frame 1 or after settle!
        final doseTopBefore = doseRect.top;
        await tester.runAsync(
          () => ctrl.feelings.addFeeling(
            timeH: nowH - 0.5,
            valence: -0.2,
            arousal: 0.5,
            spread: 0.22,
            tags: const ['focused'],
            note: '新插入感受',
          ),
        );
        await tester.pump();
        expect(tester.getTopLeft(doseCard).dy, closeTo(doseTopBefore, 0.01));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(doseCard).dy, closeTo(doseTopBefore, 0.01));

        // Both feeling cards sit cleanly in the right half-width lane with zero overlap
        final allFeelings = find.byType(TimelineFeelingCard);
        expect(allFeelings, findsNWidgets(2));
        final f0 = tester.getRect(allFeelings.at(0));
        final f1 = tester.getRect(allFeelings.at(1));
        expect(f0.left, closeTo(feelingRect.left, 0.5));
        expect(f1.left, closeTo(feelingRect.left, 0.5));
        expect(f0.bottom <= f1.top || f1.bottom <= f0.top, isTrue);

        // Tapping bottom Tolerance card opens Tolerance detail push page
        await tester.tap(tolCardFinder);
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.toleranceDetail,
        );
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();

        // Top-right "功能调整" button opens VlPushPage where user can toggle
        // 状态留意 and 耐药卡片 cleanly off and free vertical space.
        await tester.tap(
          find.byKey(const ValueKey('mobile-timeline-options-btn')),
        );
        await tester.pumpAndSettle();
        expect(
          ctrl.workbench.mobileSheet?.kind,
          MobileSheetKind.timelineOptions,
        );
        expect(find.text('时间轴功能调整'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('timeline-opt-stats-switch')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const ValueKey('timeline-opt-state-notes-switch')),
        );
        await tester.tap(
          find.byKey(const ValueKey('timeline-opt-tolerance-switch')),
        );
        await tester.pumpAndSettle();
        expect(ctrl.prefs.timelineShowStateNotes, isFalse);
        expect(ctrl.prefs.timelineShowToleranceCard, isFalse);

        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();
        expect(stateNotesFinder, findsNothing);
        expect(tolCardFinder, findsNothing);
        // With Status Watch hidden, docked dose card moves upward cleanly!
        expect(tester.getTopLeft(doseCard).dy, lessThan(doseTopBefore));
        expect(tester.takeException(), isNull);
      },
    );

    test('selectDockedActiveSessions progressively compresses density tiers full (64.5px) -> noBar (50.5px) -> minimal (34.5px)', () {
      final sessions = [
        for (var i = 0; i < 5; i++)
          TimelineSessionGroup(
            id: 'session-d$i',
            anchorEpochH: 100.0 + i * 2.0,
            dayDate: DateTime(2026, 12, 5),
            doses: [
              _makeDose(
                'd$i',
                'drug_$i',
                'Drug $i',
                DateTime(2026, 12, 5, 8 + i * 2),
              ),
            ],
          ),
      ];
      final activeKeys = {for (var i = 0; i < 5; i++) 'drug_$i'};

      List<TimelineDockedSession> runWithFloor(double floorY) =>
          selectDockedActiveSessions(
            allSessions: sessions,
            activeSubstanceKeys: activeKeys,
            doseKeysOf: (d) => {d.drugId},
            viewingEpochH: 120.0,
            naturalViewportYOf: (_) => -200.0,
            estimateHeightOf: (s) =>
                TimelineSessionCard.estimateHeight(s.doses.length),
            estimateHeightForDensity: (s, density) =>
                TimelineSessionCard.estimateHeight(
                  s.doses.length,
                  density: density,
                ),
            unobstructedH: 560.0,
            stickyTopPad: 78.5,
            stackGap: 6.0,
            maxStackBottomY: floorY,
          );

      // 1. Plenty of room (`avail = 361.5px >= 346.5px`) -> full (`64.5px`, matches feeling card!)
      final full = runWithFloor(440.0);
      expect(full.length, 5);
      expect(
        full.every((d) => d.density == TimelineDoseCardDensity.full),
        isTrue,
      );
      expect(
        full.first.estimatedHeight,
        closeTo(TimelineFeelingCard.cardHeight, 0.01),
      );
      expect(
        full.last.topY + full.last.estimatedHeight,
        lessThanOrEqualTo(440.0),
      );

      // 2. Moderate crowding (`avail = 281.5px`) -> noBar (`50.5px`)
      final noBar = runWithFloor(360.0);
      expect(noBar.length, 5);
      expect(
        noBar.every((d) => d.density == TimelineDoseCardDensity.noBar),
        isTrue,
      );
      expect(noBar.first.estimatedHeight, closeTo(50.5, 0.01));
      expect(
        noBar.last.topY + noBar.last.estimatedHeight,
        lessThanOrEqualTo(360.0),
      );

      // 3. Heavy crowding (`avail = 201.5px`) -> minimal (`34.5px`)
      final minimal = runWithFloor(280.0);
      expect(minimal.length, 5);
      expect(
        minimal.every((d) => d.density == TimelineDoseCardDensity.minimal),
        isTrue,
      );
      expect(minimal.first.estimatedHeight, closeTo(34.5, 0.01));
      expect(
        minimal.last.topY + minimal.last.estimatedHeight,
        lessThanOrEqualTo(280.0),
      );
      for (var i = 1; i < minimal.length; i++) {
        expect(
          minimal[i].topY,
          greaterThanOrEqualTo(
            minimal[i - 1].topY + minimal[i - 1].estimatedHeight,
          ),
        );
      }
    });

    testWidgets(
      'Status Watch matches feeling card height, animates floating expansion over dose cards without squeezing them, and dims entire chart behind a solid scrim strictly underneath Status Watch',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription'],
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;

        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: _presetDrugs(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'sw-e2',
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: nowH - 4.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'sw-caf',
              drugId: 'journal_caffeine',
              doseAmount: 220.0,
              timestamp: nowH - 1.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
          // Log high-arousal distressed somatic feeling so deterministic advice
          // engine emits multiple rich advice items for Status Watch expansion.
          await ctrl.feelings.addFeeling(
            timeH: nowH - 0.5,
            valence: -0.45,
            arousal: 0.65,
            spread: 0.55,
            tags: const ['palpitations', 'headache'],
            note: '心悸偏明显',
          );
        });
        expect(ctrl.feelings.advice.length, greaterThanOrEqualTo(2));

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        final stateNotesFinder = find.byKey(
          const ValueKey('timeline-floating-state-notes'),
        );
        final scrimFinder = find.byKey(
          const ValueKey('timeline-state-notes-scrim'),
        );
        final axisBarFinder = find.byKey(
          const ValueKey('timeline-horizontal-axis-bar'),
        );
        final tolCardFinder = find.byKey(
          const ValueKey('timeline-bottom-tolerance-card'),
        );
        final doseCardFinder = find.byKey(
          const ValueKey('tl-card-session-sw-e2'),
        );
        final feelingCardFinder = find.byType(TimelineFeelingCard).first;

        final collapsedRect = tester.getRect(stateNotesFinder);
        final feelingRect = tester.getRect(feelingCardFinder);
        final doseTopBefore = tester.getTopLeft(doseCardFinder).dy;
        final primaryTitleFinder = find.byKey(
          const ValueKey('timeline-state-notes-primary-title'),
        );
        final primaryBodyFinder = find.byKey(
          const ValueKey('timeline-state-notes-primary-body'),
        );
        final collapsedTitlePos = tester.getTopLeft(primaryTitleFinder);
        final collapsedBodyPos = tester.getTopLeft(primaryBodyFinder);
        final collapsedTitleStyle = tester
            .widget<Text>(primaryTitleFinder)
            .style!;
        final collapsedBodyStyle = tester
            .widget<Text>(primaryBodyFinder)
            .style!;
        // Typography matches classic dashboard VlCalloutBanner (`fontSm` / `fontXs` = 16.0 on phone)
        expect(collapsedTitleStyle.fontSize, 16.0);
        expect(collapsedBodyStyle.fontSize, 16.0);

        // 1. Collapsed Status Watch matches feeling card height (`64.5px`)
        //    and scrim starts fully invisible (`opacity == 0.0`).
        expect(collapsedRect.height, closeTo(feelingRect.height, 0.5));
        expect(collapsedRect.height, closeTo(64.5, 0.5));
        final scrimOpacityBefore = tester.widget<AnimatedOpacity>(
          find.descendant(
            of: scrimFinder,
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(scrimOpacityBefore.opacity, 0.0);

        // 2. Tap Status Watch -> smoothly animates open, floats ABOVE dose
        //    cards with 0.0px squeeze, and fades in the full-chart solid scrim
        //    strictly underneath Status Watch.
        await tester.tap(stateNotesFinder);
        await tester.pump(const Duration(milliseconds: 90));
        // Mid-animation height is strictly growing without moving dose card!
        expect(
          tester.getTopLeft(doseCardFinder).dy,
          closeTo(doseTopBefore, 0.01),
        );
        await tester.pumpAndSettle();

        final expandedRect = tester.getRect(stateNotesFinder);
        expect(expandedRect.height, greaterThan(collapsedRect.height + 40.0));
        expect(expandedRect.bottom, greaterThan(doseTopBefore));
        expect(
          tester.getTopLeft(doseCardFinder).dy,
          closeTo(doseTopBefore, 0.01),
        );
        // Inline title & first body line coordinates MUST stay pixel-identical
        // between collapsed and expanded states (0.0px margin/font shift).
        final expandedTitlePos = tester.getTopLeft(primaryTitleFinder);
        final expandedBodyPos = tester.getTopLeft(primaryBodyFinder);
        expect(expandedTitlePos.dx, closeTo(collapsedTitlePos.dx, 0.05));
        expect(expandedTitlePos.dy, closeTo(collapsedTitlePos.dy, 0.05));
        expect(expandedBodyPos.dx, closeTo(collapsedBodyPos.dx, 0.05));
        expect(expandedBodyPos.dy, closeTo(collapsedBodyPos.dy, 0.05));

        // Expanded multi-card Status Watch must NOT paint an opaque ColoredBox
        // behind the 6px inter-card gap so the dark scrim shows cleanly through.
        expect(
          find.descendant(
            of: stateNotesFinder,
            matching: find.byType(ColoredBox),
          ),
          findsNothing,
        );

        final scrimOpacityAfter = tester.widget<AnimatedOpacity>(
          find.descendant(
            of: scrimFinder,
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(scrimOpacityAfter.opacity, 1.0);
        final scrimBox = tester.widget<ColoredBox>(
          find.descendant(of: scrimFinder, matching: find.byType(ColoredBox)),
        );
        expect(scrimBox.color.a, greaterThan(0.3));

        // Scrim covers the entire timeline chart (axis bar -> tolerance card)
        final scrimRect = tester.getRect(scrimFinder);
        final axisRect = tester.getRect(axisBarFinder);
        final tolRect = tester.getRect(tolCardFinder);
        expect(scrimRect.top, lessThanOrEqualTo(axisRect.top + 0.5));
        expect(scrimRect.bottom, greaterThanOrEqualTo(tolRect.bottom - 0.5));

        // Paint order check: Status Watch is strictly AFTER the scrim in its
        // shared parent Stack so Status Watch sits ABOVE the solid dim overlay.
        final sharedStack = tester.widget<Stack>(
          find
              .ancestor(of: stateNotesFinder, matching: find.byType(Stack))
              .first,
        );
        final scrimIdx = sharedStack.children.indexWhere(
          (w) =>
              w is Positioned &&
              w.child is IgnorePointer &&
              (w.child as IgnorePointer).child is GestureDetector &&
              ((w.child as IgnorePointer).child as GestureDetector).key ==
                  const ValueKey('timeline-state-notes-scrim'),
        );
        final notesIdx = sharedStack.children.indexWhere(
          (w) => w.key == const ValueKey('timeline-floating-state-notes'),
        );
        expect(scrimIdx, greaterThanOrEqualTo(0));
        expect(notesIdx, greaterThan(scrimIdx));

        // 3. Tapping the solid scrim outside Status Watch collapses it smoothly
        //    back to `64.5px` while keeping dose card completely stationary.
        await tester.tapAt(Offset(scrimRect.center.dx, tolRect.center.dy));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(stateNotesFinder).height,
          closeTo(collapsedRect.height, 0.5),
        );
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.descendant(
                  of: scrimFinder,
                  matching: find.byType(AnimatedOpacity),
                ),
              )
              .opacity,
          0.0,
        );
        expect(
          tester.getTopLeft(doseCardFinder).dy,
          closeTo(doseTopBefore, 0.01),
        );

        // 4. Clearing all active notices auto-hides Status Watch cleanly even
        //    while `timelineShowStateNotes` remains enabled.
        await tester.runAsync(
          () => ctrl.feelings.deleteFeeling(ctrl.feelings.entries.first.id),
        );
        await tester.pumpAndSettle();
        expect(ctrl.prefs.timelineShowStateNotes, isTrue);
        expect(ctrl.feelings.advice, isEmpty);
        expect(stateNotesFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'docked dose cards start at feeling-card height (64.5px) and smoothly animate height across full -> noBar -> minimal as active drugs crowd the safe zone',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription'],
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;

        final chosenDrugs = <DrugRecord>[];
        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: _presetDrugs(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);

          // Pick 12+ distinct-group long-acting oral drugs from prescription &
          // HRT datasets so every session stays active 12h..55h post-dose and
          // sits cleanly above the top sticky rail at Now.
          final rxIds = <String>{
            for (final raw in loadDrugDataListSync(
              ValenceDrugAssets.journalPrescription,
            ))
              if (raw is Map && raw['drug_id'] is String)
                raw['drug_id'] as String,
          };
          final prioritized = [
            ...ctrl.engine.allDrugs.where((d) => rxIds.contains(d.drugId)),
            ...ctrl.engine.allDrugs.where((d) => d.drugId.startsWith('hrt_')),
          ];
          final seenGroups = <String>{};
          for (final d in prioritized) {
            final hasOral = d.routes.any((r) => r.route == 'oral');
            if (!hasOral) continue;
            final groupKey = resolveDrugGroupId(d).toLowerCase();
            if (seenGroups.add(groupKey)) {
              chosenDrugs.add(d);
              if (chosenDrugs.length >= 14) break;
            }
          }
        });
        expect(chosenDrugs.length, greaterThanOrEqualTo(12));

        Future<void> addActiveDrugRaw(int idx) async {
          final d = chosenDrugs[idx];
          await tester.runAsync(
            () => ctrl.engine.addDose(
              DoseRecord(
                doseId: 'crowd-$idx',
                drugId: d.drugId,
                doseAmount: 25.0,
                // Spaced 3.5h apart (> card height in px) starting 12h ago so
                // every card sits cleanly above the top sticky rail at Now
                // with zero canvas anti-overlap pile-up.
                timestamp: nowH - 12.0 - idx * 3.5,
                route: 'oral',
                inputUnit: d.doseUnit.isNotEmpty ? d.doseUnit : 'mg',
              ),
            ),
          );
        }

        // Start with 2 active drugs -> full (`64.5px`, matching feeling card),
        // with progress bar & dose amount visible.
        await addActiveDrugRaw(0);
        await addActiveDrugRaw(1);
        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        final stateNotesFinder = find.byKey(
          const ValueKey('timeline-floating-state-notes'),
        );
        final tolCardFinder = find.byKey(
          const ValueKey('timeline-bottom-tolerance-card'),
        );
        final card0Finder = find.byKey(
          const ValueKey('tl-card-session-crowd-0'),
        );

        List<TimelineSessionCard> dockedCards() => tester
            .widgetList<TimelineSessionCard>(find.byType(TimelineSessionCard))
            .where((c) => c.isDocked)
            .toList();

        void assertAllWithinSafeZone() {
          final topBound = stateNotesFinder.evaluate().isNotEmpty
              ? tester.getRect(stateNotesFinder).bottom
              : tester
                    .getRect(
                      find.byKey(const ValueKey('timeline-horizontal-axis-bar')),
                    )
                    .bottom;
          final botBound = tester.getRect(tolCardFinder).top;
          for (final el in find.byType(TimelineSessionCard).evaluate()) {
            final card = el.widget as TimelineSessionCard;
            if (!card.isDocked) continue;
            final r = tester.getRect(find.byWidget(card));
            expect(r.top, greaterThanOrEqualTo(topBound - 0.5));
            expect(r.bottom, lessThanOrEqualTo(botBound + 0.5));
          }
        }

        expect(dockedCards().length, 2);
        expect(
          dockedCards().every((c) => c.density == TimelineDoseCardDensity.full),
          isTrue,
        );
        expect(
          tester.getRect(card0Finder).height,
          closeTo(TimelineFeelingCard.cardHeight, 0.5),
        );
        expect(
          find.byKey(const ValueKey('dose-row-progress-bar-crowd-0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('dose-row-amount-crowd-0')),
          findsOneWidget,
        );
        assertAllWithinSafeZone();

        // Add active drugs one-by-one, verify animated intermediate height
        // interpolation whenever a tier transition fires, and record all 3 tiers.
        final observedTiers = <TimelineDoseCardDensity>{
          TimelineDoseCardDensity.full,
        };
        var prevTier = TimelineDoseCardDensity.full;
        var verifiedHeightAnimation = false;

        for (var i = 2; i < chosenDrugs.length; i++) {
          final prevHeight = tester.getRect(card0Finder).height;
          await addActiveDrugRaw(i);
          // Frame 1: controller update + post-frame snapshot publish
          await tester.pump();
          await tester.pump();
          final midTier = dockedCards().first.density;
          if (midTier != prevTier) {
            // Mid-flight (~65ms into VlMotion.normal): AnimatedContainer height
            // must be smoothly interpolating strictly between old & new heights!
            await tester.pump(const Duration(milliseconds: 65));
            final midHeight = tester.getRect(card0Finder).height;
            final targetHeight = midTier.cardHeight(1);
            expect(midHeight, lessThan(prevHeight - 0.5));
            expect(midHeight, greaterThan(targetHeight + 0.5));
            expect(tester.takeException(), isNull);
            verifiedHeightAnimation = true;
          }
          await tester.pumpAndSettle();

          final docked = dockedCards();
          expect(docked, isNotEmpty);
          final tier = docked.first.density;
          observedTiers.add(tier);
          prevTier = tier;
          expect(docked.every((c) => c.density == tier), isTrue);

          final card0Rect = tester.getRect(card0Finder);
          expect(card0Rect.height, closeTo(tier.cardHeight(1), 0.5));

          if (tier == TimelineDoseCardDensity.full) {
            expect(
              card0Rect.height,
              closeTo(TimelineFeelingCard.cardHeight, 0.5),
            );
            expect(
              find.byKey(const ValueKey('dose-row-progress-bar-crowd-0')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('dose-row-amount-crowd-0')),
              findsOneWidget,
            );
          } else if (tier == TimelineDoseCardDensity.noBar) {
            expect(
              find.byKey(const ValueKey('dose-row-progress-bar-crowd-0')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('dose-row-amount-crowd-0')),
              findsOneWidget,
            );
          } else if (tier == TimelineDoseCardDensity.minimal) {
            expect(
              find.byKey(const ValueKey('dose-row-progress-bar-crowd-0')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('dose-row-amount-crowd-0')),
              findsNothing,
            );
          }
          assertAllWithinSafeZone();
          expect(tester.takeException(), isNull);
        }

        expect(verifiedHeightAnimation, isTrue);
        // All 3 simplified progressive tiers must have been exercised cleanly!
        expect(
          observedTiers,
          containsAll([
            TimelineDoseCardDensity.full,
            TimelineDoseCardDensity.noBar,
            TimelineDoseCardDensity.minimal,
          ]),
        );
      },
    );

    testWidgets(
      'scrolling down plays a smooth, unhurried upward fade-out exit animation when an old docked drug card is superseded or expires',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'journalDisclaimerAccepted': true,
            'showJournalDrugs': true,
            'journalGroups': ['common', 'prescription'],
          }),
        });
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;

        await tester.runAsync(() async {
          await ctrl.init(
            presetDrugs: _presetDrugs(),
            ddiConfigJson: loadBundledDdiConfigJsonSync(),
            loadBundledAssets: false,
          );
          ctrl.locale.setLocale(VlLocalePreference.zhCN);
          // Earlier E2 dose (-24h): pinned at Slot 0 at Now (`natY << 78.5`).
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'exit-e2-old',
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: nowH - 24.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
          // Newer E2 dose (+3h in future): scrolling down past +3h supersedes
          // `exit-e2-old`, triggering its gentle upward exit animation!
          await ctrl.engine.addDose(
            DoseRecord(
              doseId: 'exit-e2-new',
              drugId: 'hrt_e2',
              doseAmount: 2.0,
              timestamp: nowH + 3.0,
              route: 'oral',
              inputUnit: 'mg',
            ),
          );
        });

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        final oldCardFinder = find.byKey(
          const ValueKey('tl-card-session-exit-e2-old'),
        );
        expect(
          tester
              .widget<TimelineSessionCard>(
                find.descendant(
                  of: oldCardFinder,
                  matching: find.byType(TimelineSessionCard),
                ),
              )
              .isDocked,
          isTrue,
        );
        final dockedTopBefore = tester.getTopLeft(oldCardFinder).dy;

        // Scroll DOWN past `exit-e2-new` (+3.5h) so `exit-e2-old` exits upward!
        final timelineScroll = tester
            .widgetList<SingleChildScrollView>(
              find.descendant(
                of: find.byType(MobileVerticalTimelineHome),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .firstWhere((s) => s.controller != null);
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        final viewAxis = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<TimelineViewingAxisPainter>()
            .single;
        final afterNewCanvasY =
            16.0 + ((nowH + 3.5) - painter.topEpochH) * painter.pxPerHour;
        timelineScroll.controller!.jumpTo(
          (afterNewCanvasY - viewAxis.viewLineY).clamp(0.0, 5000.0),
        );

        // Step realistic 60Hz frames (~160ms total): card must STILL be gently
        // gliding upward & fading (NOT teleported off-screen or blinked out!).
        await tester.pump();
        for (var f = 0; f < 10; f++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        final midTop = tester.getTopLeft(oldCardFinder).dy;
        final midOpacity = tester
            .widget<Opacity>(
              find
                  .ancestor(of: oldCardFinder, matching: find.byType(Opacity))
                  .first,
            )
            .opacity;
        expect(midTop, lessThan(dockedTopBefore - 8.0));
        expect(midTop, greaterThan(dockedTopBefore - 58.0));
        expect(midOpacity, inExclusiveRange(0.25, 0.85));

        // Another ~144ms (~304ms total): continuing smoothly upward & fading
        for (var f = 0; f < 9; f++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        final laterTop = tester.getTopLeft(oldCardFinder).dy;
        final laterOpacity = tester
            .widget<Opacity>(
              find
                  .ancestor(of: oldCardFinder, matching: find.byType(Opacity))
                  .first,
            )
            .opacity;
        expect(laterTop, lessThan(midTop - 4.0));
        expect(laterOpacity, lessThan(midOpacity));
        expect(laterOpacity, greaterThan(0.08));

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'add-record dock sheet renders 1 card per plan plus New Plan and Unscheduled Dose action cards with smooth transitions',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await tester.runAsync(_bootSeededTimelineController);
        addTearDown(ctrl!.dispose);

        // Add a second distinct plan so 2 plan cards render individually.
        final now = DateTime.now();
        String fmtHm(DateTime dt) =>
            '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        await tester.runAsync(
          () => ctrl.engine.savePlan(
            Plan(
              id: 'plan-daily-cit',
              name: '早间西酞普兰',
              description: '',
              createdAt: '2026-12-01T00:00:00Z',
              updatedAt: '2026-12-01T00:00:00Z',
              drugId: 'journal_citalopram',
              drugName: 'Citalopram',
              route: 'oral',
              doseUnit: 'mg',
              weekdays: const [1, 2, 3, 4, 5, 6, 7],
              slots: [
                for (var wd = 1; wd <= 7; wd++)
                  PlanScheduleSlot(
                    id: 'cit-now-$wd',
                    weekday: wd,
                    time: fmtHm(now),
                    doseAmount: 20.0,
                  ),
              ],
              reminderEnabled: false,
            ),
          ),
        );

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // 1. Open the add-record dock sheet -> displays 1 card per plan +
        //    two equal-height action cards outside them: 新增计划 & 非计划用药.
        ctrl.workbench.setMobileDockDetent(VlDockDetent.half);
        await tester.pumpAndSettle();

        final planE2Card = find.byKey(
          const ValueKey('dock-plan-card-plan-daily-e2'),
        );
        final planCitCard = find.byKey(
          const ValueKey('dock-plan-card-plan-daily-cit'),
        );
        final newPlanCard = find.byKey(const ValueKey('dock-new-plan-card'));
        final unplannedCard = find.byKey(
          const ValueKey('dock-unplanned-dose-card'),
        );

        expect(planE2Card, findsOneWidget);
        expect(planCitCard, findsOneWidget);
        expect(newPlanCard, findsOneWidget);
        expect(unplannedCard, findsOneWidget);
        expect(find.text('新增计划'), findsOneWidget);
        expect(find.text('非计划用药'), findsOneWidget);
        expect(find.byType(DoseFormView), findsNothing);

        final newPlanRect = tester.getRect(newPlanCard);
        final unplannedRect = tester.getRect(unplannedCard);
        expect(newPlanRect.height, closeTo(unplannedRect.height, 0.5));
        expect(newPlanRect.right, lessThan(unplannedRect.left));

        // 2. Tapping 新增计划 pushes PlanEditorView (VlPushPage); closing it
        //    returns cleanly to the open card hub!
        await tester.tap(newPlanCard);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.planEditor);
        expect(find.byType(PlanEditorView), findsOneWidget);
        ctrl.workbench.closeMobileSheet();
        await tester.pumpAndSettle();
        expect(planE2Card, findsOneWidget);

        // 3. Tapping 非计划用药 smoothly transitions into DoseFormView inside
        //    the sheet (without redundant plan presets bar) and supports
        //    stepping back via 返回计划卡片.
        await tester.tap(unplannedCard);
        await tester.pumpAndSettle();
        expect(find.byType(DoseFormView), findsOneWidget);
        expect(
          find.byKey(const ValueKey('dock-back-to-plans-btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('dock-back-to-plans-btn')));
        await tester.pumpAndSettle();
        expect(find.byType(DoseFormView), findsNothing);
        expect(planCitCard, findsOneWidget);

        // 4. Verify expanded dock sheet header-to-body gap is tight and
        //    the quick-log button has hover morph, elastic drag, and tap log!
        final headerRect = tester.getRect(
          find.byKey(const ValueKey('vl-dock-sheet-header')),
        );
        final modeSwitcherRect = tester.getRect(
          find.byKey(const ValueKey('dock-mode-switcher')),
        );
        expect(
          modeSwitcherRect.top - headerRect.bottom,
          lessThanOrEqualTo(6.0),
        );

        final quickLogBtn = find.byKey(
          const ValueKey('dock-plan-quick-log-plan-daily-cit'),
        );
        expect(quickLogBtn, findsOneWidget);
        expect(
          find.descendant(
            of: quickLogBtn,
            matching: find.byType(VlElasticPress),
          ),
          findsOneWidget,
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(quickLogBtn));
        await tester.pumpAndSettle();
        final hoverBox = tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: quickLogBtn,
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        expect(
          ((hoverBox.decoration! as BoxDecoration).borderRadius!
                  as BorderRadius)
              .topLeft
              .x,
          greaterThan(0),
        );
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();

        // Verify mobile drawer renders full-bleed two-tone backdrop while
        // sinking/rising, expands to full screen with a standard top bar across
        // all 3 sections, standard-size buttons, and closes via the close button.
        ctrl.workbench.setMobileDockDetent(VlDockDetent.docked);
        await tester.pumpAndSettle();
        ctrl.workbench.setMobileDrawerSection(MobileDrawerSection.library);
        ctrl.workbench.setMobileDrawerOpen(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final drawerRect = tester.getRect(find.byType(VlPushDrawer));
        final backdropRect = tester.getRect(
          find.byKey(const ValueKey('mobile-drawer-full-bleed-backdrop')),
        );
        expect(backdropRect, drawerRect);

        await tester.pumpAndSettle();
        // Full-screen drawer width equals full viewport width (390px)
        expect(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('vl-push-drawer-main-shell')),
              )
              .dx,
          closeTo(390.0, 0.5),
        );
        final topBarFinder = find.byKey(
          const ValueKey('mobile-drawer-top-bar'),
        );
        expect(topBarFinder, findsOneWidget);
        expect(
          find.descendant(
            of: topBarFinder,
            matching: find.text(ctrl.messages.library.title),
          ),
          findsOneWidget,
        );
        expect(find.byType(VlPanelHeader), findsNothing);

        final closeBtnFinder = find.byKey(
          const ValueKey('mobile-drawer-close-btn'),
        );
        final closeBtnSize = tester.getSize(closeBtnFinder);
        expect(closeBtnSize.width, closeTo(44.0, 0.5));
        expect(closeBtnSize.height, closeTo(44.0, 0.5));

        final customBtnFinder = find.byKey(
          const ValueKey('mobile-drawer-library-custom-btn'),
        );
        expect(customBtnFinder, findsOneWidget);
        expect(tester.getSize(customBtnFinder).height, closeTo(44.0, 0.5));
        // Close button sits on the far right with the action button to its left
        // and the title flush-left.
        final libTitleRect = tester.getRect(
          find.descendant(
            of: topBarFinder,
            matching: find.text(ctrl.messages.library.title),
          ),
        );
        final customBtnRect = tester.getRect(customBtnFinder);
        final closeBtnRect = tester.getRect(closeBtnFinder);
        expect(libTitleRect.left, lessThan(customBtnRect.left));
        expect(customBtnRect.right, lessThan(closeBtnRect.left));
        // Drug library has a pinned search bar directly below the top bar,
        // so the top bar omits its scroll divider hairline.
        expect(
          find.descendant(
            of: topBarFinder,
            matching: find.byKey(
              const ValueKey('vl-mobile-bar-scroll-divider'),
            ),
          ),
          findsNothing,
        );

        // Switch to Tools -> standard top bar carries Tools title, zero PanelHeader
        ctrl.workbench.setMobileDrawerSection(MobileDrawerSection.tools);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: topBarFinder,
            matching: find.text(ctrl.messages.insightsTools.toolsHubTitle),
          ),
          findsOneWidget,
        );
        expect(find.byType(VlPanelHeader), findsNothing);
        expect(
          find.descendant(
            of: topBarFinder,
            matching: find.byKey(
              const ValueKey('vl-mobile-bar-scroll-divider'),
            ),
          ),
          findsOneWidget,
        );

        // Switch to Substance Colors -> standard top bar carries Colors title
        // + standard-height Shuffle button (seeded controller has active doses)
        ctrl.workbench.setMobileDrawerSection(MobileDrawerSection.colors);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: topBarFinder,
            matching: find.text(ctrl.messages.colorsPanel.title),
          ),
          findsOneWidget,
        );
        expect(find.byType(VlPanelHeader), findsNothing);
        final shuffleBtnFinder = find.byKey(
          const ValueKey('mobile-drawer-colors-shuffle-btn'),
        );
        expect(shuffleBtnFinder, findsOneWidget);
        expect(tester.getSize(shuffleBtnFinder).height, closeTo(44.0, 0.5));
        expect(
          tester.getRect(shuffleBtnFinder).right,
          lessThan(tester.getRect(closeBtnFinder).left),
        );

        // Tapping the circular close button closes the full-screen drawer!
        await tester.tap(closeBtnFinder);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileDrawerOpen, isFalse);

        // 5. Re-open dock and verify tapping the quick-log button logs the dose
        //    directly and collapses the dock sheet cleanly!
        ctrl.workbench.setMobileDockDetent(VlDockDetent.half);
        await tester.pumpAndSettle();
        final dosesBefore = ctrl.engine.doses.length;
        await tester.tap(quickLogBtn);
        await tester.pumpAndSettle();
        expect(ctrl.engine.doses.length, dosesBefore + 1);
        expect(ctrl.workbench.mobileDockDetent, VlDockDetent.docked);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Vertical timeline populates and renders both tolerance-calibrated solid curve and pre-tolerance dashed baseline',
      (tester) async {
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final ctrl = await tester.runAsync(() async {
          final c = await _bootSeededTimelineController();
          // Log repeated high-dose caffeine over 6 days to build receptor tolerance
          for (var day = 6; day >= 0; day--) {
            await c.engine.addDose(
              DoseRecord(
                doseId: 'caf-tol-d$day',
                drugId: 'journal_caffeine',
                doseAmount: 400.0,
                timestamp: nowH - day * 24.0 - 1.5,
                route: 'oral',
                inputUnit: 'mg',
              ),
            );
          }
          return c;
        });
        addTearDown(ctrl!.dispose);

        ctrl.prefs.setToleranceAttenuationEnabled(true);
        final tracksOn = buildVerticalCurveTracks(
          ctrl: ctrl,
          mode: TimelineTrackMode.combined,
          nowH: nowH,
          minEpochH: nowH - 48.0,
          maxEpochH: nowH + 24.0,
        );
        final cafTrackOn = tracksOn.firstWhere(
          (tr) => tr.id == 'eff-journal_caffeine',
        );
        expect(cafTrackOn.points, isNotEmpty);
        expect(
          cafTrackOn.rawPoints,
          isNotEmpty,
          reason:
              'Attenuated substance must carry pre-tolerance rawPoints for dashed baseline overlay',
        );
        final maxAttenuated = cafTrackOn.points
            .map((p) => p.normValue)
            .reduce((a, b) => a > b ? a : b);
        final maxRaw = cafTrackOn.rawPoints
            .map((p) => p.normValue)
            .reduce((a, b) => a > b ? a : b);
        expect(maxRaw, greaterThan(maxAttenuated + 0.02));

        // Disabling tolerance attenuation hides the dashed baseline and renders raw curve directly.
        ctrl.prefs.setToleranceAttenuationEnabled(false);
        final tracksOff = buildVerticalCurveTracks(
          ctrl: ctrl,
          mode: TimelineTrackMode.combined,
          nowH: nowH,
          minEpochH: nowH - 48.0,
          maxEpochH: nowH + 24.0,
        );
        final cafTrackOff = tracksOff.firstWhere(
          (tr) => tr.id == 'eff-journal_caffeine',
        );
        expect(cafTrackOff.rawPoints, isEmpty);

        // Re-enable tolerance attenuation and verify full VerticalTimelineHome paint succeeds.
        ctrl.prefs.setToleranceAttenuationEnabled(true);
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<VerticalTimelinePainter>()
            .single;
        expect(
          painter.tracks.any((tr) => tr.rawPoints.isNotEmpty),
          isTrue,
          reason:
              'VerticalTimelinePainter must receive rawPoints for dashed pre-tolerance curve',
        );

        // On 0-corner hosts (`auto` -> `flush`), vertical timeline sits strictly
        // flush against the top hairline of the flush bottom dock (0px extra gap);
        // when switched to floating dock, it keeps >= 12px margin above the dock.
        final boundedViewport = find.byKey(
          const ValueKey('timeline-bounded-viewport'),
        );
        final dockHeader = find.byKey(const ValueKey('vl-dock-sheet-header'));
        expect(boundedViewport, findsOneWidget);
        expect(dockHeader, findsOneWidget);
        final flushViewportRect = tester.getRect(boundedViewport);
        final flushDockHeaderRect = tester.getRect(dockHeader);
        expect(
          flushDockHeaderRect.top - flushViewportRect.bottom,
          closeTo(0.0, 1.5),
          reason:
              'Vertical timeline must meet flush bottom dock with zero extra gap',
        );

        ctrl.prefs.setMobileDockStyle(MobileDockStylePreference.floating);
        await tester.pumpAndSettle();
        final viewportRect = tester.getRect(boundedViewport);
        final dockHeaderRect = tester.getRect(dockHeader);
        expect(
          dockHeaderRect.top - viewportRect.bottom,
          greaterThanOrEqualTo(12.0),
          reason:
              'Vertical timeline must stop strictly above the floating bottom dock with margin',
        );

        // Viewing-axis layer must paint strictly ABOVE curves and strictly
        // BEHIND all dose & feeling cards in the unified timeline canvas Stack.
        final curvesPaintFinder = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is VerticalTimelinePainter,
        );
        final viewingAxisPaintFinder = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is TimelineViewingAxisPainter,
        );
        final canvasStackFinder = find
            .ancestor(of: curvesPaintFinder, matching: find.byType(Stack))
            .first;
        final canvasStack = tester.widget<Stack>(canvasStackFinder);
        final canvasStackElement = tester.element(canvasStackFinder);
        int directChildIndexOf(Finder target) {
          final targetEl = tester.element(target);
          Element? cursor = targetEl;
          while (cursor != null) {
            final idx = canvasStack.children.indexOf(cursor.widget);
            if (idx >= 0) return idx;
            Element? parent;
            cursor.visitAncestorElements((a) {
              parent = a;
              return false;
            });
            if (parent == canvasStackElement) {
              return canvasStack.children.indexOf(cursor.widget);
            }
            cursor = parent;
          }
          return -1;
        }

        final curvesIdx = directChildIndexOf(curvesPaintFinder);
        final axisIdx = directChildIndexOf(viewingAxisPaintFinder);
        final firstDoseCardIdx = directChildIndexOf(
          find.byType(TimelineSessionCard).first,
        );
        expect(curvesIdx, greaterThanOrEqualTo(0));
        expect(axisIdx, greaterThan(curvesIdx));
        expect(
          firstDoseCardIdx,
          greaterThan(axisIdx),
          reason:
              'Viewing-axis line must paint behind dose cards, never over card text',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'changing timeline viewport height preserves viewing timestamp even after wall-clock ticks and past-span extension',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = await tester.runAsync(_bootSeededTimelineController);
        addTearDown(ctrl!.dispose);
        ctrl.workbench.updateViewportWidth(390.0);

        var simulatedNow = DateTime.now();
        var dockPad = 126.0;
        late StateSetter setHostState;

        await tester.pumpWidget(
          ValenceScope(
            controller: ctrl,
            child: MaterialApp(
              theme: buildValanceMaterialTheme(ctrl.theme.tokens),
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    setHostState = setState;
                    return MobileVerticalTimelineHome(
                      dockBottomPad: dockPad,
                      nowProvider: () => simulatedNow,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final timelineScroll = tester
            .widgetList<SingleChildScrollView>(
              find.descendant(
                of: find.byType(MobileVerticalTimelineHome),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .firstWhere((s) => s.controller != null);

        // Extend `_pastSpanH` by scrolling near the top, then return to Now.
        timelineScroll.controller!.jumpTo(120.0);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('timeline-now-sticky-btn')));
        await tester.pumpAndSettle();

        final feelingBefore = tester.getRect(
          find.byType(TimelineFeelingCard).first,
        );
        final viewportRectBefore = tester.getRect(
          find.byKey(const ValueKey('timeline-bounded-viewport')),
        );
        expect(feelingBefore.top, greaterThan(viewportRectBefore.top + 40.0));

        // Advance wall-clock > 0.36s (`1e-4` h) AND shrink viewport height
        // (matching switching flush -> floating dock). The viewed timestamp
        // must stay anchored near Now without teleporting cards off-screen.
        setHostState(() {
          simulatedNow = simulatedNow.add(const Duration(seconds: 15));
          dockPad = 160.0;
        });
        await tester.pumpAndSettle();

        final feelingAfter = tester.getRect(
          find.byType(TimelineFeelingCard).first,
        );
        final viewportRectAfter = tester.getRect(
          find.byKey(const ValueKey('timeline-bounded-viewport')),
        );
        expect(
          feelingAfter.top,
          greaterThan(viewportRectAfter.top + 40.0),
          reason:
              'Feeling card must stay centered inside viewport after dock height change',
        );
        expect(
          feelingAfter.bottom,
          lessThan(viewportRectAfter.bottom),
          reason:
              'Feeling card must stay above bottom of viewport after dock height change',
        );
        await tester.tap(find.byType(TimelineFeelingCard).first);
        await tester.pumpAndSettle();
        expect(ctrl.workbench.mobileSheet?.kind, MobileSheetKind.feelingDetail);
      },
    );
  });
}
