import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/workbench_store.dart';
import '../widgets/flat_ui.dart';

class DrugLibraryPanel extends StatefulWidget {
  const DrugLibraryPanel({super.key, this.hideHeader = false});

  final bool hideHeader;

  @override
  State<DrugLibraryPanel> createState() => _DrugLibraryPanelState();
}

class _DrugLibraryPanelState extends State<DrugLibraryPanel> {
  static const int _pageSize = 80;
  String _search = '';
  String _activeSource = 'all';
  String? _selectedId;
  final Set<DrugSource> _expanded = {DrugSource.hrt, DrugSource.custom};
  final Map<DrugSource, int> _limits = {};

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.prefs,
        ctrl.workbench,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final allowJournal = ctrl.prefs.showJournalDrugs;
        if (!allowJournal && _activeSource == 'journal') {
          _activeSource = 'all';
        }

        final sourceOptions = <VlSegmentOption<String>>[
          VlSegmentOption(value: 'all', label: msg.drugSources['all']!),
          VlSegmentOption(value: 'hrt', label: msg.drugSources['hrt']!),
          VlSegmentOption(value: 'custom', label: msg.drugSources['custom']!),
          if (allowJournal)
            VlSegmentOption(
              value: 'journal',
              label: msg.drugSources['journal']!,
            ),
        ];

        final q = _search.trim().toLowerCase();
        final filtered = ctrl.engine.allDrugs.where((d) {
          if (!allowJournal && d.source == DrugSource.journal) return false;
          if (_activeSource != 'all' && d.source.name != _activeSource) {
            return false;
          }
          return ctrl.engine.matchesDrugQuery(d, q);
        }).toList();

        final hrt = filtered.where((d) => d.source == DrugSource.hrt).toList();
        final custom = filtered
            .where((d) => d.source == DrugSource.custom)
            .toList();
        final journal = filtered
            .where((d) => d.source == DrugSource.journal)
            .toList();

        final categories =
            <({DrugSource source, String label, List<DrugRecord> drugs})>[
              if (hrt.isNotEmpty)
                (
                  source: DrugSource.hrt,
                  label: msg.drugSources['hrt']!,
                  drugs: hrt,
                ),
              if (custom.isNotEmpty)
                (
                  source: DrugSource.custom,
                  label: msg.drugSources['custom']!,
                  drugs: custom,
                ),
              if (journal.isNotEmpty)
                (
                  source: DrugSource.journal,
                  label: msg.drugSources['journal']!,
                  drugs: journal,
                ),
            ];

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                PanelHeader(
                  title: msg.library.title,
                  action: VlButton(
                    size: VlButtonSize.md,
                    variant: VlButtonVariant.secondary,
                    shape: VlButtonShape.pill,
                    icon: 'plus',
                    onPressed: () =>
                        ctrl.workbench.openCustomDrugTab(locale: loc),
                    child: Text(msg.library.customBtn),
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
                  value: _search,
                  shape: VlInputShape.pill,
                  prefixIcon: 'search',
                  clearable: true,
                  placeholder: msg.library.searchPlaceholder,
                  onChanged: (v) => setState(() {
                    _search = v;
                    _limits.clear();
                  }),
                ),
              ),
              Padding(
                // The scroll area already contributes its top panePad. Do
                // not add a second bottom gap here or the first category is
                // pushed down by two stacked margins.
                padding: EdgeInsets.symmetric(horizontal: scale.panePad),
                child: VlSegmentedControl<String>(
                  value: _activeSource,
                  size: VlSegmentSize.md,
                  surface: VlSegmentSurface.activity,
                  fullWidth: true,
                  options: sourceOptions,
                  onChanged: (src) => setState(() {
                    _activeSource = src;
                    _limits.clear();
                  }),
                ),
              ),
              Expanded(
                child: categories.isEmpty
                    ? Center(
                        child: Text(
                          msg.library.emptyTitle,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontBase,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          scale.panePad,
                          scale.panePad,
                          scale.panePad,
                          scale.isPhone ? 120 : scale.panePad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < categories.length; i++) ...[
                              if (i > 0) const SizedBox(height: 2),
                              _buildCategory(
                                ctrl: ctrl,
                                cat: categories[i],
                                loc: loc,
                                msg: msg,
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

  Widget _buildCategory({
    required ValenceAppController ctrl,
    required ({DrugSource source, String label, List<DrugRecord> drugs}) cat,
    required VlLocale loc,
    required TvpMessages msg,
  }) {
    final expanded =
        _search.trim().isNotEmpty ||
        _activeSource != 'all' ||
        _expanded.contains(cat.source);
    final limit = _limits[cat.source] ?? _pageSize;
    final visible = cat.drugs.length > limit
        ? cat.drugs.sublist(0, limit)
        : cat.drugs;

    return Column(
      key: ValueKey('drug-cat-${cat.source.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DrugFolderRow(
          label: cat.label,
          count: cat.drugs.length,
          expanded: expanded,
          onTap: () => setState(() {
            if (_expanded.contains(cat.source)) {
              _expanded.remove(cat.source);
            } else {
              _expanded.add(cat.source);
            }
          }),
        ),
        VlCollapse(
          open: expanded,
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 2),
                  _DrugFileRow(
                    drug: visible[i],
                    primaryName: getDrugPrimaryName(visible[i], loc),
                    secondaryName: getDrugSecondaryName(visible[i], loc),
                    active: ctrl.workbench.isMobile
                        ? (ctrl.workbench.mobileSheet?.kind ==
                                  MobileSheetKind.drugDetail &&
                              ctrl.workbench.mobileSheet?.drugId ==
                                  visible[i].drugId)
                        : _selectedId == visible[i].drugId,
                    onTap: () {
                      setState(() => _selectedId = visible[i].drugId);
                      ctrl.workbench.openDrugDetailTab(visible[i], loc);
                    },
                  ),
                ],
                if (limit < cat.drugs.length)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 4, 8, 2),
                    child: VlButton(
                      variant: VlButtonVariant.secondary,
                      shape: VlButtonShape.morph,
                      block: true,
                      onPressed: () => setState(
                        () => _limits[cat.source] = limit + _pageSize,
                      ),
                      child: Text(
                        msg.library.loadMore(cat.drugs.length - limit),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DrugFolderRow extends StatefulWidget {
  const _DrugFolderRow({
    required this.label,
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool expanded;
  final VoidCallback onTap;

  @override
  State<_DrugFolderRow> createState() => _DrugFolderRowState();
}

class _DrugFolderRowState extends State<_DrugFolderRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: VlMotion.decel,
        clipBehavior: Clip.antiAlias,
        height: scale.rowHeight,
        decoration: BoxDecoration(
          color: _hover
              ? t.bgHover.withValues(alpha: 0.42)
              : t.bgHover.withValues(alpha: 0),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: t.primary.base.withValues(alpha: 0.18),
            highlightColor: t.primary.base.withValues(alpha: 0.08),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 14,
                    child: AnimatedRotation(
                      turns: widget.expanded ? 0.25 : 0.0,
                      duration: const Duration(milliseconds: 280),
                      curve: VlMotion.decel,
                      child: VlIcon(
                        'chevron-right',
                        size: 13,
                        color: widget.expanded ? t.primary.text : t.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  VlIcon(
                    widget.expanded ? 'folder-open' : 'folder',
                    size: 14,
                    color: t.primary.base,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontBase,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: t.secondary.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${widget.count}',
                      style: TextStyle(
                        color: t.secondary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrugFileRow extends StatefulWidget {
  const _DrugFileRow({
    required this.drug,
    required this.primaryName,
    required this.secondaryName,
    required this.active,
    required this.onTap,
  });

  final DrugRecord drug;
  final String primaryName;
  final String secondaryName;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_DrugFileRow> createState() => _DrugFileRowState();
}

class _DrugFileRowState extends State<_DrugFileRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: AnimatedContainer(
        duration: VlMotion.fast,
        curve: VlMotion.standard,
        clipBehavior: Clip.antiAlias,
        height: scale.rowHeight,
        decoration: BoxDecoration(
          color: widget.active
              ? t.primary.soft
              : _hover
              ? t.bgHover.withValues(alpha: 0.42)
              : t.bgHover.withValues(alpha: 0),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: t.primary.base.withValues(alpha: 0.18),
            highlightColor: t.primary.base.withValues(alpha: 0.08),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: AnimatedContainer(
                    duration: VlMotion.fast,
                    curve: VlMotion.decel,
                    color: widget.active
                        ? t.primary.base
                        : t.primary.base.withValues(alpha: 0),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 22, right: 8),
                  child: Row(
                    children: [
                      VlIcon('pill', size: 13, color: t.secondary.text),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: widget.primaryName,
                                style: TextStyle(
                                  color: widget.active || _hover
                                      ? t.textPrimary
                                      : t.textSecondary,
                                  fontSize: scale.fontBase,
                                  fontWeight: widget.active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              if (widget.secondaryName.isNotEmpty)
                                TextSpan(
                                  text: ' · ${widget.secondaryName}',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.drug.tags.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: t.primary.soft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            widget.drug.tags.first,
                            style: TextStyle(
                              color: t.primary.text,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      if (widget.drug.groupId.isNotEmpty ||
                          (widget.drug.category ?? '').isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: t.bgChip,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            widget.drug.groupId.isNotEmpty
                                ? widget.drug.groupId
                                : widget.drug.category!,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 5),
                      Text(
                        widget.drug.doseUnit,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: scale.fontXs,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
