import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
import '../../state/substance_colors_store.dart';
import '../../state/workbench_store.dart';
import '../widgets/dose_day_timeline_block.dart';
import '../widgets/flat_ui.dart';

class DoseHistoryPanel extends StatefulWidget {
  const DoseHistoryPanel({super.key, this.hideHeader = false});

  final bool hideHeader;

  @override
  State<DoseHistoryPanel> createState() => _DoseHistoryPanelState();
}

sealed class _HistoryItem {
  const _HistoryItem();
}

class _HistoryDayGroup extends _HistoryItem {
  const _HistoryDayGroup({
    required this.dayDate,
    required this.dayKey,
    required this.dateLabel,
    required this.entries,
  });

  final DateTime dayDate;
  final String dayKey;
  final String dateLabel;
  final List<_HistoryDoseEntry> entries;
}

class _HistoryDoseEntry {
  const _HistoryDoseEntry({
    required this.dose,
    required this.title,
    required this.subtitle,
    required this.colorKey,
  });

  final DisplayDose dose;
  final String title;
  final String subtitle;
  final String colorKey;
}

class _HistoryLoadMore extends _HistoryItem {
  const _HistoryLoadMore(this.remainingCount);

  final int remainingCount;
}

class _DoseHistoryPanelState extends State<DoseHistoryPanel> {
  static const int _pageSize = 80;
  String _searchQuery = '';
  int _visibleLimit = _pageSize;

  int _cachedRevision = -1;
  String _cachedQuery = '';
  VlLocale? _cachedLocale;
  int _cachedLimit = -1;
  List<_HistoryItem> _cachedItems = const [];

  String _resolveDoseDrugName(
    EngineStore engine,
    DisplayDose d,
    VlLocale loc,
  ) {
    final matched = engine.getDrug(d.drugId);
    if (matched != null) return getDrugPrimaryName(matched, loc);
    final msg = getTvpMessages(loc);
    if (d.drugId.isNotEmpty && msg.hrtDrugNames.containsKey(d.drugId)) {
      return msg.hrtDrugNames[d.drugId]!;
    }
    return d.drugName.isNotEmpty ? d.drugName : d.drugId;
  }

  List<_HistoryItem> _buildItems(ValenceAppController ctrl, VlLocale loc) {
    final rev = ctrl.engine.revision;
    final q = _searchQuery.trim().toLowerCase();
    if (_cachedRevision == rev &&
        _cachedQuery == q &&
        _cachedLocale == loc &&
        _cachedLimit == _visibleLimit) {
      return _cachedItems;
    }

    final allDoses = ctrl.engine.doses;
    final filtered = q.isEmpty
        ? allDoses
        : allDoses.where((d) {
            final dispName = _resolveDoseDrugName(
              ctrl.engine,
              d,
              loc,
            ).toLowerCase();
            final routeLoc = getLocalizedRouteLabel(
              d.routeOfAdministration,
              loc,
            ).toLowerCase();
            return dispName.contains(q) ||
                d.drugName.toLowerCase().contains(q) ||
                d.drugId.toLowerCase().contains(q) ||
                routeLoc.contains(q) ||
                d.routeOfAdministration.toLowerCase().contains(q);
          }).toList();

    final map = <String, List<DisplayDose>>{};
    for (final d in filtered) {
      final date = formatDateGroup(d.timestamp);
      map.putIfAbsent(date, () => []).add(d);
    }
    final groups = map.entries.map((e) {
      final sorted = [...e.value]
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final firstDt = DateTime.fromMillisecondsSinceEpoch(
        (sorted.first.timestamp * 1000.0).round(),
      );
      final dayDate = DateTime(firstDt.year, firstDt.month, firstDt.day);
      return (
        dateLabel: e.key,
        dayDate: dayDate,
        dayKey: formatDayKey(dayDate),
        ts: sorted.first.timestamp,
        doses: sorted,
      );
    }).toList()..sort((a, b) => b.ts.compareTo(a.ts));

    var count = 0;
    final items = <_HistoryItem>[];
    for (final g in groups) {
      if (count >= _visibleLimit) break;
      final rem = _visibleLimit - count;
      final visibleDoses = g.doses.length <= rem
          ? g.doses
          : g.doses.sublist(0, rem);
      count += visibleDoses.length;

      final entries = <_HistoryDoseEntry>[
        for (final d in visibleDoses)
          () {
            final matched = ctrl.engine.getDrug(d.drugId);
            final colorKey = resolveSubstanceColorKey(
              groupId: matched?.groupId,
              drugId: d.drugId,
              name: d.drugName,
            );
            final routeLabel = getLocalizedRouteLabel(
              d.routeOfAdministration,
              loc,
            );
            return _HistoryDoseEntry(
              dose: d,
              title: _resolveDoseDrugName(ctrl.engine, d, loc),
              subtitle:
                  '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · $routeLabel',
              colorKey: colorKey,
            );
          }(),
      ];

      items.add(
        _HistoryDayGroup(
          dayDate: g.dayDate,
          dayKey: g.dayKey,
          dateLabel: g.dateLabel,
          entries: entries,
        ),
      );
    }

    final remainingCount = (filtered.length - _visibleLimit).clamp(
      0,
      filtered.length,
    );
    if (remainingCount > 0) {
      items.add(_HistoryLoadMore(remainingCount));
    }

    _cachedRevision = rev;
    _cachedQuery = q;
    _cachedLocale = loc;
    _cachedLimit = _visibleLimit;
    _cachedItems = items;
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.workbench,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final allDoses = ctrl.engine.doses;
        final editingDoseId = ctrl.workbench.editingDoseId;
        final activeDayKey = ctrl.workbench.isMobile
            ? (ctrl.workbench.mobileSheet?.kind == MobileSheetKind.dayDetail
                  ? ctrl.workbench.mobileSheet?.dayKey
                  : null)
            : (ctrl.workbench.activeTab.kind == WorkspaceTabKind.dayDetail
                  ? ctrl.workbench.activeTab.dayKey
                  : null);
        final items = _buildItems(ctrl, loc);

        return Container(
          color: widget.hideHeader ? t.bgBase : t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                PanelHeader(
                  title: msg.history.title,
                  action: VlButton(
                    size: VlButtonSize.md,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'plus',
                    onPressed: () => ctrl.workbench.openAddDoseTab(locale: loc),
                    child: Text(msg.history.recordBtn),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  scale.panePad,
                  0,
                  scale.panePad,
                  8,
                ),
                child: VlInput(
                  value: _searchQuery,
                  shape: VlInputShape.pill,
                  prefixIcon: 'search',
                  clearable: true,
                  placeholder: msg.history.searchPlaceholder,
                  onChanged: (v) => setState(() {
                    _searchQuery = v;
                    _visibleLimit = _pageSize;
                  }),
                ),
              ),
              if (widget.hideHeader)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    4,
                    scale.panePad,
                    4,
                  ),
                  child: FlatSectionHeader(
                    title: msg.history.timelineLabel,
                    meta: msg.history.countText(allDoses.length),
                  ),
                )
              else
                ContextBar(
                  label: msg.history.timelineLabel,
                  meta: msg.history.countText(allDoses.length),
                ),
              Expanded(
                child: items.isEmpty
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: VlEmptyState(
                            compact: true,
                            shape: M3ShapeName.clover4,
                            icon: 'clock',
                            title: _searchQuery.isNotEmpty
                                ? msg.history.emptyFiltered
                                : msg.history.emptyDefault,
                            description: msg.history.emptyDesc,
                          ),
                        ),
                      )
                    : VlScrollArea.scrollable(
                        builder: (context, controller) => ListView.builder(
                          controller: controller,
                          padding: EdgeInsets.fromLTRB(
                            scale.panePad,
                            scale.panePad,
                            scale.panePad,
                            scale.isPhone
                                ? VlDockSheet.dockedClearance(context)
                                : scale.panePad,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            switch (item) {
                              case _HistoryDayGroup():
                                final hasNextDay =
                                    index + 1 < items.length &&
                                    items[index + 1] is _HistoryDayGroup;
                                return DoseDayTimelineBlock(
                                  key: ValueKey('history-day-${item.dayKey}'),
                                  dateLabel: item.dateLabel,
                                  isFirstGroup: index == 0,
                                  isLastGroup: !hasNextDay,
                                  active: activeDayKey == item.dayKey,
                                  editTooltip: msg.tabs.editDose,
                                  onOpenDayDetail: () => ctrl.workbench
                                      .openDayDetail(item.dayDate, loc),
                                  onEditDose: (d) => ctrl.workbench
                                      .openDoseInspector(d.doseId, loc),
                                  entries: [
                                    for (final e in item.entries)
                                      DoseDayTimelineEntry(
                                        dose: e.dose,
                                        timeText: formatTimeHM(
                                          e.dose.timestamp,
                                        ),
                                        dotColor: ctrl.colors
                                            .getSubstanceFlutterColor(
                                              e.colorKey,
                                            ),
                                        title: e.title,
                                        subtitle: e.subtitle,
                                        isEditing:
                                            (!ctrl.workbench.isMobile ||
                                                ctrl
                                                        .workbench
                                                        .mobileSheet
                                                        ?.kind ==
                                                    MobileSheetKind.editDose) &&
                                            editingDoseId == e.dose.doseId,
                                      ),
                                  ],
                                );
                              case _HistoryLoadMore():
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: VlButton(
                                    variant: VlButtonVariant.secondary,
                                    shape: VlButtonShape.morph,
                                    block: true,
                                    onPressed: () => setState(
                                      () => _visibleLimit += _pageSize,
                                    ),
                                    child: Text(
                                      msg.history.loadMore(item.remainingCount),
                                    ),
                                  ),
                                );
                            }
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
