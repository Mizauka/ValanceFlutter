import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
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
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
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
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                PanelHeader(
                  title: msg.history.title,
                  action: VlButton(
                    size: VlButtonSize.xs,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'plus',
                    onPressed: () => ctrl.workbench.openAddDoseTab(locale: loc),
                    child: Text(msg.history.recordBtn),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(scale.panePad),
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
                            vertical: 32,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: t.primary.base,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? msg.history.emptyFiltered
                                    : msg.history.emptyDefault,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontBase,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                msg.history.emptyDesc,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontSm,
                                  height: 1.55,
                                ),
                              ),
                            ],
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
                            for (final g in visibleGroups) ...[
                              GroupSectionBar(
                                title: g.date,
                                count: g.doses.length,
                              ),
                              const SizedBox(height: 3),
                              for (final d in g.doses)
                                _DoseHistoryRow(
                                  dose: d,
                                  displayName: resolveDisplayDrugName(
                                    d.drugId,
                                    d.drugName,
                                    allDrugs,
                                    loc,
                                  ),
                                  routeLabel: getLocalizedRouteLabel(
                                    d.routeOfAdministration,
                                    loc,
                                  ),
                                  active: editingDoseId == d.doseId,
                                  onTap: () => ctrl.workbench.openDoseInspector(
                                    d.doseId,
                                    loc,
                                  ),
                                ),
                              const SizedBox(height: 12),
                            ],
                            if (remainingCount > 0)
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

class _DoseHistoryRow extends StatefulWidget {
  const _DoseHistoryRow({
    required this.dose,
    required this.displayName,
    required this.routeLabel,
    required this.active,
    required this.onTap,
  });

  final DisplayDose dose;
  final String displayName;
  final String routeLabel;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_DoseHistoryRow> createState() => _DoseHistoryRowState();
}

class _DoseHistoryRowState extends State<_DoseHistoryRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: VlMotion.fast,
          curve: VlMotion.standard,
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.fromLTRB(0, 7, 8, 7),
          color: widget.active
              ? t.primary.soft
              : (_hover ? t.bgHover : t.bgHover.withValues(alpha: 0)),
          child: Row(
            children: [
              AnimatedContainer(
                duration: VlMotion.fast,
                curve: VlMotion.decel,
                width: 3,
                height: 28,
                color: widget.active
                    ? t.primary.base
                    : t.primary.base.withValues(alpha: 0),
              ),
              const SizedBox(width: 7),
              Text(
                formatTimeHM(widget.dose.timestamp),
                style: TextStyle(
                  color: t.secondary.text,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatDoseAmount(widget.dose.displayAmount)} ${widget.dose.displayUnit} · ${widget.routeLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              VlIcon('chevron-right', size: 12, color: t.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
