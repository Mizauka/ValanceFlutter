import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';

class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  String _sevFilter = 'all';
  String _search = '';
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

        final q = _search.trim().toLowerCase();
        final filtered = visibleInteractions.where((item) {
          if (_sevFilter != 'all' && item.severity.name != _sevFilter) {
            return false;
          }
          if (q.isEmpty) return true;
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

        final body = Padding(
          padding: widget.inSidebar
              ? const EdgeInsets.fromLTRB(12, 10, 12, 16)
              : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (activeWarnings.isNotEmpty) ...[
                _SectionHead(
                  title: hMsg.activeAlertsTitle(activeWarnings.length),
                  barColor: const Color(0xFFDC2626),
                ),
                const SizedBox(height: 8),
                for (final w in activeWarnings) ...[
                  _DdiCard(
                    pair:
                        '${resolveDisplayDrugName(w.drugAId, w.drugAName, ctrl.engine.allDrugs, loc)} + ${resolveDisplayDrugName(w.drugBId, w.drugBName, ctrl.engine.allDrugs, loc)}',
                    severityLabel: ddiSeverityLabel(w.severity, msg),
                    severityColor: ddiSeverityColor(w.severity),
                    description: w.summaryForCode(locName),
                    showMedicalPrompt: isHighRiskDdi(w.severity),
                  ),
                  const SizedBox(height: 7),
                ],
                const SizedBox(height: 8),
              ],

              // Pairwise Checker Box
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionHead(
                      title: hMsg.checkerTitle,
                      barColor: t.primary.base,
                    ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                '+',
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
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
                        severityColor: ddiSeverityColor(
                          pairInteraction.severity,
                        ),
                        description: pairInteraction.summaryForCode(locName),
                        tintedBg: true,
                        showMedicalPrompt:
                            isHighRiskDdi(pairInteraction.severity),
                      )
                    else
                      _DdiCard(
                        pair: '${classLabel(_checkA)} + ${classLabel(_checkB)}',
                        severityLabel: hMsg.lowRiskLabel,
                        severityColor: ddiSeverityColor(DdiSeverity.lowRisk),
                        tintedBg: true,
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              _SectionHead(
                title: hMsg.interactionsTitle(filtered.length),
                barColor: t.secondary.base,
              ),
              const SizedBox(height: 8),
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
              for (final item in filtered) ...[
                _DdiCard(
                  pair: '${classLabel(item.a)} + ${classLabel(item.b)}',
                  severityLabel: ddiSeverityLabel(item.severity, msg),
                  severityColor: ddiSeverityColor(item.severity),
                  description: item.summaryForCode(locName),
                ),
                const SizedBox(height: 7),
              ],
            ],
          ),
        );

        if (!widget.inSidebar) return body;

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: hMsg.title, badge: 'DDI'),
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
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.barColor});

  final String title;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Row(
      children: [
        Container(width: 4, height: 14, color: barColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontMd,
              fontWeight: FontWeight.w800,
            ),
          ),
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
      decoration: BoxDecoration(
        color: tintedBg ? t.bgActivity : t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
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
