import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../state/app_scope.dart';

/// Prompts the user to pick one of a plan's schedule time slots when the plan
/// has varying doses across slots. The nearest slot to [referenceTime] is
/// highlighted and pre-selected.
Future<PlanScheduleSlot?> showPlanSlotPickerDialog({
  required BuildContext context,
  required ValenceAppController ctrl,
  required Plan plan,
  DateTime? referenceTime,
}) async {
  final now = referenceTime ?? DateTime.now();
  final nearest = plan.nearestSlotForTime(now);
  final todaySlots = plan.slotsForWeekday(now.weekday);
  final displaySlots = todaySlots.isNotEmpty
      ? todaySlots
      : ([...plan.slots]
          ..sort((a, b) {
            final d = a.weekday.compareTo(b.weekday);
            if (d != 0) return d;
            return a.minutesFromMidnight.compareTo(b.minutesFromMidnight);
          }));

  if (displaySlots.isEmpty) return null;

  final df = ctrl.messages.doseForm;
  final pe = ctrl.messages.planEditor;

  return showVlDialog<PlanScheduleSlot>(
    context: context,
    title: df.selectSlotDialogTitle,
    maxWidth: 420,
    builder: (ctx) {
      final t = ctx.vl;
      final scale = ctx.vlScale;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            df.selectSlotDialogDesc,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontSm,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: displaySlots.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, index) {
                final slot = displaySlots[index];
                final isNearest = nearest?.id == slot.id;
                final dayLabel = (slot.weekday >= 1 && slot.weekday <= 7)
                    ? pe.weekdaysShort[slot.weekday - 1]
                    : '';
                return GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(slot),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isNearest ? t.primary.soft : t.bgActivity,
                      border: Border.all(
                        color: isNearest ? t.primary.base : t.dividerHairline,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          slot.time,
                          style: TextStyle(
                            color: isNearest ? t.primary.text : t.textPrimary,
                            fontSize: scale.fontMd,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        if (todaySlots.isEmpty && dayLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            dayLabel,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const Spacer(),
                        Text(
                          '${formatDoseAmount(slot.doseAmount)} ${plan.doseUnit}',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        if (isNearest) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            color: t.primary.base,
                            child: Text(
                              df.nearestSlotBadge,
                              style: TextStyle(
                                color: t.primary.ink,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          VlButton(
            variant: VlButtonVariant.neutral,
            shape: VlButtonShape.morph,
            block: true,
            onPressed: () => Navigator.of(ctx).pop(nearest),
            child: Text(pe.cancel),
          ),
        ],
      );
    },
  );
}
