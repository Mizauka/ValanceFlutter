import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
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
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final df = ctrl.messages.doseForm;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VlSegmentedControl<String>(
              value: _mode,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 'dose', label: df.dockTabDose),
                VlSegmentOption(value: 'mood', label: df.dockTabMood),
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
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 40,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VlIcon('sparkles', size: 28, color: t.primary.text),
                          const SizedBox(height: 12),
                          Text(
                            df.moodPlaceholderTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontLg,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            df.moodPlaceholderDesc,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontSm,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

