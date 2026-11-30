import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import 'curve_workspace.dart';

class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  String _checkA = 'hrt_endocrine';
  String _checkB = 'alcohol_ghb';

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final hMsg = msg.help;
        final loc = ctrl.locale.locale;
        final locName = loc.name;
        final includeJournal = ctrl.prefs.showJournalDrugs;
        final cfg = ctrl.engine.ddiConfig;
        final visibleClasses = cfg.visibleClasses(
          includeJournal: includeJournal,
        );
        final visibleInteractions = cfg.visibleInteractions(
          includeJournal: includeJournal,
        );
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

        final activeWarnings = ctrl.engine.activeDdiWarnings;

        final pairInteraction = _checkA == _checkB
            ? null
            : cfg.lookupInteraction(_checkA, _checkB);

        final body = Padding(
          padding: widget.inSidebar
              ? EdgeInsets.fromLTRB(scale.panePad, 0, scale.panePad, 16)
              : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (activeWarnings.isNotEmpty) ...[
                ActiveDdiAlertPanel(
                  warnings: activeWarnings,
                  allDrugs: ctrl.engine.allDrugs,
                  loc: loc,
                  msg: msg,
                ),
                const FlatSectionDivider(),
              ],

              // Pairwise Checker (flat, aligned flush to page rail)
              FlatSectionHeader(title: hMsg.checkerTitle),
              const SizedBox(height: 10),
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
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(child: selB),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              if (_checkA == _checkB)
                _DdiCard(
                  pair: classLabel(_checkA),
                  severityLabel: hMsg.sameClassLabel,
                  severityColor: ddiSeverityColor(DdiSeverity.caution),
                  tintedBg: true,
                )
              else if (pairInteraction != null)
                _DdiCard(
                  pair:
                      '${classLabel(pairInteraction.a)} + ${classLabel(pairInteraction.b)}',
                  severityLabel: ddiSeverityLabel(
                    pairInteraction.severity,
                    msg,
                  ),
                  severityColor: ddiSeverityColor(pairInteraction.severity),
                  description: pairInteraction.summaryForCode(locName),
                  tintedBg: true,
                  showMedicalPrompt: isHighRiskDdi(pairInteraction.severity),
                )
              else
                _DdiCard(
                  pair: '${classLabel(_checkA)} + ${classLabel(_checkB)}',
                  severityLabel: hMsg.lowRiskLabel,
                  severityColor: ddiSeverityColor(DdiSeverity.lowRisk),
                  tintedBg: true,
                ),
              const SizedBox(height: 12),
              VlButton(
                size: VlButtonSize.md,
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'search',
                onPressed: () => _openInteractionsSheet(context, ctrl),
                child: Text(
                  hMsg.viewAllInteractionsBtn(visibleInteractions.length),
                ),
              ),
            ],
          ),
        );

        if (!widget.inSidebar) return body;

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: hMsg.title),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.only(
                    bottom: scale.isPhone
                        ? VlDockSheet.dockedClearance(context)
                        : 12,
                  ),
                  child: body,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openInteractionsSheet(BuildContext context, ValenceAppController ctrl) {
    if (!ctrl.workbench.isMobile) {
      ctrl.workbench.openDdiLookupTab(ctrl.locale.locale);
      return;
    }
    final total = ctrl.engine.ddiConfig
        .visibleInteractions(includeJournal: ctrl.prefs.showJournalDrugs)
        .length;
    ctrl.workbench.openInteractionsSheet(
      ctrl.messages.help.interactionsTitle(total),
    );
  }
}

/// Desktop workspace tab view for browsing all DDI interactions.
class InteractionsLookupView extends StatelessWidget {
  const InteractionsLookupView({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  Widget build(BuildContext context) {
    final totalCount = ctrl.engine.ddiConfig
        .visibleInteractions(includeJournal: ctrl.prefs.showJournalDrugs)
        .length;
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
  String _search = '';
  String _sevFilter = 'all';
  final Set<String> _expandedKeys = <String>{};

  List<String> _drugsForClass(
    String classId,
    DdiClassInfo? info,
    VlLocale loc,
    bool includeJournal,
  ) {
    final names = <String>[];
    final seen = <String>{};
    for (final d in widget.ctrl.engine.allDrugs) {
      if (!includeJournal && d.source == DrugSource.journal) continue;
      if (d.ddiClass == classId) {
        final label = getDrugPrimaryName(d, loc);
        if (seen.add(label)) names.add(label);
      }
    }
    if (names.isEmpty && info != null && info.examples.isNotEmpty) {
      for (final ex in info.examples.split(',')) {
        final trimmed = ex.trim();
        if (trimmed.isNotEmpty && seen.add(trimmed)) names.add(trimmed);
      }
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.ctrl.messages;
    final hMsg = msg.help;
    final loc = widget.ctrl.locale.locale;
    final locName = loc.name;
    final includeJournal = widget.ctrl.prefs.showJournalDrugs;
    final cfg = widget.ctrl.engine.ddiConfig;
    final visibleInteractions = cfg.visibleInteractions(
      includeJournal: includeJournal,
    );
    final classMap = {for (final c in cfg.classes) c.id: c};

    String classLabel(String id) {
      final info = classMap[id];
      if (info == null) return id;
      return info.labelForCode(locName);
    }

    final q = _search.trim().toLowerCase();
    final matchedDrugClasses = <String>{};
    if (q.isNotEmpty) {
      for (final d in widget.ctrl.engine.allDrugs) {
        if (!includeJournal && d.source == DrugSource.journal) continue;
        if (d.ddiClass == null || d.ddiClass!.isEmpty) continue;
        if (widget.ctrl.engine.matchesDrugQuery(d, q)) {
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
      return [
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
      ].join(' ').toLowerCase().contains(q);
    }).toList();

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    widget.onCountChanged?.call(filtered.length);

    Widget buildCard(int i) {
      final item = filtered[i];
      final key = '${item.a}|${item.b}';
      final expanded = _expandedKeys.contains(key);
      final drugsA = _drugsForClass(
        item.a,
        classMap[item.a],
        loc,
        includeJournal,
      );
      final drugsB = _drugsForClass(
        item.b,
        classMap[item.b],
        loc,
        includeJournal,
      );
      return _AccordionDdiCard(
        pair: '${classLabel(item.a)} + ${classLabel(item.b)}',
        severityLabel: ddiSeverityLabel(item.severity, msg),
        severityColor: ddiSeverityColor(item.severity),
        description: item.summaryForCode(locName),
        classALabel: classLabel(item.a),
        classBLabel: classLabel(item.b),
        drugsA: drugsA,
        drugsB: drugsB,
        exampleDrugsLabel: hMsg.exampleDrugsLabel,
        tintedBg: i.isOdd,
        expanded: expanded,
        onToggle: () => setState(() {
          if (expanded) {
            _expandedKeys.remove(key);
          } else {
            _expandedKeys.add(key);
          }
        }),
      );
    }

    final controls = Padding(
      padding: widget.inDesktopTab
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            value: _search,
            shape: VlInputShape.pill,
            prefixIcon: 'search',
            clearable: true,
            placeholder: hMsg.searchPlaceholder,
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 8),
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          controls,
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            itemBuilder: (context, i) => buildCard(i),
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          controls,
          Expanded(
            child: VlScrollArea.scrollable(
              builder: (_, controller) => ListView.builder(
                controller: controller,
                primary: false,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                itemCount: filtered.length,
                itemBuilder: (context, i) => buildCard(i),
              ),
            ),
          ),
        ],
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
      child: Container(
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
                                fontSize: scale.fontMd,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: severityColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              severityLabel,
                              style: TextStyle(
                                color: severityColor,
                                fontSize: scale.fontXs,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          VlIcon(
                            expanded ? 'chevron-up' : 'chevron-down',
                            size: 13,
                            color: t.textMuted,
                          ),
                        ],
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: scale.fontXs,
                            height: 1.5,
                          ),
                        ),
                      ],
                      AnimatedSize(
                        duration: VlMotion.fast,
                        curve: VlMotion.standard,
                        alignment: Alignment.topLeft,
                        child: expanded
                            ? Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (drugsA.isNotEmpty)
                                      _ExampleDrugGroup(
                                        title:
                                            '$classALabel ($exampleDrugsLabel)',
                                        drugs: drugsA,
                                      ),
                                    if (drugsA.isNotEmpty && drugsB.isNotEmpty)
                                      const SizedBox(height: 6),
                                    if (drugsB.isNotEmpty)
                                      _ExampleDrugGroup(
                                        title:
                                            '$classBLabel ($exampleDrugsLabel)',
                                        drugs: drugsB,
                                      ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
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

class _ExampleDrugGroup extends StatelessWidget {
  const _ExampleDrugGroup({required this.title, required this.drugs});

  final String title;
  final List<String> drugs;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.fontXs,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            for (final name in drugs)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                color: t.bgChip,
                child: Text(
                  name,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DdiCard extends StatelessWidget {
  const _DdiCard({
    required this.pair,
    required this.severityLabel,
    required this.severityColor,
    this.description,
    this.tintedBg = false,
    this.showMedicalPrompt = false,
  });

  final String pair;
  final String severityLabel;
  final Color severityColor;
  final String? description;
  final bool tintedBg;
  final bool showMedicalPrompt;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            pair,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontMd,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: severityColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            severityLabel,
                            style: TextStyle(
                              color: severityColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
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
                          fontSize: scale.fontXs,
                          height: 1.5,
                        ),
                      ),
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
