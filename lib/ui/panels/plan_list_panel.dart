import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/workbench_store.dart';
import '../widgets/flat_ui.dart';
import '../widgets/plan_slot_picker_dialog.dart';

class PlanListPanel extends StatefulWidget {
  const PlanListPanel({
    super.key,
    this.hideHeader = false,
    this.embedded = false,
    required this.onStartNewPlan,
    required this.onEditPlan,
  });

  final bool hideHeader;
  final bool embedded;
  final VoidCallback onStartNewPlan;
  final ValueChanged<Plan> onEditPlan;

  @override
  State<PlanListPanel> createState() => _PlanListPanelState();
}

class _PlanListPanelState extends State<PlanListPanel> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final plans = ctrl.engine.plans;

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
              if (!widget.embedded)
                ContextBar(
                  label: msg.plans.savedLabel,
                  meta: msg.plans.countText(plans.length),
                ),
              if (widget.embedded && plans.isNotEmpty)
                const SizedBox(height: 6),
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
                                return _PlanRow(
                                  plan: p,
                                  unnamed: msg.plans.unnamed,
                                  subtitle: p.description.isNotEmpty
                                      ? p.description
                                      : _planSummary(p, ctrl, msg),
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
                                    PlanScheduleSlot? chosenSlot;
                                    if (p.hasVaryingDoses) {
                                      chosenSlot =
                                          await showPlanSlotPickerDialog(
                                            context: context,
                                            ctrl: ctrl,
                                            plan: p,
                                          );
                                      if (chosenSlot == null) return;
                                    }
                                    final count = await ctrl.engine.applyPlan(
                                      p.id,
                                      slot: chosenSlot,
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
                                  onDelete: () async {
                                    final pName = p.name.isNotEmpty
                                        ? p.name
                                        : msg.plans.unnamed;
                                    await ctrl.engine.deletePlan(p.id);
                                    ctrl.toast.show(
                                      msg.plans.deletedToast(pName),
                                      tone: VlToastTone.info,
                                    );
                                  },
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
    required this.active,
    required this.onTap,
    required this.onApply,
    required this.onDelete,
  });

  final Plan plan;
  final String unnamed;
  final String subtitle;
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
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: t.primary.base.withValues(alpha: 0.18),
            highlightColor: t.primary.base.withValues(alpha: 0.08),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (widget.plan.reminderEnabled) ...[
                              const SizedBox(width: 8),
                              VlBadge(
                                tone: VlTone.secondary,
                                size: VlBadgeSize.xs,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    VlIcon(
                                      'bell',
                                      size: 10,
                                      color: t.secondary.text,
                                    ),
                                    if (widget.plan.slots.isNotEmpty) ...[
                                      const SizedBox(width: 4),
                                      Text(widget.plan.slots.first.time),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontSm,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  VlIconButton(
                    icon: 'play',
                    size: VlIconButtonSize.sm,
                    tone: VlIconButtonTone.primary,
                    onPressed: widget.onApply,
                  ),
                  const SizedBox(width: 6),
                  VlIconButton(
                    icon: 'trash',
                    size: VlIconButtonSize.sm,
                    tone: VlIconButtonTone.danger,
                    onPressed: widget.onDelete,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
