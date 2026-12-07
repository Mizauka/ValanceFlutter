import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart' show DisplayDose;
import '../../state/workbench_store.dart';
import '../views/dose_form_widgets.dart';
import '../views/inventory/inventory_view.dart';
import '../widgets/flat_ui.dart';
import '../widgets/plan_apply_time_dialog.dart';

class PlanListPanel extends StatefulWidget {
  const PlanListPanel({
    super.key,
    this.hideHeader = false,
    this.embedded = false,
    this.nowProvider,
    required this.onStartNewPlan,
    required this.onEditPlan,
  });

  final bool hideHeader;
  final bool embedded;
  final DateTime Function()? nowProvider;
  final VoidCallback onStartNewPlan;
  final ValueChanged<Plan> onEditPlan;

  @override
  State<PlanListPanel> createState() => _PlanListPanelState();
}

class _PlanListPanelState extends State<PlanListPanel> {
  String? _selectedId;
  final Set<String> _removingPlanIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final clinicalMsg = getClinicalUiMessages(ctrl.locale.locale);
        final plans = ctrl.engine.plans;
        final now = widget.nowProvider?.call() ?? DateTime.now();

        Widget wrapBody(Widget child) =>
            widget.embedded ? child : Expanded(child: child);

        Widget wrapScroll(Widget child) => widget.embedded
            ? child
            : VlScrollArea(
                padding: EdgeInsets.fromLTRB(
                  scale.panePad,
                  0,
                  scale.panePad,
                  scale.isPhone
                      ? VlDockSheet.dockedClearance(context)
                      : scale.panePad,
                ),
                child: child,
              );

        return Container(
          color: (widget.hideHeader || widget.embedded)
              ? t.bgBase
              : t.bgSurface,
          child: Column(
            mainAxisSize: widget.embedded ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.embedded)
                FlatSectionHeader(
                  title: msg.plans.title,
                  meta: msg.plans.countText(plans.length),
                )
              else if (!widget.hideHeader)
                PanelHeader(
                  title: msg.plans.title,
                  action: VlButton(
                    size: VlButtonSize.md,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'plus',
                    onPressed: widget.onStartNewPlan,
                    child: Text(msg.plans.newBtn),
                  ),
                ),
              if (!widget.embedded) ...[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    10,
                    scale.panePad,
                    6,
                  ),
                  child: InventoryShortcutCard(
                    key: const ValueKey('planning-open-inventory-card'),
                    bg: t.bgActivity,
                  ),
                ),
                ContextBar(
                  label: msg.plans.savedLabel,
                  meta: msg.plans.countText(plans.length),
                ),
              ],
              if (widget.embedded && plans.isNotEmpty)
                const SizedBox(height: 10),
              wrapBody(
                plans.isEmpty
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: VlEmptyState(
                            compact: true,
                            shape: M3ShapeName.flower,
                            icon: 'calendar',
                            title: msg.plans.emptyTitle,
                            description: msg.plans.emptyDesc,
                          ),
                        ),
                      )
                    : wrapScroll(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < plans.length; i++) ...[
                              if (i > 0) const VlDivider(),
                              () {
                                final p = plans[i];
                                final todaySlotCount = p
                                    .slotsForWeekday(now.weekday)
                                    .length;
                                final takenToday = todaySlotCount > 0
                                    ? _countTodayPlanDoses(
                                        p,
                                        ctrl.engine.doses,
                                        now,
                                      )
                                    : 0;
                                return VlAnimatedRowRemoval(
                                  key: ValueKey('plan-removal-${p.id}'),
                                  removing: _removingPlanIds.contains(p.id),
                                  onRemoved: () async {
                                    await ctrl.deletePlanWithUndo(p.id);
                                    if (!mounted) return;
                                    setState(
                                      () => _removingPlanIds.remove(p.id),
                                    );
                                  },
                                  child: _PlanRow(
                                  plan: p,
                                  unnamed: msg.plans.unnamed,
                                  subtitle: p.description.isNotEmpty
                                      ? p.description
                                      : _planSummary(p, ctrl, msg),
                                  adherenceLabel: todaySlotCount > 0
                                      ? clinicalMsg.planTodayAdherenceBadge(
                                          takenToday,
                                          todaySlotCount,
                                        )
                                      : null,
                                  adherenceComplete:
                                      todaySlotCount > 0 &&
                                      takenToday >= todaySlotCount,
                                  applyTooltip: msg.plans.applyTitle,
                                  canApply: p.isConfigured,
                                  active: ctrl.workbench.isMobile
                                      ? (ctrl.workbench.mobileSheet?.kind ==
                                                MobileSheetKind.planEditor &&
                                            ctrl.workbench.editingPlan?.id ==
                                                p.id)
                                      : _selectedId == p.id,
                                  onTap: () {
                                    setState(() => _selectedId = p.id);
                                    widget.onEditPlan(p);
                                  },
                                  onApply: () async {
                                    final applyNow =
                                        widget.nowProvider?.call() ??
                                        DateTime.now();
                                    PlanScheduleSlot? chosenSlot;
                                    DateTime chosenTime = applyNow;
                                    if (shouldPromptPlanApplyTime(
                                      p,
                                      applyNow,
                                    )) {
                                      final picked =
                                          await showPlanApplyTimeDialog(
                                            context: context,
                                            ctrl: ctrl,
                                            plan: p,
                                            referenceTime: applyNow,
                                          );
                                      if (picked == null || !context.mounted) {
                                        return;
                                      }
                                      chosenSlot = picked.slot;
                                      chosenTime = picked.takenAt;
                                    } else {
                                      chosenSlot = p.nearestSlotForTime(
                                        applyNow,
                                      );
                                    }
                                    final targetSlot =
                                        chosenSlot ??
                                        p.nearestSlotForTime(chosenTime);
                                    if (targetSlot != null) {
                                      final drug = ctrl.engine.getDrug(
                                        p.drugId,
                                      );
                                      if (drug != null) {
                                        final slotRoute = p.routeForSlot(
                                          targetSlot,
                                        );
                                        final slotUnit = p.doseUnitForSlot(
                                          targetSlot,
                                        );
                                        final density =
                                            drug.parameters[
                                                'density_g_per_ml'] ??
                                            1.0;
                                        final candMg =
                                            slotRoute.toLowerCase() ==
                                                'patchremove'
                                            ? 0.0
                                            : doseToMg(
                                                targetSlot.doseAmount,
                                                slotUnit.isNotEmpty
                                                    ? slotUnit
                                                    : 'mg',
                                                densityGPerMl: density,
                                                weightKg: ctrl.engine.weight,
                                              );
                                        final alerts =
                                            evaluateCandidateDdiAlerts(
                                              ctrl: ctrl,
                                              candidateDrug: drug,
                                              candidateTimeH:
                                                  dateTimeToEpochHours(
                                                    chosenTime,
                                                  ),
                                              candidateRoute: slotRoute,
                                              candidateDoseMg: candMg,
                                            );
                                        if (!context.mounted) return;
                                        final proceed =
                                            await confirmHighRiskDdiIfNeeded(
                                              context: context,
                                              ctrl: ctrl,
                                              alerts: alerts,
                                            );
                                        if (!proceed || !context.mounted) {
                                          return;
                                        }
                                      }
                                    }
                                    final count = await ctrl.engine.applyPlan(
                                      p.id,
                                      slot: chosenSlot,
                                      startTimeMs: chosenTime
                                          .millisecondsSinceEpoch
                                          .toDouble(),
                                    );
                                    final pName = p.name.isNotEmpty
                                        ? p.name
                                        : msg.plans.unnamed;
                                    if (count > 0) {
                                      ctrl.toast.show(
                                        msg.plans.appliedToast(pName, count),
                                        tone: VlToastTone.success,
                                      );
                                      ctrl.workbench.openCurveTab();
                                    } else {
                                      ctrl.toast.show(
                                        msg.plans.emptyPlanToast,
                                        tone: VlToastTone.error,
                                      );
                                    }
                                  },
                                  onDelete: () {
                                    if (_removingPlanIds.contains(p.id)) return;
                                    setState(() => _removingPlanIds.add(p.id));
                                  },
                                ),
                              );
                              }(),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanRow extends StatefulWidget {
  const _PlanRow({
    required this.plan,
    required this.unnamed,
    required this.subtitle,
    this.adherenceLabel,
    this.adherenceComplete = false,
    required this.applyTooltip,
    required this.canApply,
    required this.active,
    required this.onTap,
    required this.onApply,
    required this.onDelete,
  });

  final Plan plan;
  final String unnamed;
  final String subtitle;
  final String? adherenceLabel;
  final bool adherenceComplete;
  final String applyTooltip;
  final bool canApply;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  @override
  State<_PlanRow> createState() => _PlanRowState();
}

class _PlanRowState extends State<_PlanRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: AnimatedContainer(
        duration: VlMotion.fast,
        curve: VlMotion.standard,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: widget.active
              ? t.primary.soft
              : _hover
              ? t.bgHover.withValues(alpha: 0.42)
              : t.bgHover.withValues(alpha: 0),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.plan.name.isNotEmpty
                                    ? widget.plan.name
                                    : widget.unnamed,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (widget.adherenceLabel != null) ...[
                              const SizedBox(width: 6),
                              VlPillBadge(
                                label: widget.adherenceLabel!,
                                backgroundColor: widget.adherenceComplete
                                    ? t.secondary.soft
                                    : t.bgChip,
                                textColor: widget.adherenceComplete
                                    ? t.secondary.text
                                    : t.textSecondary,
                                fontSize: scale.fontXs,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontXs,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.canApply) ...[
                    const SizedBox(width: 8),
                    VlIconButton(
                      icon: 'check',
                      size: VlIconButtonSize.md,
                      tone: VlIconButtonTone.primary,
                      tooltip: widget.applyTooltip,
                      onPressed: widget.onApply,
                    ),
                  ],
                  const SizedBox(width: 8),
                  VlIcon('chevron-right', size: 12, color: t.textMuted),
                ],
              ),
            ),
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

String _planSummary(Plan plan, ValenceAppController ctrl, TvpMessages msg) {
  final loc = ctrl.locale.locale;
  final parts = <String>[];
  if (plan.drugId.isNotEmpty) {
    parts.add(
      resolveDisplayDrugName(
        plan.drugId,
        plan.drugName,
        ctrl.engine.allDrugs,
        loc,
      ),
    );
  }
  if (plan.weekdays.isNotEmpty) {
    final labels = msg.planEditor.weekdaysShort;
    final days = plan.weekdays
        .where((d) => d >= 1 && d <= 7)
        .map((d) => labels[d - 1])
        .join(' ');
    if (days.isNotEmpty) parts.add(days);
  }
  parts.add(msg.plans.dosesCountDesc(plan.slots.length));
  return parts.join(' · ');
}
