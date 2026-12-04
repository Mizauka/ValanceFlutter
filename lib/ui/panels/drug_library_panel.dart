import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/workbench_store.dart';
import '../widgets/drug_library_categories.dart';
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
  int _sourceDirection = 1;
  String? _selectedId;
  final Set<String> _expanded = {'hrt', 'custom'};
  final Map<String, int> _limits = {};

  int _cachedRevision = -1;
  Set<JournalGroup>? _cachedGroups;
  String _cachedSource = '';
  String _cachedSearch = '';
  VlLocale? _cachedLocale;
  List<DrugCategoryBucket> _cachedCategories = const [];

  List<DrugCategoryBucket> _resolveCategories({
    required ValenceAppController ctrl,
    required Set<JournalGroup> visibleJournalGroups,
    required String activeSource,
    required String queryLower,
    required VlLocale loc,
    required TvpMessages msg,
  }) {
    final rev = ctrl.engine.revision;
    if (_cachedRevision == rev &&
        _cachedSource == activeSource &&
        _cachedSearch == queryLower &&
        _cachedLocale == loc &&
        _cachedGroups != null &&
        _cachedGroups!.length == visibleJournalGroups.length &&
        _cachedGroups!.containsAll(visibleJournalGroups)) {
      return _cachedCategories;
    }

    final categories = resolveDrugCategories(
      ctrl: ctrl,
      visibleJournalGroups: visibleJournalGroups,
      activeSource: activeSource,
      queryLower: queryLower,
      loc: loc,
      msg: msg,
    );

    _cachedRevision = rev;
    _cachedGroups = Set<JournalGroup>.of(visibleJournalGroups);
    _cachedSource = activeSource;
    _cachedSearch = queryLower;
    _cachedLocale = loc;
    _cachedCategories = categories;
    return categories;
  }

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
        final visibleJournalGroups = ctrl.prefs.enabledJournalGroups;
        final allowJournal = visibleJournalGroups.isNotEmpty;
        if (!allowJournal && _activeSource == 'journal') {
          _activeSource = 'all';
        }

        String sourceLabel(String id) => resolveDrugSourceLabel(id, loc, msg);

        final sourceOptions = <VlSegmentOption<String>>[
          VlSegmentOption(value: 'all', label: sourceLabel('all')),
          VlSegmentOption(value: 'hrt', label: sourceLabel('hrt')),
          if (allowJournal)
            VlSegmentOption(value: 'journal', label: sourceLabel('journal')),
          VlSegmentOption(value: 'custom', label: sourceLabel('custom')),
        ];

        final q = _search.trim().toLowerCase();
        final categories = _resolveCategories(
          ctrl: ctrl,
          visibleJournalGroups: visibleJournalGroups,
          activeSource: _activeSource,
          queryLower: q,
          loc: loc,
          msg: msg,
        );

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
                  onChanged: (src) {
                    final order = ['all', 'hrt', 'journal', 'custom'];
                    final from = order.indexOf(_activeSource);
                    final to = order.indexOf(src);
                    setState(() {
                      _sourceDirection = to >= from ? 1 : -1;
                      _activeSource = src;
                      _limits.clear();
                    });
                  },
                ),
              ),
              Expanded(
                child: VlTransitionSwitcher(
                  activeKey: _activeSource,
                  direction: _sourceDirection,
                  preset: VlTransitionPreset.slideFadeH,
                  child: categories.isEmpty
                      ? Center(
                          child: Text(
                            msg.library.emptyTitle,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontBase,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : VlFlipListScope(
                          filterKey: '$_search|$_activeSource',
                          child: VlScrollArea(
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
    required ({String id, String label, List<DrugRecord> drugs}) cat,
    required VlLocale loc,
    required TvpMessages msg,
  }) {
    final expanded = _search.trim().isNotEmpty || _expanded.contains(cat.id);
    final limit = _limits[cat.id] ?? _pageSize;
    final visible = cat.drugs.length > limit
        ? cat.drugs.sublist(0, limit)
        : cat.drugs;

    return VlFolderSection(
      key: ValueKey('drug-cat-${cat.id}'),
      label: cat.label,
      count: cat.drugs.length,
      expanded: expanded,
      onExpandedChanged: (next) => setState(() {
        if (next) {
          _expanded.add(cat.id);
        } else {
          _expanded.remove(cat.id);
        }
      }),
      bodyPadding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            VlFlipListTile(
              key: ValueKey('drug-flip-${visible[i].drugId}'),
              itemKey: visible[i].drugId,
              child: _DrugFileRow(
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
                onTapWithTitleRect: (rect) {
                  final scale = context.vlScale;
                  setState(() => _selectedId = visible[i].drugId);
                  ctrl.workbench.openDrugDetailTab(
                    visible[i],
                    loc,
                    sharedTitle: VlSharedTitleSource(
                      rect: rect,
                      fontSize: scale.isPhone ? scale.fontBase : 14,
                      backLabel: msg.nav.activity.library,
                    ),
                  );
                },
              ),
            ),
          ],
          if (limit < cat.drugs.length)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 8, 2),
              child: VlButton(
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                onPressed: () =>
                    setState(() => _limits[cat.id] = limit + _pageSize),
                child: Text(msg.library.loadMore(cat.drugs.length - limit)),
              ),
            ),
        ],
      ),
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
    this.onTapWithTitleRect,
  });

  final DrugRecord drug;
  final String primaryName;
  final String secondaryName;
  final bool active;
  final VoidCallback onTap;
  final ValueChanged<Rect>? onTapWithTitleRect;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return VlTreeFileRow(
      title: primaryName,
      subtitle: secondaryName,
      icon: 'pill',
      active: active,
      onTap: onTap,
      onTapWithTitleRect: onTapWithTitleRect,
      trailing: [
        if (drug.tags.isNotEmpty)
          VlPillBadge(
            label: drug.tags.first,
            tone: VlTone.primary,
            fontSize: scale.isPhone ? 16 : 10.5,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          ),
        if (drug.groupId.isNotEmpty || (drug.category ?? '').isNotEmpty)
          VlPillBadge(
            label: drug.groupId.isNotEmpty ? drug.groupId : drug.category!,
            tone: VlTone.neutral,
            fontSize: scale.isPhone ? 16 : 10.5,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 1),
          child: Text(
            drug.doseUnit,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.isPhone ? scale.fontXs : 11,
            ),
          ),
        ),
      ],
    );
  }
}
