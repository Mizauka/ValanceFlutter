import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';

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
    final cfg = widget.ctrl.engine.ddiConfig;
    final visibleInteractions = widget.ctrl.visibleDdiInteractions;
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
        if (!widget.ctrl.isDrugVisible(d)) continue;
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

    widget.onCountChanged?.call(filtered.length);

    Widget buildCard(int i) {
      final item = filtered[i];
      final key = '${item.a}|${item.b}';
      final expanded = _expandedKeys.contains(key);
      final drugsA = _drugsForClass(item.a, classMap[item.a], loc);
      final drugsB = _drugsForClass(item.b, classMap[item.b], loc);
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
      );
    }

    final controls = Padding(
      padding: widget.inDesktopTab
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.ctrl.engine.hasDdiLoadError) ...[
            VlCalloutBanner(
              accentColor: context.vl.danger.base,
              backgroundAlpha: 0.14,
              icon: 'warning',
              title: msg.clinical.ddiLoadErrorTitle,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 0, 11, 8),
                  child: Text(
                    '${msg.clinical.ddiLoadErrorPrefix}${widget.ctrl.engine.ddiLoadError!}',
                    style: TextStyle(
                      color: context.vl.danger.text,
                      fontSize: context.vlScale.fontXs,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        controls,
        Expanded(
          child: VlScrollArea.scrollable(
            builder: (_, controller) => ListView.builder(
              controller: controller,
              primary: false,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                12,
                0,
                12,
                18 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, i) => buildCard(i),
            ),
          ),
        ),
      ],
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
                                fontSize: scale.isPhone ? scale.fontMd : 13,
                                fontWeight: FontWeight.w600,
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
                                fontSize: scale.isPhone ? scale.fontXs : 11,
                                fontWeight: FontWeight.w600,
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
                            fontSize: scale.isPhone ? scale.fontXs : 11,
                            height: 1.5,
                          ),
                        ),
                      ],
                      if (expanded)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (drugsA.isNotEmpty)
                                _ExampleDrugGroup(
                                  title: '$classALabel ($exampleDrugsLabel)',
                                  drugs: drugsA,
                                ),
                              if (drugsA.isNotEmpty && drugsB.isNotEmpty)
                                const SizedBox(height: 6),
                              if (drugsB.isNotEmpty)
                                _ExampleDrugGroup(
                                  title: '$classBLabel ($exampleDrugsLabel)',
                                  drugs: drugsB,
                                ),
                              if (sources.isNotEmpty ||
                                  reviewedAtLabel != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.only(top: 6),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: t.dividerHairline),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (sources.isNotEmpty)
                                        Text(
                                          '$sourcesLabel: ${sources.join(' · ')}',
                                          style: TextStyle(
                                            color: t.textMuted,
                                            fontSize: scale.isPhone
                                                ? scale.fontXs
                                                : 10.5,
                                            height: 1.45,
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
                                  ),
                                ),
                              ],
                            ],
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
            fontWeight: FontWeight.w600,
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

