import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feeling_composer.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../panels/plan_list_panel.dart';
import '../panels/right_panel.dart';
import '../views/dose_form_view.dart';

class MobilePlanningPage extends StatelessWidget {
  const MobilePlanningPage({
    super.key,
    required this.dockBottomPad,
    required this.onStartNewPlan,
    required this.onEditPlan,
  });

  final double dockBottomPad;
  final VoidCallback onStartNewPlan;
  final ValueChanged<Plan> onEditPlan;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return ColoredBox(
      color: t.bgBase,
      child: VlScrollArea(
        padding: EdgeInsets.fromLTRB(
          scale.panePad,
          0,
          scale.panePad,
          dockBottomPad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlanListPanel(
              embedded: true,
              onStartNewPlan: onStartNewPlan,
              onEditPlan: onEditPlan,
            ),
            const VlSectionDivider(),
            const RightPanel(
              hideHeader: true,
              calibrationOnly: true,
              embedded: true,
            ),
          ],
        ),
      ),
    );
  }
}

class DockEntrySheetContent extends StatefulWidget {
  const DockEntrySheetContent({super.key});

  @override
  State<DockEntrySheetContent> createState() => DockEntrySheetContentState();
}

class DockEntrySheetContentState extends State<DockEntrySheetContent> {
  String _mode = 'dose';
  int _direction = 1;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.locale, ctrl.workbench]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final wb = ctrl.workbench;
        final isFull = wb.mobileDockDetent == VlDockDetent.full;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VlSegmentedControl<String>(
              key: const ValueKey('dock-mode-switcher'),
              value: _mode,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 'dose', label: fMsg.dockModeDose),
                VlSegmentOption(value: 'mood', label: fMsg.dockModeFeeling),
              ],
              onChanged: (next) => setState(() {
                _direction = next == 'mood' ? 1 : -1;
                _mode = next;
              }),
            ),
            const SizedBox(height: 12),
            VlTransitionSwitcher(
              activeKey: _mode,
              direction: _direction,
              preset: VlTransitionPreset.slideFadeH,
              child: _mode == 'dose'
                  ? const DoseFormView(inSheet: true)
                  : FeelingComposer(
                      key: const ValueKey('dock-feeling-composer'),
                      inDockSheet: true,
                      expanded: isFull,
                      onToggleExpanded: () => wb.setMobileDockDetent(
                        isFull ? VlDockDetent.half : VlDockDetent.full,
                      ),
                      onSaved: (_) =>
                          wb.setMobileDockDetent(VlDockDetent.docked),
                    ),
            ),
          ],
        );
      },
    );
  }
}

