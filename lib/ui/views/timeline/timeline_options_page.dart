import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';

/// Push-page configuration sheet for toggling floating modules on the mobile
/// Vertical Timeline Home (`状态留意`, `耐药卡片`, `统计卡片`).
class TimelineOptionsPage extends StatelessWidget {
  const TimelineOptionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final tl = ctrl.messages.timelineHome;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tl.featureAdjustSubtitle,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontSm,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            _TimelineModuleToggleCard(
              switchKey: const ValueKey('timeline-opt-state-notes-switch'),
              icon: 'compass',
              accentColor: t.secondary.base,
              title: tl.toggleStateNotesTitle,
              description: tl.toggleStateNotesDesc,
              value: ctrl.prefs.timelineShowStateNotes,
              onChanged: ctrl.prefs.setTimelineShowStateNotes,
            ),
            const SizedBox(height: 10),
            _TimelineModuleToggleCard(
              switchKey: const ValueKey('timeline-opt-tolerance-switch'),
              icon: 'sparkles',
              accentColor: t.warning.base,
              title: tl.toggleToleranceCardTitle,
              description: tl.toggleToleranceCardDesc,
              value: ctrl.prefs.timelineShowToleranceCard,
              onChanged: ctrl.prefs.setTimelineShowToleranceCard,
            ),
            const SizedBox(height: 10),
            _TimelineModuleToggleCard(
              switchKey: const ValueKey('timeline-opt-stats-switch'),
              icon: 'curve',
              accentColor: t.primary.base,
              title: tl.toggleStatsCardTitle,
              description: tl.toggleStatsCardDesc,
              value: ctrl.prefs.timelineShowStatsCard,
              onChanged: ctrl.prefs.setTimelineShowStatsCard,
            ),
          ],
        );
      },
    );
  }
}

class _TimelineModuleToggleCard extends StatelessWidget {
  const _TimelineModuleToggleCard({
    required this.switchKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final String icon;
  final Color accentColor;
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: t.bgSurface,
          border: Border(
            left: BorderSide(
              color: value ? accentColor : t.dividerStrong,
              width: 3,
            ),
            top: BorderSide(color: t.dividerHairline),
            right: BorderSide(color: t.dividerHairline),
            bottom: BorderSide(color: t.dividerHairline),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: (value ? accentColor : t.textMuted).withValues(
                  alpha: 0.12,
                ),
              ),
              child: Center(
                child: VlIcon(
                  icon,
                  size: 15,
                  color: value ? accentColor : t.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            VlSwitch(key: switchKey, value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
