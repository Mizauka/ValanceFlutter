import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../features/feelings/ui/feelings_insights_view.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';
import 'curve_workspace.dart';
import 'insights_tolerance_section.dart';

export 'ddi_lookup_view.dart'
    show
        DdiLookupSidebarPanel,
        InteractionsLookupSheet,
        InteractionsLookupSheetState,
        InteractionsLookupView;

/// Insights page (`洞察`):
/// 1. Top active DDI warnings for currently active doses
/// 2. Feelings × Pharmacology analysis (placed ABOVE tolerance)
/// 3. Receptor Tolerance ODE analysis
///
/// Full pairwise & searchable DDI lookup lives in its dedicated sidebar page
/// ([DdiLookupSidebarPanel] / [InteractionsLookupView]).
class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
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
        final activeWarnings = ctrl.filterVisibleDdiWarnings(
          ctrl.engine.activeDdiWarnings,
        );

        final body = Padding(
          padding: widget.inSidebar
              ? EdgeInsets.fromLTRB(scale.panePad, 0, scale.panePad, 16)
              : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Keep top active DDI warnings whenever active doses interact
              if (activeWarnings.isNotEmpty) ...[
                ActiveDdiAlertPanel(
                  warnings: activeWarnings,
                  allDrugs: ctrl.engine.allDrugs,
                  loc: loc,
                  msg: msg,
                ),
                const FlatSectionDivider(),
              ],

              // 2. Feelings Analysis ABOVE Tolerance Analysis
              const FeelingsInsightsSection(),
              const FlatSectionDivider(),

              // 3. Receptor Tolerance Analysis
              InsightsToleranceSection(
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

        return ColoredBox(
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
}
