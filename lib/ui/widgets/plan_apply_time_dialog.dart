import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

/// Quick-apply auto-confirmation tolerance around a scheduled plan slot.
/// Within ±10 minutes of a unique scheduled slot, tapping Apply logs
/// immediately as on-time; outside this window, Valence asks which actual
/// administration time to record (scheduled time, now, or custom time).
const int kPlanOnTimeToleranceMinutes = 10;

/// Returns the shortest circular minute distance between [now] and [slot].
int planSlotMinutesDelta(PlanScheduleSlot slot, DateTime now) {
  final nowMin = now.hour * 60 + now.minute;
  final raw = (nowMin - slot.minutesFromMidnight).abs();
  return raw < (1440 - raw) ? raw : (1440 - raw);
}

/// Resolves the concrete calendar [DateTime] for [slot] relative to [now],
/// handling early-morning logging of a late-night dose (yesterday) and
/// late-night logging of a midnight dose (next day within 30 min).
DateTime scheduledDateTimeForSlot(PlanScheduleSlot slot, DateTime now) {
  final h = slot.minutesFromMidnight ~/ 60;
  final m = slot.minutesFromMidnight % 60;
  final today = DateTime(now.year, now.month, now.day, h, m);
  if (now.hour < 6 && h >= 18) {
    return today.subtract(const Duration(days: 1));
  }
  if (now.hour >= 23 && h == 0 && m <= 30) {
    return today.add(const Duration(days: 1));
  }
  return today;
}

/// Resolves a user-picked `HH:mm` time relative to [now], wrapping late-night
/// picks (`>= 18:00`) to yesterday when logging during early morning (`< 06:00`).
DateTime customDateTimeForTimeOfDay(int hour, int minute, DateTime now) {
  final today = DateTime(now.year, now.month, now.day, hour, minute);
  if (now.hour < 6 && hour >= 18) {
    return today.subtract(const Duration(days: 1));
  }
  return today;
}

/// Returns `true` if tapping quick-apply on [plan] at [now] should ask the user
/// to confirm the administration time (and slot if multiple exist), or `false`
/// if there is a single unambiguous slot within ±[kPlanOnTimeToleranceMinutes].
bool shouldPromptPlanApplyTime(Plan plan, DateTime now) {
  final todaySlots = plan.slotsForWeekday(now.weekday);
  final candidates = todaySlots.isNotEmpty ? todaySlots : plan.slots;
  if (candidates.isEmpty) return false;
  final withinWindow = [
    for (final s in candidates)
      if (planSlotMinutesDelta(s, now) <= kPlanOnTimeToleranceMinutes) s,
  ];
  return withinWindow.length != 1;
}

String _formatHhMm(DateTime dt) =>
    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

/// Prompts the user to confirm both the scheduled slot (when multiple exist)
/// and the actual administration timestamp (scheduled time, current time, or
/// custom time) when applying a plan outside the ±10 min on-time window.
Future<({PlanScheduleSlot slot, DateTime takenAt})?> showPlanApplyTimeDialog({
  required BuildContext context,
  required ValenceAppController ctrl,
  required Plan plan,
  DateTime? referenceTime,
}) async {
  final now = referenceTime ?? DateTime.now();
  final todaySlots = plan.slotsForWeekday(now.weekday);
  final displaySlots = todaySlots.isNotEmpty
      ? todaySlots
      : ([...plan.slots]..sort((a, b) {
          final d = a.weekday.compareTo(b.weekday);
          if (d != 0) return d;
          return a.minutesFromMidnight.compareTo(b.minutesFromMidnight);
        }));
  if (displaySlots.isEmpty) return null;

  final nearest = plan.nearestSlotForTime(now) ?? displaySlots.first;
  var selectedSlot = displaySlots.any((s) => s.id == nearest.id)
      ? nearest
      : displaySlots.first;

  final wf = ctrl.messages.workflow;
  final df = ctrl.messages.doseForm;
  final pe = ctrl.messages.planEditor;

  return showVlDialog<({PlanScheduleSlot slot, DateTime takenAt})>(
    context: context,
    title: wf.planApplyTimeTitle,
    maxWidth: 420,
    builder: (ctx) {
      final t = ctx.vl;
      final scale = ctx.vlScale;

      return StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final scheduledDt = scheduledDateTimeForSlot(selectedSlot, now);
          final isYesterday =
              scheduledDt.year != now.year ||
              scheduledDt.month != now.month ||
              scheduledDt.day != now.day;
          final scheduledLabel = isYesterday
              ? wf.planApplyYesterdayPrefix(_formatHhMm(scheduledDt))
              : _formatHhMm(scheduledDt);
          final nowLabel = _formatHhMm(now);
          final diffMin = planSlotMinutesDelta(selectedSlot, now);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                wf.planApplyTimeDesc(diffMin),
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontSm,
                  height: 1.45,
                ),
              ),
              if (displaySlots.length > 1) ...[
                const SizedBox(height: 12),
                Text(
                  wf.planApplyChooseSlotLabel,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 190),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: displaySlots.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, index) {
                      final slot = displaySlots[index];
                      final isSelected = selectedSlot.id == slot.id;
                      final isNearest = nearest.id == slot.id;
                      final dayLabel = (slot.weekday >= 1 && slot.weekday <= 7)
                          ? pe.weekdaysShort[slot.weekday - 1]
                          : '';
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            setDialogState(() => selectedSlot = slot),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? t.primary.soft : t.bgActivity,
                            border: Border.all(
                              color: isSelected
                                  ? t.primary.base
                                  : t.dividerHairline,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                slot.time,
                                style: TextStyle(
                                  color: isSelected
                                      ? t.primary.text
                                      : t.textPrimary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (todaySlots.isEmpty &&
                                  dayLabel.isNotEmpty) ...[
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
                                '${formatDoseAmount(slot.doseAmount)} ${plan.doseUnitForSlot(slot)}',
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontSm,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (isNearest) ...[
                                const SizedBox(width: 8),
                                VlPillBadge(
                                  label: df.nearestSlotBadge,
                                  backgroundColor: t.primary.base,
                                  textColor: t.primary.ink,
                                  fontSize: scale.fontXs,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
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
              ],
              const SizedBox(height: 14),
              VlButton(
                variant: VlButtonVariant.primary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'clock',
                onPressed: () => Navigator.of(
                  dialogCtx,
                ).pop((slot: selectedSlot, takenAt: scheduledDt)),
                child: Text(wf.planApplyAtScheduledBtn(scheduledLabel)),
              ),
              const SizedBox(height: 8),
              VlButton(
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'check',
                onPressed: () => Navigator.of(
                  dialogCtx,
                ).pop((slot: selectedSlot, takenAt: now)),
                child: Text(wf.planApplyAtNowBtn(nowLabel)),
              ),
              const SizedBox(height: 8),
              VlButton(
                variant: VlButtonVariant.outline,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'calendar',
                onPressed: () async {
                  final picked = await showVlTimePickerDialog(
                    context: dialogCtx,
                    title: wf.planApplyCustomPickerTitle,
                    subtitle: plan.name.isNotEmpty
                        ? plan.name
                        : plan.drugName,
                    initialHour: scheduledDt.hour,
                    initialMinute: scheduledDt.minute,
                    cancelText: pe.cancel,
                    confirmText: pe.slotConfirmBtn,
                  );
                  if (picked == null || !dialogCtx.mounted) return;
                  final customDt = customDateTimeForTimeOfDay(
                    picked.hour,
                    picked.minute,
                    now,
                  );
                  Navigator.of(
                    dialogCtx,
                  ).pop((slot: selectedSlot, takenAt: customDt));
                },
                child: Text(wf.planApplyCustomTimeBtn),
              ),
              const SizedBox(height: 8),
              VlButton(
                variant: VlButtonVariant.neutral,
                shape: VlButtonShape.morph,
                block: true,
                onPressed: () => Navigator.of(dialogCtx).pop(null),
                child: Text(pe.cancel),
              ),
            ],
          );
        },
      );
    },
  );
}
