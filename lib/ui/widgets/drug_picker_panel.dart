import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import 'drug_library_categories.dart';

/// Shared substance picker used by both DoseFormView and PlanEditorView.
class DrugPickerPanel extends StatefulWidget {
  const DrugPickerPanel({
    super.key,
    required this.selectedDrugId,
    required this.onSelect,
    this.initialSource = 'all',
    this.height,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(10),
    this.searchPlaceholder,
    this.emptyText,
  });

  final String? selectedDrugId;
  final ValueChanged<DrugRecord> onSelect;
  final String initialSource;
  final double? height;
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;
  final String? searchPlaceholder;
  final String? emptyText;

  @override
  State<DrugPickerPanel> createState() => _DrugPickerPanelState();
}

class _DrugPickerPanelState extends State<DrugPickerPanel> {
  static const int _pageSize = 60;
  String _search = '';
  late String _activeSource;
  int _sourceDirection = 1;
  final Set<String> _expanded = {'hrt', 'custom'};
  final Map<String, int> _limits = {};

  @override
  void initState() {
    super.initState();
    _activeSource = widget.initialSource;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final df = msg.doseForm;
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
        final resolvedPad = widget.padding.resolve(Directionality.of(context));
        final categories = resolveDrugCategories(
          ctrl: ctrl,
          visibleJournalGroups: visibleJournalGroups,
          activeSource: _activeSource,
          queryLower: q,
          loc: loc,
          msg: msg,
        );

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: widget.padding,
              child: Column(
                children: [
                  VlInput(
                    value: _search,
                    shape: VlInputShape.pill,
                    prefixIcon: 'search',
                    clearable: true,
                    placeholder:
                        widget.searchPlaceholder ?? df.searchPlaceholder,
                    onChanged: (v) => setState(() {
                      _search = v;
                      _limits.clear();
                    }),
                  ),
                  const SizedBox(height: 8),
                  VlSegmentedControl<String>(
                    value: _activeSource,
                    size: VlSegmentSize.md,
                    surface: VlSegmentSurface.activity,
                    fullWidth: true,
                    options: sourceOptions,
                    onChanged: (s) {
                      final order = ['all', 'hrt', 'journal', 'custom'];
                      final from = order.indexOf(_activeSource);
                      final to = order.indexOf(s);
                      setState(() {
                        _sourceDirection = to >= from ? 1 : -1;
                        _activeSource = s;
                        _limits.clear();
                      });
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: VlTransitionSwitcher(
                activeKey: _activeSource,
                direction: _sourceDirection,
                preset: VlTransitionPreset.slideFadeH,
                child: categories.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            widget.emptyText ?? msg.library.emptyTitle,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontSm,
                            ),
                          ),
                        ),
                      )
                    : VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          resolvedPad.left,
                          6,
                          resolvedPad.right,
                          resolvedPad.bottom,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < categories.length; i++) ...[
                              if (i > 0) const SizedBox(height: 2),
                              _buildCategory(
                                cat: categories[i],
                                loc: loc,
                                df: df,
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
            ),
          ],
        );

        return Container(
          height: widget.height,
          color: widget.backgroundColor ?? t.bgSurface,
          child: content,
        );
      },
    );
  }

  Widget _buildCategory({
    required DrugCategoryBucket cat,
    required VlLocale loc,
    required DoseFormMessages df,
  }) {
    final expanded = _search.trim().isNotEmpty || _expanded.contains(cat.id);
    final limit = _limits[cat.id] ?? _pageSize;
    final visible = cat.drugs.length > limit
        ? cat.drugs.sublist(0, limit)
        : cat.drugs;

    return VlFolderSection(
      key: ValueKey('picker-cat-${cat.id}'),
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
          for (final d in visible)
            DrugPickRow(
              drug: d,
              loc: loc,
              active: widget.selectedDrugId == d.drugId,
              onTap: () => widget.onSelect(d),
            ),
          if (limit < cat.drugs.length)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
              child: VlButton(
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                onPressed: () =>
                    setState(() => _limits[cat.id] = limit + _pageSize),
                child: Text(df.loadMore(cat.drugs.length - limit)),
              ),
            ),
        ],
      ),
    );
  }
}

class DrugPickRow extends StatefulWidget {
  const DrugPickRow({
    super.key,
    required this.drug,
    required this.loc,
    required this.active,
    required this.onTap,
  });

  final DrugRecord drug;
  final VlLocale loc;
  final bool active;
  final VoidCallback onTap;

  @override
  State<DrugPickRow> createState() => _DrugPickRowState();
}

class _DrugPickRowState extends State<DrugPickRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final primary = getDrugPrimaryName(widget.drug, widget.loc);
    final secondary = getDrugSecondaryName(widget.drug, widget.loc);

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: MouseRegion(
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: VlMotion.fast,
                      curve: VlMotion.decel,
                      width: 3,
                      height: 22,
                      color: widget.active
                          ? t.primary.base
                          : t.primary.base.withValues(alpha: 0),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: primary,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (secondary.isNotEmpty)
                              TextSpan(
                                text: ' · $secondary',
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
                    if (widget.drug.groupId.isNotEmpty ||
                        (widget.drug.category ?? '').isNotEmpty) ...[
                      const SizedBox(width: 6),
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
                            fontSize: scale.isPhone ? 16 : 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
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
            ),
          ),
        ),
      ),
    );
  }
}
