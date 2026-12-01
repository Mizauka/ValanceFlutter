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

class _DoseHistoryPanelState extends State<DoseHistoryPanel> {
  static const int _pageSize = 80;
  String _searchQuery = '';
  int _visibleLimit = _pageSize;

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
        final allDrugs = ctrl.engine.allDrugs;
        final editingDoseId = ctrl.workbench.editingDoseId;

        final q = _searchQuery.trim().toLowerCase();
        final filtered = q.isEmpty
            ? allDoses
            : allDoses.where((d) {
                final dispName = resolveDisplayDrugName(
                  d.drugId,
                  d.drugName,
                  allDrugs,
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

        // Group by date descending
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
                child: visibleGroups.isEmpty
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
                    : VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          scale.panePad,
                          scale.panePad,
                          scale.panePad,
                          scale.isPhone
                              ? VlDockSheet.dockedClearance(context)
                              : scale.panePad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (
                              var gi = 0;
                              gi < visibleGroups.length;
                              gi++
                            ) ...[
                              FlatTimelineDateRow(
                                date: visibleGroups[gi].date,
                                count: visibleGroups[gi].doses.length,
                                isFirst: gi == 0,
                                isLast:
                                    gi == visibleGroups.length - 1 &&
                                    visibleGroups[gi].doses.isEmpty &&
                                    remainingCount == 0,
                              ),
                              for (
                                var di = 0;
                                di < visibleGroups[gi].doses.length;
                                di++
                              )
                                () {
                                  final d = visibleGroups[gi].doses[di];
                                  final matched = ctrl.engine.getDrug(d.drugId);
                                  final colorKey = resolveSubstanceColorKey(
                                    groupId: matched?.groupId,
                                    drugId: d.drugId,
                                    name: d.drugName,
                                  );
                                  final isVeryLast =
                                      gi == visibleGroups.length - 1 &&
                                      di ==
                                          visibleGroups[gi].doses.length - 1 &&
                                      remainingCount == 0;
                                  final routeLabel = getLocalizedRouteLabel(
                                    d.routeOfAdministration,
                                    loc,
                                  );
                                  return FlatTimelineEntryRow(
                                    timeText: formatTimeHM(d.timestamp),
                                    dotColor: ctrl.colors
                                        .getSubstanceFlutterColor(colorKey),
                                    title: resolveDisplayDrugName(
                                      d.drugId,
                                      d.drugName,
                                      allDrugs,
                                      loc,
                                    ),
                                    subtitle:
                                        '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · $routeLabel',
                                    active:
                                        (!ctrl.workbench.isMobile ||
                                            ctrl.workbench.mobileSheet?.kind ==
                                                MobileSheetKind.editDose) &&
                                        editingDoseId == d.doseId,
                                    isLast: isVeryLast,
                                    onTap: () => ctrl.workbench
                                        .openDoseInspector(d.doseId, loc),
                                  );
                                }(),
                            ],
                            if (remainingCount > 0) ...[
                              const SizedBox(height: 8),
                              VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.morph,
                                block: true,
                                onPressed: () =>
                                    setState(() => _visibleLimit += _pageSize),
                                child: Text(
                                  msg.history.loadMore(remainingCount),
                                ),
                              ),
                            ],
                          ],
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
