import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/engine_store.dart' show DisplayDose;
import 'dose_form_widgets.dart';

/// Placeholder panel shown when switching the DoseForm entry mode to Mood
/// (reserved for Pillar 2 Feelings & Mood module).
class DoseFormMoodPlaceholder extends StatelessWidget {
  const DoseFormMoodPlaceholder({super.key, required this.df});

  final DoseFormMessages df;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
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
    );
  }
}

/// Top preset-plan selector strip allowing one-tap fill of a regimen plan.
class DoseFormPlanPresetsBar extends StatelessWidget {
  const DoseFormPlanPresetsBar({
    super.key,
    required this.plans,
    required this.activePlanId,
    required this.msg,
    required this.onTapPlan,
  });

  final List<Plan> plans;
  final String? activePlanId;
  final TvpMessages msg;
  final ValueChanged<Plan> onTapPlan;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final df = msg.doseForm;

    return Container(
      padding: const EdgeInsets.all(10),
      color: t.bgSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VlIcon('calendar', size: 12, color: t.primary.text),
                  const SizedBox(width: 5),
                  Text(
                    df.applyPlanTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Flexible(
                child: Text(
                  df.applyPlanTip,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in plans)
                GestureDetector(
                  onTap: () => onTapPlan(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: activePlanId == p.id ? t.primary.base : t.bgChip,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          p.name.isNotEmpty ? p.name : msg.plans.unnamed,
                          style: TextStyle(
                            color: activePlanId == p.id
                                ? t.primary.ink
                                : t.textPrimary,
                            fontSize: scale.fontXs,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (p.slots.length > 1) ...[
                          const SizedBox(width: 5),
                          Text(
                            msg.planEditor.slotCountBadge(p.slots.length),
                            style: TextStyle(
                              color: activePlanId == p.id
                                  ? t.primary.ink.withValues(alpha: 0.85)
                                  : t.textMuted,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recent-doses quick-refill list shown before a substance is picked.
class DoseFormRecentDosesSection extends StatelessWidget {
  const DoseFormRecentDosesSection({
    super.key,
    required this.ctrl,
    required this.recent,
    required this.onPickDose,
  });

  final ValenceAppController ctrl;
  final List<DisplayDose> recent;
  final void Function(DrugRecord drug, DisplayDose dose) onPickDose;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            ctrl.messages.dashboard.recentThreeDoses,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (var i = 0; i < recent.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final d = recent[i];
              final drug = ctrl.engine.getDrug(d.drugId);
              final name = drug != null
                  ? getDrugPrimaryName(drug, loc)
                  : d.drugName;
              final routeLabel = getLocalizedRouteLabel(
                d.routeOfAdministration,
                loc,
              );
              final doseStr =
                  d.routeOfAdministration.toLowerCase() == 'patchremove'
                  ? routeLabel
                  : '${formatDoseAmount(d.doseAmount)} ${d.displayUnit} · $routeLabel';
              return RecentDoseRow(
                name: name,
                doseStr: doseStr,
                onTap: drug == null ? null : () => onPickDose(drug, d),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Slot switcher bar shown when an active multi-dose plan preset is loaded.
class DoseFormActivePlanSlotBar extends StatelessWidget {
  const DoseFormActivePlanSlotBar({
    super.key,
    required this.ctrl,
    required this.plan,
    required this.activeSlotId,
    required this.onSelectSlot,
    required this.onCancelPreset,
  });

  final ValenceAppController ctrl;
  final Plan plan;
  final String? activeSlotId;
  final ValueChanged<PlanScheduleSlot> onSelectSlot;
  final VoidCallback onCancelPreset;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final now = DateTime.now();
    final todaySlots = plan.slotsForWeekday(now.weekday);
    final slots = todaySlots.isNotEmpty ? todaySlots : plan.slots;
    final nearest = plan.nearestSlotForTime(now);
    final df = ctrl.messages.doseForm;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      color: t.bgActivity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              VlIcon('clock', size: 12, color: t.primary.text),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  df.selectSlotDialogTitle,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onCancelPreset,
                child: Text(
                  df.cancelPreset,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in slots)
                GestureDetector(
                  onTap: () => onSelectSlot(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    color: activeSlotId == s.id ? t.primary.base : t.bgSurface,
                    child: Text(
                      '${s.time} · ${formatDoseAmount(s.doseAmount)}${plan.doseUnitForSlot(s)}${nearest?.id == s.id ? ' (${df.nearestSlotBadge})' : ''}',
                      style: TextStyle(
                        color: activeSlotId == s.id
                            ? t.primary.ink
                            : t.textPrimary,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
