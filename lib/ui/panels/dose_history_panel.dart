import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/domain/feeling_correlator.dart';
import '../../features/feelings/domain/feeling_models.dart';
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

sealed class _HistoryListItem {
  const _HistoryListItem();
}

class _HistoryPhaseStripItem extends _HistoryListItem {
  const _HistoryPhaseStripItem(this.buckets);

  final List<FeelingPhaseBucket> buckets;
}

class _HistoryDayGroup extends _HistoryListItem {
  const _HistoryDayGroup({
    required this.dayDate,
    required this.dayKey,
    required this.dateLabel,
    required this.entries,
  });

  final DateTime dayDate;
  final String dayKey;
  final String dateLabel;
  final List<_UnifiedEntry> entries;
}

class _HistoryLoadMore extends _HistoryListItem {
  const _HistoryLoadMore(this.remainingCount);

  final int remainingCount;
}

sealed class _UnifiedEntry {
  const _UnifiedEntry({required this.timestampSec});

  /// Seconds since Unix epoch used for unified chronological sorting.
  final double timestampSec;
}

class _DoseEntry extends _UnifiedEntry {
  _DoseEntry({
    required this.dose,
    required this.title,
    required this.subtitle,
    required this.colorKey,
  }) : super(timestampSec: dose.timestamp);

  final DisplayDose dose;
  final String title;
  final String subtitle;
  final String colorKey;
}

class _FeelingTimelineEntry extends _UnifiedEntry {
  _FeelingTimelineEntry({
    required this.feeling,
    required this.title,
    required this.subtitle,
  }) : super(timestampSec: feeling.timeH * 3600.0);

  final FeelingEntry feeling;
  final String title;
  final String subtitle;
}

class _DoseHistoryPanelState extends State<DoseHistoryPanel> {
  static const int _pageSize = 80;
  String _searchQuery = '';
  int _visibleLimit = _pageSize;
  bool _expandAllShifts = false;
  final Set<String> _removingFeelingIds = <String>{};

  int _cachedEngineRev = -1;
  int _cachedFeelingsCount = -1;
  String _cachedFeelingsHash = '';
  String _cachedQuery = '';
  VlLocale? _cachedLocale;
  int _cachedLimit = -1;
  List<_HistoryListItem> _cachedItems = const [];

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

  List<_HistoryListItem> _buildItems(ValenceAppController ctrl, VlLocale loc) {
    final rev = ctrl.engine.revision;
    final feelings = ctrl.feelings.entries;
    final fHash = feelings.isEmpty
        ? ''
        : '${feelings.first.id}:${feelings.last.id}:${ctrl.feelings.analytics.phaseBuckets.length}';
    final q = _searchQuery.trim().toLowerCase();
    if (_cachedEngineRev == rev &&
        _cachedFeelingsCount == feelings.length &&
        _cachedFeelingsHash == fHash &&
        _cachedQuery == q &&
        _cachedLocale == loc &&
        _cachedLimit == _visibleLimit) {
      return _cachedItems;
    }

    final fMsg = ctrl.messages.feelings;
    final unified = <_UnifiedEntry>[];

    // 1. Doses
    for (final d in ctrl.engine.doses) {
      final dispName = _resolveDoseDrugName(ctrl.engine, d, loc);
      final routeLabel = getLocalizedRouteLabel(d.routeOfAdministration, loc);
      if (q.isNotEmpty) {
        final matched =
            dispName.toLowerCase().contains(q) ||
            d.drugName.toLowerCase().contains(q) ||
            d.drugId.toLowerCase().contains(q) ||
            routeLabel.toLowerCase().contains(q) ||
            d.routeOfAdministration.toLowerCase().contains(q);
        if (!matched) continue;
      }
      final rec = ctrl.engine.getDrug(d.drugId);
      final colorKey = resolveSubstanceColorKey(
        groupId: rec?.groupId,
        drugId: d.drugId,
        name: d.drugName,
      );
      unified.add(
        _DoseEntry(
          dose: d,
          title: dispName,
          subtitle:
              '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · $routeLabel',
          colorKey: colorKey,
        ),
      );
    }

    // 2. Subjective feelings merged onto the exact same timeline
    for (final f in feelings) {
      final zoneLabel = fMsg.zoneLabel(f.zone);
      final tagLabels = [for (final id in f.tags) fMsg.tagLabel(id)];
      if (q.isNotEmpty) {
        final haystack = [
          zoneLabel,
          ...tagLabels,
          f.note,
          fMsg.dockModeFeeling,
        ].join(' ').toLowerCase();
        if (!haystack.contains(q)) continue;
      }
      final title = tagLabels.isEmpty
          ? zoneLabel
          : '$zoneLabel · ${tagLabels.take(2).join(' / ')}';
      final metrics =
          'V ${_signed(f.valence)} · A ${_signed(f.arousal)} · ${(f.spread * 100).round()}%';
      final subtitle = f.note.isNotEmpty ? '${f.note} · $metrics' : metrics;
      unified.add(
        _FeelingTimelineEntry(
          feeling: f,
          title: title,
          subtitle: subtitle,
        ),
      );
    }

    // 3. Group unified entries by calendar day, newest-first
    final map = <String, List<_UnifiedEntry>>{};
    for (final entry in unified) {
      final date = formatDateGroup(entry.timestampSec);
      map.putIfAbsent(date, () => []).add(entry);
    }

    final groups = map.entries.map((e) {
      final sorted = [...e.value]
        ..sort((a, b) => b.timestampSec.compareTo(a.timestampSec));
      final firstDt = DateTime.fromMillisecondsSinceEpoch(
        (sorted.first.timestampSec * 1000.0).round(),
      );
      final dayDate = DateTime(firstDt.year, firstDt.month, firstDt.day);
      return (
        dateLabel: e.key,
        dayDate: dayDate,
        dayKey: formatDayKey(dayDate),
        ts: sorted.first.timestampSec,
        entries: sorted,
      );
    }).toList()..sort((a, b) => b.ts.compareTo(a.ts));

    final items = <_HistoryListItem>[];

    // Sleek compact phase-shift summary strip inside Records page when available
    final phaseBuckets = ctrl.feelings.analytics.phaseBuckets;
    if (q.isEmpty && phaseBuckets.isNotEmpty) {
      items.add(_HistoryPhaseStripItem(phaseBuckets));
    }

    var count = 0;
    for (final g in groups) {
      if (count >= _visibleLimit) break;
      final rem = _visibleLimit - count;
      final visibleEntries = g.entries.length <= rem
          ? g.entries
          : g.entries.sublist(0, rem);
      count += visibleEntries.length;
      items.add(
        _HistoryDayGroup(
          dayDate: g.dayDate,
          dayKey: g.dayKey,
          dateLabel: g.dateLabel,
          entries: visibleEntries,
        ),
      );
    }

    final remainingCount = (unified.length - _visibleLimit).clamp(
      0,
      unified.length,
    );
    if (remainingCount > 0) {
      items.add(_HistoryLoadMore(remainingCount));
    }

    _cachedEngineRev = rev;
    _cachedFeelingsCount = feelings.length;
    _cachedFeelingsHash = fHash;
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
        ctrl.feelings,
        ctrl.colors,
        ctrl.workbench,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final fMsg = msg.feelings;
        final loc = ctrl.locale.locale;
        final totalCount =
            ctrl.engine.doses.length + ctrl.feelings.entries.length;
        final editingDoseId = ctrl.workbench.editingDoseId;
        final activeDayKey = ctrl.workbench.isMobile
            ? (ctrl.workbench.mobileSheet?.kind == MobileSheetKind.dayDetail
                  ? ctrl.workbench.mobileSheet?.dayKey
                  : null)
            : (ctrl.workbench.activeTab.kind == WorkspaceTabKind.dayDetail
                  ? ctrl.workbench.activeTab.dayKey
                  : null);
        final items = _buildItems(ctrl, loc);

        final searchInput = VlInput(
          value: _searchQuery,
          shape: VlInputShape.pill,
          prefixIcon: 'search',
          clearable: true,
          placeholder: msg.history.searchPlaceholder,
          onChanged: (v) => setState(() {
            _searchQuery = v;
            _visibleLimit = _pageSize;
          }),
        );

        final emptyState = VlEmptyState(
          compact: true,
          shape: M3ShapeName.clover4,
          icon: 'clock',
          title: _searchQuery.isNotEmpty
              ? msg.history.emptyFiltered
              : msg.history.emptyDefault,
          description: msg.history.emptyDesc,
        );

        Widget buildTimelineItem(BuildContext context, int index) {
          final item = items[index];
          switch (item) {
            case _HistoryPhaseStripItem():
              return _CompactPhaseShiftStrip(
                buckets: item.buckets,
                ctrl: ctrl,
                msg: fMsg,
                expanded: _expandAllShifts,
                onToggleExpand: () => setState(
                  () => _expandAllShifts = !_expandAllShifts,
                ),
              );
            case _HistoryDayGroup():
              final hasPrevDay =
                  index > 0 && items[index - 1] is _HistoryDayGroup;
              final hasNextDay =
                  index + 1 < items.length &&
                  items[index + 1] is _HistoryDayGroup;
              return VlFlipListTile(
                key: ValueKey('history-flip-${item.dayKey}'),
                itemKey: 'day-${item.dayKey}',
                child: VlDayTimelineGroup<_UnifiedEntry>(
                  key: ValueKey('history-day-${item.dayKey}'),
                  dateLabel: item.dateLabel,
                  isFirstGroup: !hasPrevDay,
                  isLastGroup: !hasNextDay,
                  active: activeDayKey == item.dayKey,
                  entryActionIcon: 'edit',
                  entryActionTooltip: msg.tabs.editDose,
                  onTapGroup: () =>
                      ctrl.workbench.openDayDetail(item.dayDate, loc),
                  onTapGroupWithRect: (rect) => ctrl.workbench.openDayDetail(
                    item.dayDate,
                    loc,
                    sharedTitle: VlSharedTitleSource(
                      rect: rect,
                      fontSize: scale.fontSm,
                      backLabel: msg.nav.mobileDock.records,
                    ),
                  ),
                  onEntryAction: (entry) {
                    switch (entry) {
                      case _DoseEntry():
                        ctrl.workbench.openDoseInspector(
                          entry.dose.doseId,
                          loc,
                        );
                      case _FeelingTimelineEntry():
                        final id = entry.feeling.id;
                        if (_removingFeelingIds.contains(id)) return;
                        setState(() => _removingFeelingIds.add(id));
                    }
                  },
                  entries: [
                    for (final e in item.entries)
                      switch (e) {
                        _DoseEntry() => VlDayTimelineEntry<_UnifiedEntry>(
                          entryKey: ValueKey('dose-entry-${e.dose.doseId}'),
                          item: e,
                          timeText: formatTimeHM(e.dose.timestamp),
                          dotColor: ctrl.colors.getSubstanceFlutterColor(
                            e.colorKey,
                          ),
                          title: e.title,
                          subtitle: e.subtitle,
                          actionIcon: 'edit',
                          actionTooltip: msg.tabs.editDose,
                          isActive:
                              (!ctrl.workbench.isMobile ||
                                  ctrl.workbench.mobileSheet?.kind ==
                                      MobileSheetKind.editDose) &&
                              editingDoseId == e.dose.doseId,
                        ),
                        _FeelingTimelineEntry() =>
                          VlDayTimelineEntry<_UnifiedEntry>(
                            entryKey: ValueKey('feeling-entry-${e.feeling.id}'),
                            item: e,
                            timeText: formatTimeHM(e.timestampSec),
                            dotColor: vlQuadrantColor(
                              e.feeling.valence,
                              e.feeling.arousal,
                              t,
                            ),
                            title: e.title,
                            subtitle: e.subtitle,
                            removing: _removingFeelingIds.contains(
                              e.feeling.id,
                            ),
                            onRemoved: () async {
                              await ctrl.feelings.deleteFeeling(e.feeling.id);
                              if (!mounted) return;
                              setState(
                                () => _removingFeelingIds.remove(e.feeling.id),
                              );
                              ctrl.toast.show(
                                fMsg.deletedToast,
                                tone: VlToastTone.info,
                              );
                            },
                            actionIcon: 'trash',
                            actionTooltip: fMsg.deleteBtn,
                          ),
                      },
                  ],
                ),
              );
            case _HistoryLoadMore():
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: VlButton(
                  variant: VlButtonVariant.secondary,
                  shape: VlButtonShape.morph,
                  block: true,
                  onPressed: () => setState(() => _visibleLimit += _pageSize),
                  child: Text(msg.history.loadMore(item.remainingCount)),
                ),
              );
          }
        }

        if (widget.hideHeader) {
          final headerTop = VlExpandableHeaderTopInset.of(context);
          final bottomPad = scale.isPhone
              ? VlDockSheet.dockedClearance(context)
              : scale.panePad;
          return ColoredBox(
            color: t.bgBase,
            child: VlFlipListScope(
              filterKey: _searchQuery,
              child: VlScrollArea.scrollable(
                builder: (context, controller) => CustomScrollView(
                controller: controller,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      scale.panePad,
                      headerTop,
                      scale.panePad,
                      4,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchInput,
                          const SizedBox(height: 12),
                          FlatSectionHeader(
                            title: msg.history.timelineLabel,
                            meta: msg.history.countText(totalCount),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad),
                      sliver: SliverToBoxAdapter(child: emptyState),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        scale.panePad,
                        scale.panePad,
                        scale.panePad,
                        bottomPad,
                      ),
                      sliver: SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: buildTimelineItem,
                      ),
                    ),
                ],
              ),
            ),
            ),
          );
        }

        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                child: searchInput,
              ),
              ContextBar(
                label: msg.history.timelineLabel,
                meta: msg.history.countText(totalCount),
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
                          child: emptyState,
                        ),
                      )
                    : VlFlipListScope(
                        filterKey: _searchQuery,
                        child: VlScrollArea.scrollable(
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
                            itemBuilder: buildTimelineItem,
                          ),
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

/// Flat, borderless phase-bucketed emotional shift section placed at the top
/// of the unified Records / History page with generous row breathing room and
/// smooth animated expand/collapse.
class _CompactPhaseShiftStrip extends StatelessWidget {
  const _CompactPhaseShiftStrip({
    required this.buckets,
    required this.ctrl,
    required this.msg,
    required this.expanded,
    required this.onToggleExpand,
  });

  final List<FeelingPhaseBucket> buckets;
  final ValenceAppController ctrl;
  final FeelingsMessages msg;
  final bool expanded;
  final VoidCallback onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final primaryRows = buckets.take(3).toList();
    final extraRows = buckets.skip(3).take(7).toList();
    final hasMore = extraRows.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    msg.phaseStatsTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                Text(
                  msg.groupCountBadge(buckets.length),
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (hasMore) ...[
                  const SizedBox(width: 10),
                  VlIconButton(
                    icon: 'chevron-down',
                    iconTurns: expanded ? 0.5 : 0.0,
                    size: VlIconButtonSize.sm,
                    tooltip: expanded ? msg.collapseAdvice : msg.moreTagsBtn,
                    onPressed: onToggleExpand,
                  ),
                ],
              ],
            ),
          ),
          for (var i = 0; i < primaryRows.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
            _CompactPhaseShiftRow(
              bucket: primaryRows[i],
              ctrl: ctrl,
              loc: loc,
              msg: msg,
              scale: scale,
            ),
          ],
          if (hasMore)
            VlCollapse(
              open: expanded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final b in extraRows) ...[
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: t.dividerHairline,
                    ),
                    _CompactPhaseShiftRow(
                      bucket: b,
                      ctrl: ctrl,
                      loc: loc,
                      msg: msg,
                      scale: scale,
                    ),
                  ],
                ],
              ),
            ),
          const FlatSectionDivider(),
        ],
      ),
    );
  }
}

class _CompactPhaseShiftRow extends StatelessWidget {
  const _CompactPhaseShiftRow({
    required this.bucket,
    required this.ctrl,
    required this.loc,
    required this.msg,
    required this.scale,
  });

  final FeelingPhaseBucket bucket;
  final ValenceAppController ctrl;
  final VlLocale loc;
  final FeelingsMessages msg;
  final VlScaleMetrics scale;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final drug = ctrl.engine.getDrug(bucket.drugId);
    final name = drug != null
        ? getDrugPrimaryName(drug, loc)
        : resolveDisplayDrugName(
            bucket.drugId,
            bucket.drugName,
            ctrl.engine.allDrugs,
            loc,
          );
    final dotColor = vlQuadrantColor(bucket.meanValence, bucket.meanArousal, t);
    final vMetric = bucket.hasBaselineDelta
        ? _signedPct(bucket.deltaValence)
        : _signedPct(bucket.meanValence);
    final aMetric = bucket.hasBaselineDelta
        ? _signedPct(bucket.deltaArousal)
        : _signedPct(bucket.meanArousal);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(width: 6, height: 6, color: dotColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$name · ${msg.phaseLabel(bucket.phase)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            msg.deltaVsBaseline(vMetric, aMetric),
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontXs,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '×${bucket.sampleCount}',
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

String _signedPct(double v) {
  final p = (v * 100).round();
  return p >= 0 ? '+$p%' : '$p%';
}
