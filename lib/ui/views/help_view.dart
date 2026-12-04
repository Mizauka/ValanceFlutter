import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feelings_insights_view.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import 'curve_workspace.dart';
import 'insights_tolerance_section.dart';

export 'ddi_lookup_view.dart' show InteractionsLookupSheet, InteractionsLookupSheetState, InteractionsLookupView;


class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  String _checkA = 'hrt_endocrine';
  String _checkB = 'alcohol_ghb';
  InsightTolRange _tolRange = InsightTolRange.days30;

  double get _tolWindowDays => switch (_tolRange) {
    InsightTolRange.days7 => 7.0,
    InsightTolRange.days30 => 30.0,
    InsightTolRange.days60 => 60.0,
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
                  sources: pairInteraction.sources,
                  sourcesLabel: msg.clinical.ddiSourcesLabel,
                  reviewedAtLabel: pairInteraction.reviewedAt != null
                      ? msg.clinical.ddiReviewedAtLabel(
                          pairInteraction.reviewedAt!,
                        )
                      : null,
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
              InsightsToleranceSection(
                ctrl: ctrl,
                loc: loc,
                inSidebar: widget.inSidebar,
                range: _tolRange,
                windowDays: _tolWindowDays,
                onRangeChanged: (next) => setState(() => _tolRange = next),
              ),
              const FlatSectionDivider(),
              const FeelingsInsightsSection(),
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

class _DdiCard extends StatelessWidget {
  const _DdiCard({
    required this.pair,
    required this.severityLabel,
    required this.severityColor,
    this.description,
    this.sources = const [],
    this.sourcesLabel = '',
    this.reviewedAtLabel,
    this.tintedBg = false,
    this.showMedicalPrompt = false,
  });

  final String pair;
  final String severityLabel;
  final Color severityColor;
  final String? description;
  final List<String> sources;
  final String sourcesLabel;
  final String? reviewedAtLabel;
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

/// Borderless detailed Tolerance Analysis section inside Insights (`HelpView`).
/// Combines the PK/PD receptor downregulation ODE (`1 - R(t)` continuous curve,
/// receptor sensitivity `R(t)`, dynamic `EC50` multiplier, `k_down` / `k_rec`)
/// with the Journal-style horizontal tolerance timeline.
