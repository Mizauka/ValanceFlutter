import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';
import '../widgets/plan_slot_picker_dialog.dart';

class PlanListPanel extends StatefulWidget {
  const PlanListPanel({
    super.key,
    this.hideHeader = false,
    required this.onStartNewPlan,
    required this.onEditPlan,
  });

  final bool hideHeader;
  final VoidCallback onStartNewPlan;
  final ValueChanged<Plan> onEditPlan;

  @override
  State<PlanListPanel> createState() => _PlanListPanelState();
}

class _PlanListPanelState extends State<PlanListPanel> {
  String _search = '';
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final plans = ctrl.engine.plans;
        final q = _search.trim().toLowerCase();
        final filtered = q.isEmpty
            ? plans
            : plans
                  .where(
                    (p) =>
                        p.name.toLowerCase().contains(q) ||
                        p.description.toLowerCase().contains(q) ||
                        p.drugName.toLowerCase().contains(q),
                  )
                  .toList();

        final grouped = <String, List<Plan>>{};
        for (final p in filtered) {
          final rawDate = p.updatedAt.isNotEmpty ? p.updatedAt : p.createdAt;
          final date = rawDate.length >= 10
              ? rawDate.substring(0, 10).replaceAll('-', '/')
              : msg.history.uncategorized;
          grouped.putIfAbsent(date, () => []).add(p);
        }
        final sortedDates = grouped.keys.toList()
          ..sort((a, b) => b.compareTo(a));

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                PanelHeader(
                  title: msg.plans.title,
                  action: VlButton(
                    size: VlButtonSize.xs,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'plus',
                    onPressed: widget.onStartNewPlan,
                    child: Text(msg.plans.newBtn),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(scale.panePad),
                child: VlInput(
                  value: _search,
                  shape: VlInputShape.pill,
                  prefixIcon: 'search',
                  clearable: true,
                  placeholder: msg.plans.searchPlaceholder,
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              ContextBar(
                label: msg.plans.savedLabel,
                meta: msg.plans.countText(plans.length),
              ),
              Expanded(
                child: sortedDates.isEmpty
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 32,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: t.primary.base,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                msg.plans.emptyTitle,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontBase,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                msg.plans.emptyDesc,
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
                      )
                    : VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          scale.panePad,
                          scale.panePad,
                          scale.panePad,
                          scale.isPhone
                              ? VlDockSheet.dockedClearance(context)
                              : scale.panePad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final date in sortedDates) ...[
                              GroupSectionBar(title: date),
                              const SizedBox(height: 4),
                              for (final p in grouped[date]!)
                                _PlanRow(
                                  plan: p,
                                  unnamed: msg.plans.unnamed,
                                  subtitle: p.description.isNotEmpty
                                      ? p.description
                                      : _planSummary(
                                          p,
                                          ctrl,
                                          msg,
                                        ),
                                  active: _selectedId == p.id,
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
                                ),
                              const SizedBox(height: 10),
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
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: VlMotion.fast,
          curve: VlMotion.standard,
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: widget.active
                ? t.primary.soft
                : (_hover ? t.bgHover : t.bgActivity),
            border: Border(
              left: BorderSide(
                color: widget.active ? t.primary.base : t.dividerStrong,
                width: 3,
              ),
            ),
          ),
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
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (widget.plan.reminderEnabled) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: t.secondary.soft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VlIcon('bell', size: 10, color: t.secondary.text),
                                if (widget.plan.slots.isNotEmpty) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    widget.plan.slots.first.time,
                                    style: TextStyle(
                                      color: t.secondary.text,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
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
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              VlIconButton(
                icon: 'play',
                size: VlIconButtonSize.xs,
                tone: VlIconButtonTone.primary,
                onPressed: widget.onApply,
              ),
              const SizedBox(width: 4),
              VlIconButton(
                icon: 'trash',
                size: VlIconButtonSize.xs,
                tone: VlIconButtonTone.danger,
                onPressed: widget.onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _planSummary(
  Plan plan,
  ValenceAppController ctrl,
  TvpMessages msg,
) {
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
