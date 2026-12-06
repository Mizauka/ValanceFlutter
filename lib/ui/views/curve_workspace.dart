import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feelings_insights_view.dart';
import '../../i18n/i18n.dart';
import '../../state/app_preferences_store.dart';
import '../../state/app_scope.dart';
import '../charts/valence_effect_chart.dart';
import '../charts/valence_pk_chart.dart';
import '../widgets/home_stats_cards.dart';
import 'curve/curve_card_builders.dart';
import 'curve/curve_kpi_widgets.dart';

export 'curve/curve_kpi_widgets.dart'
    show ActiveDdiAlertPanel, CurveKpiGrid, CurveKpiTileCard;

/// Responsive breakpoint tiers dedicated to the Curve / Home dashboard tab:
/// - [compact]: `< 640px` (phone or very narrow split — 1 chart column)
/// - [medium]: `640px – 1059px` (2-column desktop/tablet — 2 charts side-by-side)
/// - [wide]: `>= 1060px` (6-unit wide desktop — supports 1/3, 1/2, 2/3, full)
enum _CurveGridBreakpoint { compact, medium, wide }

class CurveWorkspace extends StatefulWidget {
  const CurveWorkspace({super.key, this.isDesktopSurface = false});

  /// True when hosted inside the desktop/tablet workspace tab so desktop &
  /// mobile layouts persist independently with their own defaults.
  final bool isDesktopSurface;

  @override
  State<CurveWorkspace> createState() => _CurveWorkspaceState();
}

class _CurveWorkspaceState extends State<CurveWorkspace> {
  PkTimeWindow _pkWindow = PkTimeWindow.week;

  bool get isDesktopSurface => widget.isDesktopSurface;

  static _CurveGridBreakpoint _breakpointForWidth(double width) {
    if (width >= 1060.0) return _CurveGridBreakpoint.wide;
    if (width >= 640.0) return _CurveGridBreakpoint.medium;
    return _CurveGridBreakpoint.compact;
  }

  static bool _isChartCard(HomeCardId id) =>
      id == HomeCardId.pk ||
      id == HomeCardId.subjectiveEffect ||
      id == HomeCardId.targetOccupancy;

  static int _totalCols(_CurveGridBreakpoint bp) =>
      bp == _CurveGridBreakpoint.wide ? 6 : 2;

  static int _resolveColSpan(
    HomeCardId id,
    HomeCardSpan span,
    _CurveGridBreakpoint bp,
  ) {
    switch (bp) {
      case _CurveGridBreakpoint.compact:
        if (_isChartCard(id) ||
            id == HomeCardId.todayDoses ||
            id == HomeCardId.stateNotes) {
          return 2;
        }
        return (span == HomeCardSpan.half || span == HomeCardSpan.third)
            ? 1
            : 2;
      case _CurveGridBreakpoint.medium:
        return (span == HomeCardSpan.third || span == HomeCardSpan.half)
            ? 1
            : 2;
      case _CurveGridBreakpoint.wide:
        return switch (span) {
          HomeCardSpan.third => 2,
          HomeCardSpan.half => 3,
          HomeCardSpan.wide => 4,
          HomeCardSpan.full => 6,
        };
    }
  }

  static bool _canResizeCard(HomeCardId id, _CurveGridBreakpoint bp) {
    if (bp == _CurveGridBreakpoint.compact) {
      return id == HomeCardId.usageStats || id == HomeCardId.tolerancePreview;
    }
    return true;
  }

  static HomeCardSpan _nextSpan(HomeCardSpan current, _CurveGridBreakpoint bp) {
    if (bp == _CurveGridBreakpoint.wide) {
      return switch (current) {
        HomeCardSpan.third => HomeCardSpan.half,
        HomeCardSpan.half => HomeCardSpan.wide,
        HomeCardSpan.wide => HomeCardSpan.full,
        HomeCardSpan.full => HomeCardSpan.third,
      };
    }
    return (current == HomeCardSpan.third || current == HomeCardSpan.half)
        ? HomeCardSpan.full
        : HomeCardSpan.half;
  }

  static String _spanLabel(
    HomeCardSpan span,
    _CurveGridBreakpoint bp,
    VlLocale loc,
  ) {
    final dash = getTvpMessages(loc).dashboard;
    if (bp == _CurveGridBreakpoint.wide) {
      return switch (span) {
        HomeCardSpan.third => '1/3',
        HomeCardSpan.half => '1/2',
        HomeCardSpan.wide => '2/3',
        HomeCardSpan.full => dash.spanFull,
      };
    }
    final isHalf = span == HomeCardSpan.third || span == HomeCardSpan.half;
    return isHalf ? dash.spanHalf : dash.spanFull;
  }

  static String _cardTitle(HomeCardId id, VlLocale loc) =>
      getTvpMessages(loc).dashboard.cardTitle(id.id);

  static String _breakpointLabel(_CurveGridBreakpoint bp, VlLocale loc) {
    final dash = getTvpMessages(loc).dashboard;
    return switch (bp) {
      _CurveGridBreakpoint.compact => dash.breakpointCompact,
      _CurveGridBreakpoint.medium => dash.breakpointMedium,
      _CurveGridBreakpoint.wide => dash.breakpointWide,
    };
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.feelings,
        ctrl.colors,
        ctrl.prefs,
        ctrl.locale,
        ctrl.workbench,
      ]),
      builder: (context, _) => _buildDashboard(context, ctrl),
    );
  }

  Widget _buildDashboard(BuildContext context, ValenceAppController ctrl) {
    final msg = ctrl.messages;
    final loc = ctrl.locale.locale;
    final editing = ctrl.workbench.homeLayoutEditing;
    final layout = ctrl.prefs.homeLayoutFor(isDesktop: isDesktopSurface);
    final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;

    final allEffSummaries = ctrl.engine.effectSummaries;
    final acuteSummaries = [
      for (final s in allEffSummaries)
        if (s.pdMode != PdMode.occupancy &&
            isEffectSummaryActiveForHome(s, applyTolerance: applyTolerance))
          s,
    ];
    final occupancySummaries = [
      for (final s in allEffSummaries)
        if (s.pdMode == PdMode.occupancy &&
            isEffectSummaryActiveForHome(s, applyTolerance: applyTolerance))
          s,
    ];
    final showSubjective =
        ctrl.prefs.showEffectCurve && acuteSummaries.isNotEmpty;
    final showOccupancy =
        ctrl.prefs.showEffectCurve && occupancySummaries.isNotEmpty;
    final showPk =
        (!showSubjective && !showOccupancy) ||
        ctrl.engine.rawResults.isNotEmpty;
    final hasTolerance = hasActiveHomeTolerance(ctrl);
    final allDrugs = ctrl.engine.allDrugs;

    final pkTiles = buildPkTileList(
      ctrl,
      allDrugs,
      msg,
      loc,
      includeInactive: _pkWindow == PkTimeWindow.all,
    );
    final acuteTiles = buildEffectTileList(
      ctrl,
      acuteSummaries,
      applyTolerance: applyTolerance,
      msg: msg,
      loc: loc,
    );
    final occupancyTiles = buildEffectTileList(
      ctrl,
      occupancySummaries,
      applyTolerance: applyTolerance,
      msg: msg,
      loc: loc,
    );
    final occupancyHeaderMeta = buildOccupancyHeaderMeta(occupancySummaries);
    final todayDoses = filterTodayDoses(ctrl.engine.doses, DateTime.now());
    final activeDdi = ctrl.engine.activeDdiWarnings;
    final stateNotesCount = ctrl.feelings.advice.length;

    bool hasData(HomeCardId id) => switch (id) {
      HomeCardId.pk => showPk,
      HomeCardId.subjectiveEffect => showSubjective,
      HomeCardId.targetOccupancy => showOccupancy,
      HomeCardId.stateNotes => true,
      HomeCardId.todayDoses => todayDoses.isNotEmpty,
      HomeCardId.usageStats => true,
      HomeCardId.tolerancePreview => hasTolerance,
    };

    String? headerMeta(HomeCardId id) => switch (id) {
      HomeCardId.pk => msg.dashboard.pkHeaderMeta(pkTiles.length),
      HomeCardId.subjectiveEffect => 'PD · 0%–100%',
      HomeCardId.targetOccupancy =>
        occupancyHeaderMeta.isNotEmpty ? occupancyHeaderMeta : null,
      HomeCardId.stateNotes =>
        stateNotesCount > 0 ? msg.feelings.groupCountBadge(stateNotesCount) : null,
      HomeCardId.todayDoses =>
        todayDoses.isNotEmpty ? msg.curve.recentCount(todayDoses.length) : null,
      HomeCardId.usageStats => msg.dashboard.usageMeta30d,
      HomeCardId.tolerancePreview => msg.dashboard.toleranceMeta60d,
    };

    Widget cardBody(HomeCardId id, {required bool compactChart}) {
      if (!hasData(id)) {
        return VlEmptyCardPlaceholder(
          title: _cardTitle(id, loc),
          hint: msg.dashboard.emptyCardHint,
        );
      }
      final Widget content = switch (id) {
        HomeCardId.pk => ChartWithKpiSection(
          chart: ValencePkChart(
            compactStage: compactChart,
            onWindowChanged: (w) {
              if (_pkWindow != w && mounted) {
                setState(() => _pkWindow = w);
              }
            },
          ),
          kpiTiles: [
            for (final tile in pkTiles)
              CurveKpiTileCard(
                stripeColor: tile.color,
                title: tile.name,
                badgeLabel: tile.badgeLabel,
                badgePrimaryTone: tile.badgePrimaryTone,
                valueText: tile.currentText,
                subText: msg.curve.peakText(tile.peakText, tile.peakTime),
                severity: tile.severity,
              ),
          ],
        ),
        HomeCardId.subjectiveEffect => ChartWithKpiSection(
          chart: ValenceEffectChart(
            key: const ValueKey('home-subjective-effect-chart'),
            kind: EffectChartKind.subjective,
            compactStage: compactChart,
          ),
          kpiTiles: _effectKpiCards(acuteTiles),
        ),
        HomeCardId.targetOccupancy => ChartWithKpiSection(
          chart: ValenceEffectChart(
            key: const ValueKey('home-target-occupancy-chart'),
            kind: EffectChartKind.occupancy,
            compactStage: compactChart,
          ),
          kpiTiles: _effectKpiCards(occupancyTiles),
        ),
        HomeCardId.stateNotes => const RepaintBoundary(
          child: FeelingStateNotesCardBody(),
        ),
        HomeCardId.todayDoses => TodayDosesTimelineCard(
          ctrl: ctrl,
          doses: todayDoses,
          allDrugs: allDrugs,
          msg: msg,
          loc: loc,
        ),
        HomeCardId.usageStats => const RepaintBoundary(
          child: HomeMonthlyUsageCard(showEyebrow: false),
        ),
        HomeCardId.tolerancePreview => const RepaintBoundary(
          child: HomeTolerancePreviewCard(showEyebrow: false),
        ),
      };
      return VlDashboardCardFrame(
        editing: editing,
        title: _cardTitle(id, loc),
        meta: headerMeta(id),
        child: content,
      );
    }

    final visibleCards = [
      for (final id in layout.order)
        if (!layout.isHidden(id) && (editing || hasData(id))) id,
    ];
    final hiddenCards = [
      for (final id in layout.order)
        if (layout.isHidden(id)) id,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 600.0;
        final bp = _breakpointForWidth(availW);
        final totalCols = _totalCols(bp);
        final isMultiCol = bp != _CurveGridBreakpoint.compact;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (activeDdi.isNotEmpty) ...[
              ActiveDdiAlertPanel(
                warnings: activeDdi,
                allDrugs: allDrugs,
                loc: loc,
                msg: msg,
              ),
              const SizedBox(height: 10),
            ],
            if (editing) ...[
              VlDashboardEditBar<HomeCardId>(
                barKey: const ValueKey('home-layout-edit-bar'),
                resetButtonKey: const ValueKey('home-layout-reset-btn'),
                doneButtonKey: const ValueKey('home-layout-done-btn'),
                addChipKeyBuilder: (id) => ValueKey('home-layout-add-${id.id}'),
                title: msg.dashboard.customizeLayoutTitle,
                breakpointLabel: _breakpointLabel(bp, loc),
                resetLabel: msg.dashboard.resetDefaultLabel,
                doneLabel: msg.dashboard.doneLabel,
                addCardsLabel: msg.dashboard.addCardsLabel,
                hiddenItems: hiddenCards,
                itemTitle: (id) => _cardTitle(id, loc),
                onAddItem: (id) => ctrl.prefs.setHomeCardHidden(
                  isDesktop: isDesktopSurface,
                  card: id,
                  hidden: false,
                ),
                onReset: () =>
                    ctrl.prefs.resetHomeLayout(isDesktop: isDesktopSurface),
                onDone: () => ctrl.workbench.setHomeLayoutEditing(false),
              ),
              const SizedBox(height: 12),
            ],
            if (visibleCards.isNotEmpty)
              VlMasonryGrid(
                totalCols: totalCols,
                mainAxisSpacing: 12.0,
                crossAxisSpacing: 12.0,
                children: [
                  for (var i = 0; i < visibleCards.length; i++)
                    _buildMasonryTile(
                      ctrl: ctrl,
                      id: visibleCards[i],
                      index: i,
                      visibleCards: visibleCards,
                      layout: layout,
                      bp: bp,
                      totalCols: totalCols,
                      isMultiCol: isMultiCol,
                      editing: editing,
                      loc: loc,
                      subtitle: headerMeta(visibleCards[i]),
                      bodyBuilder: (compact) =>
                          cardBody(visibleCards[i], compactChart: compact),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  List<Widget> _effectKpiCards(List<EffectTileData> tiles) => [
    for (final tile in tiles)
      CurveKpiTileCard(
        stripeColor: tile.color,
        title: tile.name,
        badgeLabel: tile.badgeLabel,
        badgePrimaryTone: tile.badgePrimaryTone,
        secondaryBadgeLabel: tile.secondaryBadgeLabel,
        valueText: '${tile.currentPct}%',
        subText: tile.subText,
        severity: tile.severity,
      ),
  ];

  VlMasonryItem _buildMasonryTile({
    required ValenceAppController ctrl,
    required HomeCardId id,
    required int index,
    required List<HomeCardId> visibleCards,
    required HomeLayoutConfig layout,
    required _CurveGridBreakpoint bp,
    required int totalCols,
    required bool isMultiCol,
    required bool editing,
    required VlLocale loc,
    required String? subtitle,
    required Widget Function(bool compactChart) bodyBuilder,
  }) {
    var spanCols = _resolveColSpan(id, layout.spanOf(id), bp);
    if (visibleCards.length == 1 && !editing) {
      spanCols = totalCols;
    }
    return VlMasonryItem(
      key: ValueKey('home-masonry-${id.id}'),
      colSpan: spanCols,
      child: VlEditableDashboardTile<HomeCardId>(
        key: ValueKey('home-card-${id.id}'),
        id: id,
        title: _cardTitle(id, loc),
        subtitle: subtitle,
        editing: editing,
        isDesktopDrag: isDesktopSurface,
        isMultiCol: isMultiCol,
        canMovePrev: index > 0,
        canMoveNext: index < visibleCards.length - 1,
        canResize: _canResizeCard(id, bp),
        canHide: visibleCards.length > 1,
        spanLabel: _spanLabel(layout.spanOf(id), bp, loc),
        prevButtonKey: ValueKey('home-card-prev-${id.id}'),
        nextButtonKey: ValueKey('home-card-next-${id.id}'),
        spanButtonKey: ValueKey('home-card-span-${id.id}'),
        hideButtonKey: ValueKey('home-card-hide-${id.id}'),
        onMovePrev: () => ctrl.prefs.moveHomeCardInList(
          isDesktop: isDesktopSurface,
          visibleOrder: visibleCards,
          card: id,
          delta: -1,
        ),
        onMoveNext: () => ctrl.prefs.moveHomeCardInList(
          isDesktop: isDesktopSurface,
          visibleOrder: visibleCards,
          card: id,
          delta: 1,
        ),
        onCycleSpan: () => ctrl.prefs.setHomeCardSpan(
          isDesktop: isDesktopSurface,
          card: id,
          span: _nextSpan(layout.spanOf(id), bp),
        ),
        onHide: () => ctrl.prefs.setHomeCardHidden(
          isDesktop: isDesktopSurface,
          card: id,
          hidden: true,
        ),
        onDropReorder: (dragged) => ctrl.prefs.reorderHomeCards(
          isDesktop: isDesktopSurface,
          dragged: dragged,
          target: id,
        ),
        child: bodyBuilder(spanCols < totalCols),
      ),
    );
  }
}
