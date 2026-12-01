import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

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
  String _search = '';
  late String _activeSource;
  int _displayedCount = 60;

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

        String sourceLabel(String id) {
          final zh = loc == VlLocale.zhCN || loc == VlLocale.zhTW;
          if (id == 'hrt') return zh ? '一般' : 'General';
          if (id == 'journal') return zh ? '精神类' : 'Psychoactive';
          return msg.drugSources[id] ?? id;
        }

        final sourceOptions = <VlSegmentOption<String>>[
          VlSegmentOption(value: 'all', label: sourceLabel('all')),
          VlSegmentOption(value: 'hrt', label: sourceLabel('hrt')),
          if (allowJournal)
            VlSegmentOption(value: 'journal', label: sourceLabel('journal')),
          VlSegmentOption(value: 'custom', label: sourceLabel('custom')),
        ];

        final q = _search.trim().toLowerCase();
        final filtered = ctrl.engine.allDrugs.where((d) {
          if (d.source == DrugSource.journal &&
              (d.journalGroup == null ||
                  !visibleJournalGroups.contains(d.journalGroup))) {
            return false;
          }
          if (_activeSource != 'all' && d.source.name != _activeSource) {
            return false;
          }
          return ctrl.engine.matchesDrugQuery(d, q);
        }).toList();

        final displayDrugs = filtered.length > _displayedCount
            ? filtered.sublist(0, _displayedCount)
            : filtered;
        final hasMore = _displayedCount < filtered.length;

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
                      _displayedCount = 60;
                    }),
                  ),
                  const SizedBox(height: 8),
                  VlSegmentedControl<String>(
                    value: _activeSource,
                    size: VlSegmentSize.md,
                    surface: VlSegmentSurface.activity,
                    fullWidth: true,
                    options: sourceOptions,
                    onChanged: (s) => setState(() {
                      _activeSource = s;
                      _displayedCount = 60;
                    }),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final d in displayDrugs)
                            DrugPickRow(
                              drug: d,
                              loc: loc,
                              active: widget.selectedDrugId == d.drugId,
                              onTap: () => widget.onSelect(d),
                            ),
                          if (hasMore)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.morph,
                                block: true,
                                onPressed: () =>
                                    setState(() => _displayedCount += 60),
                                child: Text(
                                  df.loadMore(
                                    filtered.length - _displayedCount,
                                  ),
                                ),
                              ),
                            ),
                        ],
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
}

class DrugPickRow extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final primary = getDrugPrimaryName(drug, loc);
    final secondary = getDrugSecondaryName(drug, loc);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
        color: active ? t.primary.soft : Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 3,
              height: 22,
              color: active ? t.primary.base : Colors.transparent,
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
            if (drug.groupId.isNotEmpty ||
                (drug.category ?? '').isNotEmpty) ...[
              const SizedBox(width: 6),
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
                    fontSize: scale.isPhone ? 16 : 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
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
