import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feeling_composer.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart' show DisplayDose;
import '../../state/substance_colors_store.dart';
import '../panels/plan_list_panel.dart';
import '../panels/right_panel.dart';
import '../views/dose_form_view.dart';
import '../views/dose_form_widgets.dart';
import '../widgets/plan_apply_time_dialog.dart';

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
  final GlobalKey _unplannedDoseFormKey = GlobalKey();
  String _mode = 'dose';
  int _direction = 1;
  bool _showUnplannedForm = false;
  int _lastOpenNonce = -1;
  VlDockDetent _lastDetent = VlDockDetent.docked;

  Future<void> _quickApplyPlan(
    BuildContext context,
    ValenceAppController ctrl,
    Plan plan,
  ) async {
    final loc = ctrl.locale.locale;
    if (!plan.isConfigured) {
      ctrl.workbench.startEditPlan(plan, loc);
      return;
    }

    final msg = ctrl.messages;
    final now = DateTime.now();
    PlanScheduleSlot? chosenSlot;
    DateTime chosenTime = now;

    if (shouldPromptPlanApplyTime(plan, now)) {
      final picked = await showPlanApplyTimeDialog(
        context: context,
        ctrl: ctrl,
        plan: plan,
        referenceTime: now,
      );
      if (picked == null || !context.mounted) return;
      chosenSlot = picked.slot;
      chosenTime = picked.takenAt;
    } else {
      chosenSlot = plan.nearestSlotForTime(now);
    }

    final targetSlot = chosenSlot ?? plan.nearestSlotForTime(chosenTime);
    if (targetSlot != null) {
      final drug = ctrl.engine.getDrug(plan.drugId);
      if (drug != null) {
        final slotRoute = plan.routeForSlot(targetSlot);
        final slotUnit = plan.doseUnitForSlot(targetSlot);
        final density = drug.parameters['density_g_per_ml'] ?? 1.0;
        final candMg = slotRoute.toLowerCase() == 'patchremove'
            ? 0.0
            : doseToMg(
                targetSlot.doseAmount,
                slotUnit.isNotEmpty ? slotUnit : 'mg',
                densityGPerMl: density,
                weightKg: ctrl.engine.weight,
              );
        final alerts = evaluateCandidateDdiAlerts(
          ctrl: ctrl,
          candidateDrug: drug,
          candidateTimeH: dateTimeToEpochHours(chosenTime),
          candidateRoute: slotRoute,
          candidateDoseMg: candMg,
        );
        if (!context.mounted) return;
        final proceed = await confirmHighRiskDdiIfNeeded(
          context: context,
          ctrl: ctrl,
          alerts: alerts,
        );
        if (!proceed || !context.mounted) return;
      }
    }

    final count = await ctrl.engine.applyPlan(
      plan.id,
      slot: chosenSlot,
      startTimeMs: chosenTime.millisecondsSinceEpoch.toDouble(),
    );
    final pName = plan.name.isNotEmpty ? plan.name : msg.plans.unnamed;
    if (count > 0) {
      ctrl.toast.show(
        msg.plans.appliedToast(pName, count),
        tone: VlToastTone.success,
      );
      ctrl.workbench.setMobileDockDetent(VlDockDetent.docked);
    } else {
      ctrl.toast.show(msg.plans.emptyPlanToast, tone: VlToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.workbench,
        ctrl.engine,
        ctrl.colors,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final fMsg = msg.feelings;
        final tl = msg.timelineHome;
        final clinicalMsg = getClinicalUiMessages(ctrl.locale.locale);
        final wb = ctrl.workbench;
        final loc = ctrl.locale.locale;
        final isFull = wb.mobileDockDetent == VlDockDetent.full;

        if (_lastOpenNonce != wb.addDoseOpenNonce) {
          _lastOpenNonce = wb.addDoseOpenNonce;
          _mode = 'dose';
          _showUnplannedForm =
              wb.addDosePresetDrugId != null || wb.addDosePresetPlanId != null;
        } else if (wb.mobileDockDetent == VlDockDetent.docked &&
            _lastDetent != VlDockDetent.docked) {
          _showUnplannedForm = false;
        }
        _lastDetent = wb.mobileDockDetent;

        final plans = ctrl.engine.plans;
        final now = DateTime.now();

        final Widget doseTabBody = VlTransitionSwitcher(
          activeKey: _showUnplannedForm ? 'unplanned' : 'hub',
          direction: _showUnplannedForm ? 1 : -1,
          preset: VlTransitionPreset.slideFadeH,
          child: _showUnplannedForm
              ? Column(
                  key: const ValueKey('dock-unplanned-dose-form'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          key: const ValueKey('dock-back-to-plans-btn'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              setState(() => _showUnplannedForm = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: t.bgChip,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                RotatedBox(
                                  quarterTurns: 2,
                                  child: VlIcon(
                                    'chevron-right',
                                    size: 12,
                                    color: t.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  tl.dockBackToPlansBtn,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: scale.fontSm,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tl.dockUnplannedDoseTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DoseFormView(
                      key: _unplannedDoseFormKey,
                      inSheet: true,
                      hidePlanPresets: true,
                    ),
                  ],
                )
              : Column(
                  key: const ValueKey('dock-dose-cards-hub'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < plans.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _DockPlanCard(
                        key: ValueKey('dock-plan-card-${plans[i].id}'),
                        ctrl: ctrl,
                        plan: plans[i],
                        now: now,
                        msg: msg,
                        tl: tl,
                        clinicalMsg: clinicalMsg,
                        onTapLog: () => unawaited(
                          _quickApplyPlan(context, ctrl, plans[i]),
                        ),
                        onTapEdit: () => wb.startEditPlan(plans[i], loc),
                      ),
                    ],
                    if (plans.isNotEmpty) const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _DockActionCard(
                              key: const ValueKey('dock-new-plan-card'),
                              icon: 'calendar',
                              iconBg: t.secondary.soft,
                              iconColor: t.secondary.text,
                              title: tl.dockNewPlanTitle,
                              subtitle: tl.dockNewPlanDesc,
                              onTap: () => wb.startNewPlan(loc),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DockActionCard(
                              key: const ValueKey('dock-unplanned-dose-card'),
                              icon: 'flask',
                              iconBg: t.primary.soft,
                              iconColor: t.primary.text,
                              title: tl.dockUnplannedDoseTitle,
                              subtitle: tl.dockUnplannedDoseDesc,
                              onTap: () =>
                                  setState(() => _showUnplannedForm = true),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        );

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
            const SizedBox(height: 14),
            VlTransitionSwitcher(
              activeKey: _mode,
              direction: _direction,
              preset: VlTransitionPreset.slideFadeH,
              child: _mode == 'dose'
                  ? doseTabBody
                  : FeelingComposer(
                      key: const ValueKey('dock-feeling-composer'),
                      inDockSheet: true,
                      expanded: isFull,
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

class _DockPlanCard extends StatelessWidget {
  const _DockPlanCard({
    super.key,
    required this.ctrl,
    required this.plan,
    required this.now,
    required this.msg,
    required this.tl,
    required this.clinicalMsg,
    required this.onTapLog,
    required this.onTapEdit,
  });

  final ValenceAppController ctrl;
  final Plan plan;
  final DateTime now;
  final TvpMessages msg;
  final TimelineHomeMessages tl;
  final ClinicalUiMessages clinicalMsg;
  final VoidCallback onTapLog;
  final VoidCallback onTapEdit;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final drug = ctrl.engine.getDrug(plan.drugId);
    final colorKey = resolveSubstanceColorKey(
      groupId: drug?.groupId,
      drugId: plan.drugId,
      name: plan.drugName,
    );
    final accent = plan.drugId.isNotEmpty
        ? ctrl.colors.getSubstanceFlutterColor(colorKey)
        : t.secondary.base;

    final planTitle = plan.name.isNotEmpty ? plan.name : msg.plans.unnamed;
    final drugLabel = plan.drugId.isNotEmpty
        ? resolveDisplayDrugName(
            plan.drugId,
            plan.drugName,
            ctrl.engine.allDrugs,
            loc,
          )
        : '';

    final todaySlots = plan.slotsForWeekday(now.weekday);
    final todaySlotCount = todaySlots.length;
    final takenToday = todaySlotCount > 0
        ? _countTodayPlanDoses(plan, ctrl.engine.doses, now)
        : 0;
    final adherenceComplete = todaySlotCount > 0 && takenToday >= todaySlotCount;

    final nearest = plan.nearestSlotForTime(now);
    final detailParts = <String>[];
    if (drugLabel.isNotEmpty) detailParts.add(drugLabel);
    if (nearest != null) {
      final unit = plan.doseUnitForSlot(nearest);
      detailParts.add('${formatDoseAmount(nearest.doseAmount)} $unit');
    }
    final uniqueTimes = <String>[];
    for (final s in todaySlots.isNotEmpty ? todaySlots : plan.slots) {
      if (!uniqueTimes.contains(s.time)) uniqueTimes.add(s.time);
    }
    if (uniqueTimes.isNotEmpty) {
      detailParts.add(uniqueTimes.take(3).join(' / '));
    }

    final weekdayLabels = msg.planEditor.weekdaysShort;
    final scheduleDays = plan.weekdays
        .where((d) => d >= 1 && d <= 7)
        .map((d) => weekdayLabels[d - 1])
        .join(' ');

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.dividerHairline),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTapLog,
                  onLongPress: onTapEdit,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                planTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (todaySlotCount > 0) ...[
                              const SizedBox(width: 8),
                              VlPillBadge(
                                label: clinicalMsg.planTodayAdherenceBadge(
                                  takenToday,
                                  todaySlotCount,
                                ),
                                backgroundColor: adherenceComplete
                                    ? t.secondary.soft
                                    : t.bgChip,
                                textColor: adherenceComplete
                                    ? t.secondary.text
                                    : t.textSecondary,
                                fontSize: scale.fontXs,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (detailParts.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            detailParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                scheduleDays.isNotEmpty
                                    ? scheduleDays
                                    : msg.plans.dosesCountDesc(
                                        plan.slots.length,
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: plan.isConfigured
                                    ? t.primary.soft
                                    : t.bgChip,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  VlIcon(
                                    plan.isConfigured ? 'check' : 'edit',
                                    size: 11,
                                    color: plan.isConfigured
                                        ? t.primary.text
                                        : t.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    plan.isConfigured
                                        ? tl.dockPlanQuickLogHint
                                        : tl.dockPlanSetupHint,
                                    style: TextStyle(
                                      color: plan.isConfigured
                                          ? t.primary.text
                                          : t.textSecondary,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              key: ValueKey('dock-plan-edit-${plan.id}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: onTapEdit,
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: t.bgChip,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: VlIcon(
                                    'edit',
                                    size: 12,
                                    color: t.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

class _DockActionCard extends StatelessWidget {
  const _DockActionCard({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.dividerHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: VlIcon(icon, size: 17, color: iconColor),
                  ),
                ),
                const Spacer(),
                VlIcon('chevron-right', size: 13, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontMd,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int _countTodayPlanDoses(Plan plan, List<DisplayDose> doses, DateTime now) {
  if (plan.drugId.isEmpty) return 0;
  final dayStart = DateTime(now.year, now.month, now.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final startS = dayStart.millisecondsSinceEpoch / 1000.0;
  final endS = dayEnd.millisecondsSinceEpoch / 1000.0;
  var count = 0;
  for (final d in doses) {
    if (d.drugId == plan.drugId &&
        d.timestamp >= startS &&
        d.timestamp < endS) {
      count++;
    }
  }
  return count;
}

