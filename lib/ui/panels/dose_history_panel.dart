import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
import '../../state/substance_colors_store.dart';
import '../../state/workbench_store.dart';
import '../widgets/flat_ui.dart';

class DoseHistoryPanel extends StatefulWidget {
  const DoseHistoryPanel({super.key, this.hideHeader = false});

  final bool hideHeader;

  @override
  State<DoseHistoryPanel> createState() => _DoseHistoryPanelState();
}

sealed class _TimelineRow {
  const _TimelineRow();
}

class _TimelineDateItem extends _TimelineRow {
  const _TimelineDateItem({
    required this.date,
    required this.count,
    required this.isFirst,
    required this.isLast,
  });

  final String date;
  final int count;
  final bool isFirst;
  final bool isLast;
}

class _TimelineDoseItem extends _TimelineRow {
  const _TimelineDoseItem({
    required this.dose,
    required this.title,
    required this.subtitle,
    required this.colorKey,
    required this.isLast,
  });

  final DisplayDose dose;
  final String title;
  final String subtitle;
  final String colorKey;
  final bool isLast;
}

class _TimelineLoadMoreItem extends _TimelineRow {
  const _TimelineLoadMoreItem(this.remainingCount);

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
  List<_TimelineRow> _cachedRows = const [];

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

  List<_TimelineRow> _buildRows(ValenceAppController ctrl, VlLocale loc) {
    final rev = ctrl.engine.revision;
    final q = _searchQuery.trim().toLowerCase();
    if (_cachedRevision == rev &&
        _cachedQuery == q &&
        _cachedLocale == loc &&
        _cachedLimit == _visibleLimit) {
      return _cachedRows;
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
      return (date: e.key, ts: sorted.first.timestamp, doses: sorted);
    }).toList()..sort((a, b) => b.ts.compareTo(a.ts));

    var count = 0;
    final visibleGroups = <({String date, List<DisplayDose> doses})>[];
    for (final g in groups) {
      if (count >= _visibleLimit) break;
      final rem = _visibleLimit - count;
      if (g.doses.length <= rem) {
        visibleGroups.add((date: g.date, doses: g.doses));
        count += g.doses.length;
      } else {
        visibleGroups.add((date: g.date, doses: g.doses.sublist(0, rem)));
        count += rem;
      }
    }
    final remainingCount = (filtered.length - _visibleLimit).clamp(
      0,
      filtered.length,
    );

    final rows = <_TimelineRow>[];
    for (var gi = 0; gi < visibleGroups.length; gi++) {
      final group = visibleGroups[gi];
      rows.add(
        _TimelineDateItem(
          date: group.date,
          count: group.doses.length,
          isFirst: gi == 0,
          isLast:
              gi == visibleGroups.length - 1 &&
              group.doses.isEmpty &&
              remainingCount == 0,
        ),
      );
      for (var di = 0; di < group.doses.length; di++) {
        final d = group.doses[di];
        final matched = ctrl.engine.getDrug(d.drugId);
        final colorKey = resolveSubstanceColorKey(
          groupId: matched?.groupId,
          drugId: d.drugId,
          name: d.drugName,
        );
        final routeLabel = getLocalizedRouteLabel(d.routeOfAdministration, loc);
        rows.add(
          _TimelineDoseItem(
            dose: d,
            title: _resolveDoseDrugName(ctrl.engine, d, loc),
            subtitle:
                '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · $routeLabel',
            colorKey: colorKey,
            isLast:
                gi == visibleGroups.length - 1 &&
                di == group.doses.length - 1 &&
                remainingCount == 0,
          ),
        );
      }
    }
    if (remainingCount > 0) {
      rows.add(_TimelineLoadMoreItem(remainingCount));
    }

    _cachedRevision = rev;
    _cachedQuery = q;
    _cachedLocale = loc;
    _cachedLimit = _visibleLimit;
    _cachedRows = rows;
    return rows;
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
        final rows = _buildRows(ctrl, loc);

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
                child: rows.isEmpty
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
                          itemCount: rows.length,
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            switch (row) {
                              case _TimelineDateItem():
                                return FlatTimelineDateRow(
                                  date: row.date,
                                  count: row.count,
                                  isFirst: row.isFirst,
                                  isLast: row.isLast,
                                );
                              case _TimelineDoseItem():
                                final d = row.dose;
                                return FlatTimelineEntryRow(
                                  timeText: formatTimeHM(d.timestamp),
                                  dotColor: ctrl.colors
                                      .getSubstanceFlutterColor(row.colorKey),
                                  title: row.title,
                                  subtitle: row.subtitle,
                                  active:
                                      (!ctrl.workbench.isMobile ||
                                          ctrl.workbench.mobileSheet?.kind ==
                                              MobileSheetKind.editDose) &&
                                      editingDoseId == d.doseId,
                                  isLast: row.isLast,
                                  onTap: () => ctrl.workbench.openDoseInspector(
                                    d.doseId,
                                    loc,
                                  ),
                                );
                              case _TimelineLoadMoreItem():
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: VlButton(
                                    variant: VlButtonVariant.secondary,
                                    shape: VlButtonShape.morph,
                                    block: true,
                                    onPressed: () => setState(
                                      () => _visibleLimit += _pageSize,
                                    ),
                                    child: Text(
                                      msg.history.loadMore(row.remainingCount),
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
