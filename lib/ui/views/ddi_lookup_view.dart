import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/zh_search_normalizer.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';

/// Dedicated sidebar/drawer page for Drug-Drug Interaction (DDI) lookup,
/// combining the pairwise class checker with the full searchable DDI catalog.
class DdiLookupSidebarPanel extends StatelessWidget {
  const DdiLookupSidebarPanel({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.locale, ctrl.engine, ctrl.prefs]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(
                title: fMsg.ddiNavLabel,
                action: !ctrl.workbench.isMobile
                    ? VlIconButton(
                        icon: 'expand',
                        size: VlIconButtonSize.sm,
                        tooltip: ctrl.messages.help.interactionsTitle(
                          ctrl.visibleDdiInteractions.length,
                        ),
                        onPressed: () =>
                            ctrl.workbench.openDdiLookupTab(ctrl.locale.locale),
                      )
                    : null,
              ),
              Expanded(child: InteractionsLookupSheet(ctrl: ctrl)),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop workspace tab view for browsing all DDI interactions.
class InteractionsLookupView extends StatelessWidget {
  const InteractionsLookupView({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  Widget build(BuildContext context) {
    final totalCount = ctrl.visibleDdiInteractions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkspaceViewHeader(
          title: ctrl.messages.help.interactionsTitle(totalCount),
        ),
        const SizedBox(height: 12),
        InteractionsLookupSheet(ctrl: ctrl, inDesktopTab: true),
      ],
    );
  }
}

class InteractionsLookupSheet extends StatefulWidget {
  const InteractionsLookupSheet({
    super.key,
    required this.ctrl,
    this.onCountChanged,
    this.inDesktopTab = false,
  });

  final ValenceAppController ctrl;
  final ValueChanged<int>? onCountChanged;
  final bool inDesktopTab;

  @override
  State<InteractionsLookupSheet> createState() =>
      InteractionsLookupSheetState();
}

class InteractionsLookupSheetState extends State<InteractionsLookupSheet> {
  String _checkA = 'hrt_endocrine';
  String _checkB = 'alcohol';
  String _search = '';
  String _sevFilter = 'all';
  final Set<String> _expandedKeys = <String>{};

  List<String> _drugsForClass(
    String classId,
    DdiClassInfo? info,
    VlLocale loc,
  ) {
    final names = <String>[];
    final seen = <String>{};
    for (final d in widget.ctrl.engine.allDrugs) {
      if (!widget.ctrl.isDrugVisible(d)) continue;
      if (d.ddiClass == classId) {
        final label = getDrugPrimaryName(d, loc);
        if (seen.add(label)) names.add(label);
      }
    }
    if (names.isEmpty && info != null && info.examples.isNotEmpty) {
      for (final ex in info.examples.split(RegExp(r'[,·]'))) {
        final trimmed = ex.trim();
        if (trimmed.isNotEmpty && seen.add(trimmed)) names.add(trimmed);
      }
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final t = context.vl;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final hMsg = msg.help;
        final loc = ctrl.locale.locale;
        final locName = loc.name;
        final cfg = ctrl.engine.ddiConfig;
        final visibleClasses = ctrl.visibleDdiClasses;
        final visibleInteractions = ctrl.visibleDdiInteractions;
        final classMap = {for (final c in cfg.classes) c.id: c};

        if (visibleClasses.isNotEmpty) {
          if (!visibleClasses.any((c) => c.id == _checkA)) {
            _checkA = visibleClasses.first.id;
          }
          if (!visibleClasses.any((c) => c.id == _checkB)) {
            _checkB = visibleClasses.length > 1
                ? visibleClasses[1].id
                : visibleClasses.first.id;
          }
        }

        String classLabel(String id) {
          final info = classMap[id];
          if (info == null) return id;
          return info.labelForCode(locName);
        }

        final pairInteraction = _checkA == _checkB
            ? null
            : cfg.lookupInteraction(_checkA, _checkB);

        final q = normalizeSearchText(_search.trim());
        final matchedDrugClasses = <String>{};
        if (q.isNotEmpty) {
          for (final d in ctrl.engine.allDrugs) {
            if (!ctrl.isDrugVisible(d)) continue;
            if (d.ddiClass == null || d.ddiClass!.isEmpty) continue;
            if (ctrl.engine.matchesDrugQuery(d, q)) {
              matchedDrugClasses.add(d.ddiClass!);
            }
          }
        }

        final filtered = visibleInteractions.where((item) {
          if (_sevFilter != 'all' && item.severity.name != _sevFilter) {
            return false;
          }
          if (q.isEmpty) return true;
          if (matchedDrugClasses.contains(item.a) ||
              matchedDrugClasses.contains(item.b)) {
            return true;
          }
          final ca = classMap[item.a];
          final cb = classMap[item.b];
          return normalizeSearchText(
            [
              ca?.zhCn ?? '',
              ca?.zhTw ?? '',
              ca?.en ?? '',
              ca?.ja ?? '',
              ca?.examples ?? '',
              cb?.zhCn ?? '',
              cb?.zhTw ?? '',
              cb?.en ?? '',
              cb?.ja ?? '',
              cb?.examples ?? '',
              item.zhCn,
              item.zhTw,
              item.en,
              item.ja,
            ].join(' '),
          ).contains(q);
        }).toList();

        widget.onCountChanged?.call(filtered.length);

        Widget buildCard(int i) {
          final item = filtered[i];
          final key = '${item.a}|${item.b}';
          final expanded = _expandedKeys.contains(key);
          final drugsA = _drugsForClass(item.a, classMap[item.a], loc);
          final drugsB = _drugsForClass(item.b, classMap[item.b], loc);
          return VlFlipListTile(
            key: ValueKey('ddi-flip-$key'),
            itemKey: key,
            child: _AccordionDdiCard(
            pair: '${classLabel(item.a)} + ${classLabel(item.b)}',
            severityLabel: ddiSeverityLabel(item.severity, msg),
            severityColor: ddiSeverityColor(item.severity),
            description: item.summaryForCode(locName),
            classALabel: classLabel(item.a),
            classBLabel: classLabel(item.b),
            drugsA: drugsA,
            drugsB: drugsB,
            exampleDrugsLabel: hMsg.exampleDrugsLabel,
            sources: item.sources,
            sourcesLabel: msg.clinical.ddiSourcesLabel,
            reviewedAtLabel: item.reviewedAt != null
                ? msg.clinical.ddiReviewedAtLabel(item.reviewedAt!)
                : null,
            tintedBg: i.isOdd,
            expanded: expanded,
            onToggle: () => setState(() {
              if (expanded) {
                _expandedKeys.remove(key);
              } else {
                _expandedKeys.add(key);
              }
            }),
          ),
        );
        }

        final pairChecker = visibleClasses.isEmpty
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlatSectionHeader(title: hMsg.checkerTitle),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 360;
                      final selA = VlSelect<String>(
                        value: _checkA,
                        options: [
                          for (final c in visibleClasses)
                            VlSelectOption(
                              value: c.id,
                              label: c.labelForCode(locName),
                            ),
                        ],
                        onChanged: (v) => setState(() => _checkA = v),
                      );
                      final selB = VlSelect<String>(
                        value: _checkB,
                        options: [
                          for (final c in visibleClasses)
                            VlSelectOption(
                              value: c.id,
                              label: c.labelForCode(locName),
                            ),
                        ],
                        onChanged: (v) => setState(() => _checkB = v),
                      );
                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [selA, const SizedBox(height: 6), selB],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: selA),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '+',
                              style: TextStyle(
                                color: t.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(child: selB),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  if (_checkA == _checkB)
                    _DdiPairResultBlock(
                      pair: classLabel(_checkA),
                      severityLabel: hMsg.sameClassLabel,
                      severityColor: ddiSeverityColor(DdiSeverity.caution),
                    )
                  else if (pairInteraction != null)
                    _DdiPairResultBlock(
                      pair:
                          '${classLabel(pairInteraction.a)} + ${classLabel(pairInteraction.b)}',
                      severityLabel: ddiSeverityLabel(
                        pairInteraction.severity,
                        msg,
                      ),
                      severityColor: ddiSeverityColor(pairInteraction.severity),
                      description: pairInteraction.summaryForCode(locName),
                      sources: pairInteraction.sources,
                      sourcesLabel: msg.clinical.ddiSourcesLabel,
                      reviewedAtLabel: pairInteraction.reviewedAt != null
                          ? msg.clinical.ddiReviewedAtLabel(
                              pairInteraction.reviewedAt!,
                            )
                          : null,
                      showMedicalPrompt: isHighRiskDdi(
                        pairInteraction.severity,
                      ),
                    )
                  else
                    _DdiPairResultBlock(
                      pair: '${classLabel(_checkA)} + ${classLabel(_checkB)}',
                      severityLabel: hMsg.lowRiskLabel,
                      severityColor: ddiSeverityColor(DdiSeverity.lowRisk),
                    ),
                  const FlatSectionDivider(),
                ],
              );

        final headerTop = widget.inDesktopTab
            ? 0.0
            : VlExpandableHeaderTopInset.of(context);
        final searchBar = Padding(
          padding: widget.inDesktopTab
              ? const EdgeInsets.only(bottom: 8)
              : EdgeInsets.fromLTRB(12, headerTop, 12, 8),
          child: VlInput(
            key: const ValueKey('ddi-lookup-search-input'),
            value: _search,
            shape: VlInputShape.pill,
            prefixIcon: 'search',
            clearable: true,
            placeholder: hMsg.searchPlaceholder,
            onChanged: (v) => setState(() => _search = v),
          ),
        );

        final scrollableControls = Padding(
          padding: widget.inDesktopTab
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ctrl.engine.hasDdiLoadError) ...[
                VlCalloutBanner(
                  accentColor: t.danger.base,
                  backgroundAlpha: 0.14,
                  icon: 'warning',
                  title: msg.clinical.ddiLoadErrorTitle,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(11, 0, 11, 8),
                      child: Text(
                        '${msg.clinical.ddiLoadErrorPrefix}${ctrl.engine.ddiLoadError!}',
                        style: TextStyle(
                          color: t.danger.text,
                          fontSize: context.vlScale.fontXs,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              pairChecker,
              VlSegmentedControl<String>(
                value: _sevFilter,
                surface: VlSegmentSurface.activity,
                fullWidth: true,
                options: [
                  VlSegmentOption(value: 'all', label: hMsg.sevAll),
                  VlSegmentOption(value: 'danger', label: hMsg.sevDanger),
                  VlSegmentOption(value: 'unsafe', label: hMsg.sevUnsafe),
                  VlSegmentOption(value: 'caution', label: hMsg.sevCaution),
                  VlSegmentOption(value: 'synergy', label: hMsg.sevSynergy),
                ],
                onChanged: (v) => setState(() => _sevFilter = v),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );

        if (widget.inDesktopTab) {
          return VlFlipListScope(
            filterKey: '$_search|$_sevFilter',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchBar,
                scrollableControls,
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) => buildCard(i),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            searchBar,
            Expanded(
              child: VlFlipListScope(
                filterKey: '$_search|$_sevFilter',
                child: VlScrollArea.scrollable(
                  builder: (_, controller) => ListView.builder(
                    controller: controller,
                    primary: false,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      0,
                      0,
                      0,
                      18 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: filtered.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) return scrollableControls;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: buildCard(i - 1),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DdiPairResultBlock extends StatelessWidget {
  const _DdiPairResultBlock({
    required this.pair,
    required this.severityLabel,
    required this.severityColor,
    this.description,
    this.sources = const [],
    this.sourcesLabel = '',
    this.reviewedAtLabel,
    this.showMedicalPrompt = false,
  });

  final String pair;
  final String severityLabel;
  final Color severityColor;
  final String? description;
  final List<String> sources;
  final String sourcesLabel;
  final String? reviewedAtLabel;
  final bool showMedicalPrompt;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return ColoredBox(
      color: t.bgActivity,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: severityColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pair,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.isPhone ? scale.fontMd : 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        VlTag(
                          size: VlTagSize.sm,
                          child: Text(
                            severityLabel,
                            style: TextStyle(
                              color: severityColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (description != null && description!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description!,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.isPhone ? scale.fontXs : 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                    if (sources.isNotEmpty || reviewedAtLabel != null) ...[
                      const SizedBox(height: 6),
                      if (sources.isNotEmpty)
                        Text(
                          '$sourcesLabel: ${sources.join(' · ')}',
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.isPhone ? scale.fontXs : 10.5,
                            height: 1.4,
                          ),
                        ),
                      if (reviewedAtLabel != null) ...[
                        if (sources.isNotEmpty) const SizedBox(height: 2),
                        Text(
                          reviewedAtLabel!,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.isPhone ? scale.fontXs : 10.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                    if (showMedicalPrompt) ...[
                      const SizedBox(height: 8),
                      const HighRiskMedicalPromptBar(compact: true),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccordionDdiCard extends StatelessWidget {
  const _AccordionDdiCard({
    required this.pair,
    required this.severityLabel,
    required this.severityColor,
    required this.description,
    required this.classALabel,
    required this.classBLabel,
    required this.drugsA,
    required this.drugsB,
    required this.exampleDrugsLabel,
    required this.sources,
    required this.sourcesLabel,
    this.reviewedAtLabel,
    required this.tintedBg,
    required this.expanded,
    required this.onToggle,
  });

  final String pair;
  final String severityLabel;
  final Color severityColor;
  final String description;
  final String classALabel;
  final String classBLabel;
  final List<String> drugsA;
  final List<String> drugsB;
  final String exampleDrugsLabel;
  final List<String> sources;
  final String sourcesLabel;
  final String? reviewedAtLabel;
  final bool tintedBg;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: ColoredBox(
        color: tintedBg ? t.bgActivity : t.bgSurface,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: severityColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pair,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.isPhone ? scale.fontMd : 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          VlTag(
                            size: VlTagSize.sm,
                            child: Text(
                              severityLabel,
                              style: TextStyle(
                                color: severityColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AnimatedRotation(
                            turns: expanded ? 0.5 : 0.0,
                            duration: VlMotion.reducedOf(context)
                                ? Duration.zero
                                : VlMotion.normal,
                            curve: VlMotion.decel,
                            child: VlIcon(
                              'chevron-down',
                              size: 13,
                              color: t.textMuted,
                            ),
                          ),
                        ],
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: scale.isPhone ? scale.fontXs : 11,
                            height: 1.5,
                          ),
                        ),
                      ],
                      VlCollapse(
                        open: expanded,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (drugsA.isNotEmpty)
                                _DrugChipGroup(
                                  heading: '$classALabel ($exampleDrugsLabel)',
                                  drugs: drugsA,
                                ),
                              if (drugsA.isNotEmpty && drugsB.isNotEmpty)
                                const SizedBox(height: 6),
                              if (drugsB.isNotEmpty)
                                _DrugChipGroup(
                                  heading: '$classBLabel ($exampleDrugsLabel)',
                                  drugs: drugsB,
                                ),
                              if (sources.isNotEmpty ||
                                  reviewedAtLabel != null) ...[
                                const SizedBox(height: 8),
                                if (sources.isNotEmpty)
                                  Text(
                                    '$sourcesLabel: ${sources.join(' · ')}',
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: scale.isPhone
                                          ? scale.fontXs
                                          : 10.5,
                                      height: 1.4,
                                    ),
                                  ),
                                if (reviewedAtLabel != null) ...[
                                  if (sources.isNotEmpty)
                                    const SizedBox(height: 2),
                                  Text(
                                    reviewedAtLabel!,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: scale.isPhone
                                          ? scale.fontXs
                                          : 10.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrugChipGroup extends StatelessWidget {
  const _DrugChipGroup({required this.heading, required this.drugs});

  final String heading;
  final List<String> drugs;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final shown = drugs.take(18).toList();
    final extra = drugs.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.isPhone ? scale.fontXs : 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          runSpacing: 4,
          children: [
            for (final name in shown)
              VlTag(size: VlTagSize.sm, child: Text(name)),
            if (extra > 0) VlTag(size: VlTagSize.sm, child: Text('+$extra')),
          ],
        ),
      ],
    );
  }
}
