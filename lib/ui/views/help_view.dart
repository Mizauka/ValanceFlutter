import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import '../widgets/tolerance_timeline_chart.dart';
import 'curve_workspace.dart';

enum _InsightTolRange { days7, days30, days60 }

class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  String _checkA = 'hrt_endocrine';
  String _checkB = 'alcohol_ghb';
  _InsightTolRange _tolRange = _InsightTolRange.days30;

  double get _tolWindowDays => switch (_tolRange) {
    _InsightTolRange.days7 => 7.0,
    _InsightTolRange.days30 => 30.0,
    _InsightTolRange.days60 => 60.0,
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.prefs,
        ctrl.colors,
        ctrl.locale,
      ]),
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

        final activeWarnings = ctrl.filterVisibleDdiWarnings(
          ctrl.engine.activeDdiWarnings,
        );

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
                            fontWeight: FontWeight.w600,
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
                size: scale.isPhone ? VlButtonSize.md : VlButtonSize.sm,
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'search',
                onPressed: () => _openInteractionsSheet(context, ctrl),
                child: Text(
                  hMsg.viewAllInteractionsBtn(visibleInteractions.length),
                ),
              ),
              const FlatSectionDivider(),
              _InsightsToleranceSection(
                ctrl: ctrl,
                loc: loc,
                inSidebar: widget.inSidebar,
                range: _tolRange,
                windowDays: _tolWindowDays,
                onRangeChanged: (next) => setState(() => _tolRange = next),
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
    final total = ctrl.visibleDdiInteractions.length;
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

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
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
                              fontSize: scale.isPhone ? scale.fontMd : 13,
                              fontWeight: FontWeight.w600,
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
                              fontSize: scale.isPhone ? 16 : 10.5,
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

/// Borderless detailed Tolerance Analysis section inside Insights (`HelpView`).
/// Combines the PK/PD receptor downregulation ODE (`1 - R(t)` continuous curve,
/// receptor sensitivity `R(t)`, dynamic `EC50` multiplier, `k_down` / `k_rec`)
/// with the Journal-style horizontal tolerance timeline.
class _InsightsToleranceSection extends StatelessWidget {
  const _InsightsToleranceSection({
    required this.ctrl,
    required this.loc,
    required this.inSidebar,
    required this.range,
    required this.windowDays,
    required this.onRangeChanged,
  });

  final ValenceAppController ctrl;
  final VlLocale loc;
  final bool inSidebar;
  final _InsightTolRange range;
  final double windowDays;
  final ValueChanged<_InsightTolRange> onRangeChanged;

  String _sectionTitle() => switch (loc) {
    VlLocale.en => 'Tolerance Analysis',
    VlLocale.zhTW => '耐受性分析',
    VlLocale.ja => '耐性ダイナミクス分析',
    VlLocale.zhCN => '耐受性分析',
  };

  String _activeMeta(int active, int total) => switch (loc) {
    VlLocale.en => '$active active / $total',
    VlLocale.zhTW => '活躍 $active / $total',
    VlLocale.ja => '有効 $active / $total',
    VlLocale.zhCN => '活跃 $active / $total',
  };

  String _rangeLabel(_InsightTolRange r) => switch (loc) {
    VlLocale.en => switch (r) {
      _InsightTolRange.days7 => '7d',
      _InsightTolRange.days30 => '30d',
      _InsightTolRange.days60 => '60d',
    },
    VlLocale.zhTW => switch (r) {
      _InsightTolRange.days7 => '7天',
      _InsightTolRange.days30 => '30天',
      _InsightTolRange.days60 => '60天',
    },
    VlLocale.ja => switch (r) {
      _InsightTolRange.days7 => '7日',
      _InsightTolRange.days30 => '30日',
      _InsightTolRange.days60 => '60日',
    },
    VlLocale.zhCN => switch (r) {
      _InsightTolRange.days7 => '7天',
      _InsightTolRange.days30 => '30天',
      _InsightTolRange.days60 => '60天',
    },
  };

  String _odeSubtitle() => switch (loc) {
    VlLocale.en => 'Receptor Downregulation · 1 - R(t)',
    VlLocale.zhTW => '受體下調耐藥曲線 · 1 - R(t)',
    VlLocale.ja => '受容体ダウンレギュレーション · 1 - R(t)',
    VlLocale.zhCN => '受体下调耐药曲线 · 1 - R(t)',
  };

  String _timelineSubtitle() => switch (loc) {
    VlLocale.en => 'Tolerance Period Chart',
    VlLocale.zhTW => '耐受週期圖',
    VlLocale.ja => '耐性タイムライン',
    VlLocale.zhCN => '耐受周期图',
  };

  String _emptyTitle() => switch (loc) {
    VlLocale.en => 'PK/PD Receptor Tolerance Model Ready',
    VlLocale.zhTW => 'PK/PD 受體耐受模型已就緒',
    VlLocale.ja => 'PK/PD 受容体耐性モデル待機中',
    VlLocale.zhCN => 'PK/PD 受体耐受模型已就绪',
  };

  String _emptyBody() => switch (loc) {
    VlLocale.en =>
      'Tracks single, repeated, and stacked dosing via dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R. Tolerance 1 - R(t) and EC50/R(t) right-shifted Hill effects appear automatically once tracked doses are recorded.',
    VlLocale.zhTW =>
      '基於飽和受體下調方程 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R 連續追蹤耐藥累積 1 - R(t)，並透過 EC50/R(t) 動態右移聯動 PK/PD 主觀藥效曲線。記錄用藥後即可檢視完整分析。',
    VlLocale.ja =>
      '飽和型受容体ダウンレギュレーション式 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R で耐性 1 - R(t) を連続計算し、EC50/R(t) シフトで PK/PD 主観薬効曲線へ連動します。',
    VlLocale.zhCN =>
      '基于饱和受体下调方程 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R 连续追踪耐药累积 1 - R(t)，并通过 EC50/R(t) 动态右移联动 PK/PD 主观药效曲线。记录用药后即可查看详细分析。',
  };

  String _openFullBtnLabel() => switch (loc) {
    VlLocale.en => 'Open Full Tolerance Forecast',
    VlLocale.zhTW => '展開完整耐受預測與明細',
    VlLocale.ja => '詳細な耐性予測を開く',
    VlLocale.zhCN => '展开完整耐受预测与明细',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final cardBg = inSidebar ? t.bgActivity : t.bgSurface;
    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    final windowStartH = nowH - windowDays * 24.0;
    final windowEndH = nowH + (range == _InsightTolRange.days7 ? 3.0 : 7.0) * 24.0;

    final allStates = ctrl.engine.toleranceStates;
    final activeCount = allStates.where((s) => s.isActive).length;
    final visibleStates = [
      for (final s in allStates)
        if (s.segments.any(
              (seg) => seg.endH >= windowStartH && seg.startH <= windowEndH,
            ) ||
            s.isActive)
          s,
    ];
    final chartStates = visibleStates.isNotEmpty ? visibleStates : allStates;

    return Column(
      key: const ValueKey('insights-tolerance-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlatSectionHeader(
          title: _sectionTitle(),
          meta: allStates.isEmpty ? null : _activeMeta(activeCount, allStates.length),
        ),
        const SizedBox(height: 10),
        if (allStates.isEmpty)
          Container(
            color: cardBg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    VlIcon('activity', size: 15, color: t.primary.base),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _emptyTitle(),
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.isPhone ? scale.fontSm : 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _emptyBody(),
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.isPhone ? scale.fontXs : 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          )
        else ...[
          VlSegmentedControl<_InsightTolRange>(
            value: range,
            surface: inSidebar
                ? VlSegmentSurface.surface
                : VlSegmentSurface.activity,
            fullWidth: true,
            options: [
              for (final r in _InsightTolRange.values)
                VlSegmentOption(value: r, label: _rangeLabel(r)),
            ],
            onChanged: onRangeChanged,
          ),
          const SizedBox(height: 10),
          // 1. Continuous 0%–100% Receptor Downregulation Curve 1 - R(t)
          Container(
            color: cardBg,
            padding: EdgeInsets.all(inSidebar ? 10 : scale.panePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _odeSubtitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontXs,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '0–100%',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ReceptorToleranceCurveChart(
                  states: chartStates,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  height: inSidebar ? 148 : 176,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 2. Journal-style Horizontal Tolerance Timeline
          Container(
            color: cardBg,
            padding: EdgeInsets.all(inSidebar ? 10 : scale.panePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _timelineSubtitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                ToleranceTimelineChart(
                  states: chartStates,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  compact: inSidebar,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // 3. Per-substance detailed PK/PD receptor breakdown cards
          for (var i = 0; i < chartStates.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _InsightToleranceCard(
              ctrl: ctrl,
              loc: loc,
              state: chartStates[i],
              nowH: nowH,
              cardBg: cardBg,
              inSidebar: inSidebar,
            ),
          ],
          const SizedBox(height: 10),
          VlButton(
            key: const ValueKey('insights-open-tolerance-detail-btn'),
            size: scale.isPhone ? VlButtonSize.md : VlButtonSize.sm,
            variant: VlButtonVariant.secondary,
            shape: VlButtonShape.morph,
            block: true,
            icon: 'clock',
            onPressed: () => ctrl.workbench.openToleranceDetail(loc),
            child: Text(_openFullBtnLabel()),
          ),
        ],
      ],
    );
  }
}

class _InsightToleranceCard extends StatelessWidget {
  const _InsightToleranceCard({
    required this.ctrl,
    required this.loc,
    required this.state,
    required this.nowH,
    required this.cardBg,
    required this.inSidebar,
  });

  final ValenceAppController ctrl;
  final VlLocale loc;
  final SubstanceToleranceState state;
  final double nowH;
  final Color cardBg;
  final bool inSidebar;

  String _tolBadge(int pct) => switch (loc) {
    VlLocale.en => 'Tol $pct%',
    VlLocale.zhTW => '耐藥 $pct%',
    VlLocale.ja => '耐性 $pct%',
    VlLocale.zhCN => '耐药 $pct%',
  };

  String _clearedBadge() => switch (loc) {
    VlLocale.en => 'Baseline',
    VlLocale.zhTW => '已消退',
    VlLocale.ja => '基準値',
    VlLocale.zhCN => '已消退',
  };

  String _receptorLabel(int rPct) => switch (loc) {
    VlLocale.en => 'R(t) $rPct%',
    VlLocale.zhTW => '受體敏感度 $rPct%',
    VlLocale.ja => '感受性 R(t) $rPct%',
    VlLocale.zhCN => '受体敏感度 $rPct%',
  };

  String _peakLabel(int pPct) => switch (loc) {
    VlLocale.en => 'Peak $pPct%',
    VlLocale.zhTW => '峰值 $pPct%',
    VlLocale.ja => 'ピーク $pPct%',
    VlLocale.zhCN => '峰值 $pPct%',
  };

  String _washoutText() {
    String? halfDate;
    String? zeroDate;
    if (state.estimatedHalfTimeH != null && state.estimatedHalfTimeH! > nowH) {
      final dt = epochHoursToDateTime(state.estimatedHalfTimeH!);
      halfDate = '${dt.month}/${dt.day}';
    }
    if (state.estimatedZeroTimeH != null && state.estimatedZeroTimeH! > nowH) {
      final dt = epochHoursToDateTime(state.estimatedZeroTimeH!);
      zeroDate = '${dt.month}/${dt.day}';
    }
    final parts = <String>[];
    if (halfDate != null && halfDate != zeroDate) {
      parts.add(switch (loc) {
        VlLocale.en => 'Half $halfDate',
        VlLocale.zhTW => '減半 $halfDate',
        VlLocale.ja => '半減 $halfDate',
        VlLocale.zhCN => '减半 $halfDate',
      });
    }
    if (zeroDate != null) {
      parts.add(switch (loc) {
        VlLocale.en => 'Zero $zeroDate',
        VlLocale.zhTW => '消退 $zeroDate',
        VlLocale.ja => '消失 $zeroDate',
        VlLocale.zhCN => '消退 $zeroDate',
      });
    }
    return parts.join(' · ');
  }

  String _crossSummary() {
    final grp = state.profile.crossToleranceGroup;
    if (grp == null) return '';
    final grpLabel = formatCrossToleranceGroupLabel(grp, loc);
    if (state.crossTolerantDrugNames.isNotEmpty) {
      final peers = state.crossTolerantDrugNames.join('、');
      return switch (loc) {
        VlLocale.en => 'Cross-tolerance ($grpLabel): $peers',
        VlLocale.zhTW => '交叉耐受（$grpLabel）：$peers',
        VlLocale.ja => '交差耐性（$grpLabel）：$peers',
        VlLocale.zhCN => '交叉耐受（$grpLabel）：$peers',
      };
    }
    return switch (loc) {
      VlLocale.en => 'Cross-tolerance class: $grpLabel',
      VlLocale.zhTW => '交叉耐受類別：$grpLabel',
      VlLocale.ja => '交差耐性グループ：$grpLabel',
      VlLocale.zhCN => '交叉耐受类别：$grpLabel',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final colorKey = resolveSubstanceColorKey(
      groupId: state.groupId,
      drugId: state.drugId,
      name: state.name,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = getDrugPrimaryNameFromParts(
      drugId: state.drugId,
      name: state.name,
      zhName: state.zhName,
      locale: loc,
    );
    final tolPct = (state.currentTolerance * 100).round();
    final rPct = (state.currentReceptorR * 100).round();
    final peakPct = (state.peakTolerance * 100).round();
    final ec50Mult = state.ec50Multiplier.toStringAsFixed(2);
    final washout = _washoutText();
    final cross = _crossSummary();

    return Container(
      color: cardBg,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: color),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: inSidebar ? 9 : 11,
                  vertical: 9,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.isPhone ? scale.fontMd : 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          color: state.isActive
                              ? color.withValues(alpha: 0.16)
                              : t.bgChip,
                          child: Text(
                            state.isActive
                                ? _tolBadge(tolPct)
                                : _clearedBadge(),
                            style: TextStyle(
                              color: state.isActive ? color : t.textMuted,
                              fontSize: scale.isPhone ? scale.fontXs : 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Flat borderless tolerance fill bar
                    SizedBox(
                      height: 4,
                      width: double.infinity,
                      child: ColoredBox(
                        color: t.bgChip,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: state.currentTolerance.clamp(0.0, 1.0),
                            heightFactor: 1.0,
                            child: ColoredBox(color: color),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _metricTag(
                          context,
                          text: _receptorLabel(rPct),
                          highlight: state.currentReceptorR < 0.85,
                        ),
                        _metricTag(
                          context,
                          text: 'EC50 ×$ec50Mult',
                          highlight: state.ec50Multiplier >= 1.25,
                        ),
                        if (peakPct > 0)
                          _metricTag(context, text: _peakLabel(peakPct)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'k_down ${state.profile.kDown.toStringAsFixed(3)} · '
                      'k_rec ${state.profile.kRec.toStringAsFixed(4)} h⁻¹'
                      '${washout.isNotEmpty ? ' · $washout' : ''}',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.isPhone ? scale.fontXs : 10.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        height: 1.4,
                      ),
                    ),
                    if (cross.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        cross,
                        style: TextStyle(
                          color: state.crossTolerantDrugNames.isNotEmpty
                              ? t.primary.text
                              : t.textSecondary,
                          fontSize: scale.isPhone ? scale.fontXs : 10.5,
                          fontWeight: state.crossTolerantDrugNames.isNotEmpty
                              ? FontWeight.w600
                              : FontWeight.w400,
                          height: 1.35,
                        ),
                      ),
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

  Widget _metricTag(
    BuildContext context, {
    required String text,
    bool highlight = false,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: highlight ? t.primary.soft : t.bgChip,
      child: Text(
        text,
        style: TextStyle(
          color: highlight ? t.primary.text : t.textSecondary,
          fontSize: scale.isPhone ? scale.fontXs : 10.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
