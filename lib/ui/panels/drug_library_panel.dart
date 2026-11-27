import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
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
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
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
                    size: VlButtonSize.xs,
                    variant: VlButtonVariant.secondary,
                    shape: VlButtonShape.morph,
                    icon: 'plus',
                    onPressed: () =>
                        ctrl.workbench.openCustomDrugTab(locale: loc),
                    child: Text(msg.library.customBtn),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(scale.panePad),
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
                padding: EdgeInsets.fromLTRB(
                  scale.panePad,
                  0,
                  scale.panePad,
                  8,
                ),
                child: VlSegmentedControl<String>(
                  value: _activeSource,
                  surface: VlSegmentSurface.surface,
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
                          0,
                          scale.panePad,
                          scale.isPhone ? 120 : scale.panePad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final cat in categories) ...[
                              _buildCategory(
                                ctrl: ctrl,
                                cat: cat,
                                loc: loc,
                                msg: msg,
                              ),
                              const SizedBox(height: 6),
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
    final t = context.vl;
    final scale = context.vlScale;
    final expanded =
        _search.trim().isNotEmpty ||
        _activeSource != 'all' ||
        _expanded.contains(cat.source);
    final limit = _limits[cat.source] ?? _pageSize;
    final visible = cat.drugs.length > limit
        ? cat.drugs.sublist(0, limit)
        : cat.drugs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: () => setState(() {
            if (_expanded.contains(cat.source)) {
              _expanded.remove(cat.source);
            } else {
              _expanded.add(cat.source);
            }
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            color: t.bgActivity,
            child: Row(
              children: [
                Transform.rotate(
                  angle: expanded ? 1.5708 : 0.0,
                  child: VlIcon('chevron-right', size: 13, color: t.textMuted),
                ),
                const SizedBox(width: 6),
                VlIcon(
                  expanded ? 'folder-open' : 'folder',
                  size: 14,
                  color: t.secondary.text,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    cat.label,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w800,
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
                    '${cat.drugs.length}',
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
        if (expanded) ...[
          const SizedBox(height: 2),
          for (final d in visible)
            _DrugFileRow(
              drug: d,
              primaryName: getDrugPrimaryName(d, loc),
              secondaryName: getDrugSecondaryName(d, loc),
              active: _selectedId == d.drugId,
              onTap: () {
                setState(() => _selectedId = d.drugId);
                ctrl.workbench.openDrugDetailTab(d, loc);
              },
            ),
          if (limit < cat.drugs.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: VlButton(
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.rect,
                block: true,
                onPressed: () =>
                    setState(() => _limits[cat.source] = limit + _pageSize),
                child: Text(msg.library.loadMore(cat.drugs.length - limit)),
              ),
            ),
        ],
      ],
    );
  }
}

class _DrugFileRow extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(top: 1),
        padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
        color: active ? t.secondary.soft : Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 3,
              height: 22,
              color: active ? t.secondary.base : Colors.transparent,
            ),
            const SizedBox(width: 8),
            VlIcon('pill', size: 13, color: t.secondary.text),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: primaryName,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (secondaryName.isNotEmpty)
                      TextSpan(
                        text: ' · $secondaryName',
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
            if (drug.tags.isNotEmpty) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: t.primary.soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  drug.tags.first,
                  style: TextStyle(
                    color: t.primary.text,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (drug.groupId.isNotEmpty ||
                (drug.category ?? '').isNotEmpty) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: t.bgChip,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  drug.groupId.isNotEmpty ? drug.groupId : drug.category!,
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
              drug.doseUnit,
              style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
            ),
          ],
        ),
      ),
    );
  }
}
