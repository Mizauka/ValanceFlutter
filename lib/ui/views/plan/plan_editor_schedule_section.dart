import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';

/// Weekly weekday selector, per-day slot timeline editor, and native reminder
/// toggle extracted from [PlanEditorView].
class PlanEditorWeeklyScheduleCard extends StatelessWidget {
  const PlanEditorWeeklyScheduleCard({
    super.key,
    required this.ctrl,
    required this.drugId,
    required this.defaultRoute,
    required this.weekdays,
    required this.slots,
    required this.syncAcrossDays,
    required this.templateSlots,
    required this.reminderEnabled,
    required this.doseCtrlForSlot,
    required this.unitForRoute,
    required this.routeOptionsFor,
    required this.onToggleWeekday,
    required this.onToggleSyncAcrossDays,
    required this.onCopyDayToOthers,
    required this.onOpenSlotDialog,
    required this.onChangeSlotRoute,
    required this.onChangeSlotDose,
    required this.onRemoveSlot,
    required this.onToggleReminder,
  });

  final ValenceAppController ctrl;
  final String drugId;
  final String defaultRoute;
  final Set<int> weekdays;
  final List<PlanScheduleSlot> slots;
  final bool syncAcrossDays;
  final List<PlanScheduleSlot> templateSlots;
  final bool reminderEnabled;
  final TextEditingController Function(PlanScheduleSlot slot) doseCtrlForSlot;
  final String Function(String route, DrugRecord? drug) unitForRoute;
  final List<VlSelectOption<String>> Function({
    required DrugRecord? selectedDrug,
    required String currentRoute,
    required VlLocale locale,
  })
  routeOptionsFor;
  final ValueChanged<int> onToggleWeekday;
  final ValueChanged<bool> onToggleSyncAcrossDays;
  final ValueChanged<int> onCopyDayToOthers;
  final void Function(int weekday, {PlanScheduleSlot? existing})
  onOpenSlotDialog;
  final void Function(PlanScheduleSlot slot, String nextRoute, String nextUnit)
  onChangeSlotRoute;
  final void Function(PlanScheduleSlot slot, double parsedDose)
  onChangeSlotDose;
  final ValueChanged<String> onRemoveSlot;
  final ValueChanged<bool> onToggleReminder;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final pe = ctrl.messages.planEditor;
    final wf = ctrl.messages.workflow;
    const sunToSat = [7, 1, 2, 3, 4, 5, 6];
    final sortedDays = [
      for (final wd in sunToSat)
        if (weekdays.contains(wd)) wd,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pe.weekdaysLabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final wd in sunToSat)
                _WeekdayToggleButton(
                  label: pe.weekdaysSunToSat[wd % 7],
                  selected: weekdays.contains(wd),
                  onTap: () => onToggleWeekday(wd),
                ),
            ],
          ),
        ),
        if (sortedDays.length > 1) ...[
          const SizedBox(height: 12),
          VlSegmentedControl<bool>(
            value: syncAcrossDays,
            size: VlSegmentSize.md,
            surface: VlSegmentSurface.activity,
            fullWidth: true,
            options: [
              VlSegmentOption(value: true, label: wf.planScheduleSyncMode),
              VlSegmentOption(value: false, label: wf.planSchedulePerDayMode),
            ],
            onChanged: onToggleSyncAcrossDays,
          ),
        ],
        const SizedBox(height: 16),
        if (sortedDays.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: t.bgElevated,
              border: Border.all(color: t.dividerHairline),
            ),
            child: Text(
              pe.noDaysSelectedHint,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: scale.fontSm),
            ),
          )
        else if (syncAcrossDays)
          _PlanEditorDayScheduleSection(
            key: const ValueKey('plan-day-synced'),
            ctrl: ctrl,
            drugId: drugId,
            defaultRoute: defaultRoute,
            weekday: sortedDays.first,
            headerTitle: sortedDays.length > 1
                ? wf.planDailyScheduleHeader
                : pe.weekdaysFull[sortedDays.first - 1],
            syncHint: sortedDays.length > 1
                ? wf.planDailySyncHint(sortedDays.length)
                : null,
            slots: templateSlots,
            filterByWeekday: false,
            doseCtrlForSlot: doseCtrlForSlot,
            unitForRoute: unitForRoute,
            routeOptionsFor: routeOptionsFor,
            onOpenSlotDialog: onOpenSlotDialog,
            onChangeSlotRoute: onChangeSlotRoute,
            onChangeSlotDose: onChangeSlotDose,
            onRemoveSlot: onRemoveSlot,
          )
        else
          for (var i = 0; i < sortedDays.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _PlanEditorDayScheduleSection(
              key: ValueKey('plan-day-${sortedDays[i]}'),
              ctrl: ctrl,
              drugId: drugId,
              defaultRoute: defaultRoute,
              weekday: sortedDays[i],
              slots: slots,
              showCopyToOthers: sortedDays.length > 1,
              onCopyToOthers: () => onCopyDayToOthers(sortedDays[i]),
              doseCtrlForSlot: doseCtrlForSlot,
              unitForRoute: unitForRoute,
              routeOptionsFor: routeOptionsFor,
              onOpenSlotDialog: onOpenSlotDialog,
              onChangeSlotRoute: onChangeSlotRoute,
              onChangeSlotDose: onChangeSlotDose,
              onRemoveSlot: onRemoveSlot,
            ),
          ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.bgElevated,
            border: Border.all(color: t.dividerHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  VlIcon('bell', size: 14, color: t.primary.text),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pe.reminderTitle,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  VlSwitch(
                    value: reminderEnabled,
                    onChanged: onToggleReminder,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                pe.reminderNativeHint,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanEditorDayScheduleSection extends StatelessWidget {
  const _PlanEditorDayScheduleSection({
    super.key,
    required this.ctrl,
    required this.drugId,
    required this.defaultRoute,
    required this.weekday,
    this.headerTitle,
    this.syncHint,
    required this.slots,
    this.filterByWeekday = true,
    this.showCopyToOthers = false,
    this.onCopyToOthers,
    required this.doseCtrlForSlot,
    required this.unitForRoute,
    required this.routeOptionsFor,
    required this.onOpenSlotDialog,
    required this.onChangeSlotRoute,
    required this.onChangeSlotDose,
    required this.onRemoveSlot,
  });

  final ValenceAppController ctrl;
  final String drugId;
  final String defaultRoute;
  final int weekday;
  final String? headerTitle;
  final String? syncHint;
  final List<PlanScheduleSlot> slots;
  final bool filterByWeekday;
  final bool showCopyToOthers;
  final VoidCallback? onCopyToOthers;
  final TextEditingController Function(PlanScheduleSlot slot) doseCtrlForSlot;
  final String Function(String route, DrugRecord? drug) unitForRoute;
  final List<VlSelectOption<String>> Function({
    required DrugRecord? selectedDrug,
    required String currentRoute,
    required VlLocale locale,
  })
  routeOptionsFor;
  final void Function(int weekday, {PlanScheduleSlot? existing})
  onOpenSlotDialog;
  final void Function(PlanScheduleSlot slot, String nextRoute, String nextUnit)
  onChangeSlotRoute;
  final void Function(PlanScheduleSlot slot, double parsedDose)
  onChangeSlotDose;
  final ValueChanged<String> onRemoveSlot;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final pe = ctrl.messages.planEditor;
    final wf = ctrl.messages.workflow;
    final daySlots =
        (filterByWeekday
                ? slots.where((s) => s.weekday == weekday).toList()
                : List<PlanScheduleSlot>.from(slots))
          ..sort(
            (a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight),
          );
    final dotColor = drugId.isNotEmpty
        ? ctrl.colors.getSubstanceFlutterColor(drugId)
        : t.primary.base;
    final selectedDrug = drugId.isNotEmpty ? ctrl.engine.getDrug(drugId) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: VlTimelineDateRow(
                date: headerTitle ?? pe.weekdaysFull[weekday - 1],
                count: daySlots.length,
                isFirst: true,
                isLast: daySlots.isEmpty,
              ),
            ),
            if (showCopyToOthers &&
                daySlots.isNotEmpty &&
                onCopyToOthers != null) ...[
              const SizedBox(width: 6),
              VlIconButton(
                size: VlIconButtonSize.md,
                icon: 'copy',
                tooltip: wf.planCopyDayToOthersTooltip,
                onPressed: onCopyToOthers,
              ),
            ],
            const SizedBox(width: 8),
            VlButton(
              size: VlButtonSize.md,
              variant: VlButtonVariant.outline,
              shape: VlButtonShape.pill,
              icon: 'plus',
              onPressed: () => onOpenSlotDialog(weekday),
              child: Text(pe.addSlotBtn),
            ),
          ],
        ),
        if (syncHint != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 2, 0, 4),
            child: Text(
              syncHint!,
              style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
            ),
          ),
        if (daySlots.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 16,
              height: 6,
              child: Center(
                child: Container(width: 2, height: 6, color: t.dividerStrong),
              ),
            ),
          ),
        if (daySlots.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 4, 0, 8),
            child: Text(
              pe.dayEmptySlotsHint,
              style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
            ),
          )
        else
          for (var i = 0; i < daySlots.length; i++)
            PlanEditorSlotTimelineRow(
              key: ValueKey('plan-slot-${daySlots[i].id}'),
              pe: pe,
              weekday: weekday,
              slot: daySlots[i],
              defaultRoute: defaultRoute,
              dotColor: dotColor,
              selectedDrug: selectedDrug,
              locale: loc,
              isLast: i == daySlots.length - 1,
              doseCtrl: doseCtrlForSlot(daySlots[i]),
              unitForRoute: unitForRoute,
              routeOptionsFor: routeOptionsFor,
              onOpenSlotDialog: onOpenSlotDialog,
              onChangeSlotRoute: onChangeSlotRoute,
              onChangeSlotDose: onChangeSlotDose,
              onRemoveSlot: onRemoveSlot,
            ),
      ],
    );
  }
}

class PlanEditorSlotTimelineRow extends StatelessWidget {
  const PlanEditorSlotTimelineRow({
    super.key,
    required this.pe,
    required this.weekday,
    required this.slot,
    required this.defaultRoute,
    required this.dotColor,
    required this.selectedDrug,
    required this.locale,
    required this.isLast,
    required this.doseCtrl,
    required this.unitForRoute,
    required this.routeOptionsFor,
    required this.onOpenSlotDialog,
    required this.onChangeSlotRoute,
    required this.onChangeSlotDose,
    required this.onRemoveSlot,
  });

  final PlanEditorMessages pe;
  final int weekday;
  final PlanScheduleSlot slot;
  final String defaultRoute;
  final Color dotColor;
  final DrugRecord? selectedDrug;
  final VlLocale locale;
  final bool isLast;
  final TextEditingController doseCtrl;
  final String Function(String route, DrugRecord? drug) unitForRoute;
  final List<VlSelectOption<String>> Function({
    required DrugRecord? selectedDrug,
    required String currentRoute,
    required VlLocale locale,
  })
  routeOptionsFor;
  final void Function(int weekday, {PlanScheduleSlot? existing})
  onOpenSlotDialog;
  final void Function(PlanScheduleSlot slot, String nextRoute, String nextUnit)
  onChangeSlotRoute;
  final void Function(PlanScheduleSlot slot, double parsedDose)
  onChangeSlotDose;
  final ValueChanged<String> onRemoveSlot;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final slotRoute = slot.route != null && slot.route!.isNotEmpty
        ? slot.route!
        : defaultRoute;
    final slotUnit = slot.doseUnit != null && slot.doseUnit!.isNotEmpty
        ? slot.doseUnit!
        : unitForRoute(slotRoute, selectedDrug);
    final slotRouteOptions = routeOptionsFor(
      selectedDrug: selectedDrug,
      currentRoute: slotRoute,
      locale: locale,
    );

    final timeTrigger = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenSlotDialog(weekday, existing: slot),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            slot.time,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: t.secondary.text,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w700,
              fontFamily: 'Consolas',
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );

    final controlsRow = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          flex: 5,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: VlSelect<String>(
              value: slotRoute,
              options: slotRouteOptions,
              onChanged: (nextRoute) {
                final nextUnit = unitForRoute(nextRoute, selectedDrug);
                onChangeSlotRoute(slot, nextRoute, nextUnit);
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          flex: 5,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: VlInput(
              controller: doseCtrl,
              placeholder: pe.amountPlaceholder,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffix: Text(
                slotUnit,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onChanged: (raw) {
                final parsed = double.tryParse(raw.trim()) ?? 0;
                onChangeSlotDose(slot, parsed);
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        VlIconButton(
          size: VlIconButtonSize.md,
          icon: 'clock',
          onPressed: () => onOpenSlotDialog(weekday, existing: slot),
        ),
        const SizedBox(width: 4),
        VlIconButton(
          size: VlIconButtonSize.md,
          tone: VlIconButtonTone.danger,
          icon: 'close',
          onPressed: () => onRemoveSlot(slot.id),
        ),
      ],
    );

    Widget buildRailDot() => SizedBox(
      width: 16,
      child: Column(
        children: [
          Expanded(child: Container(width: 2, color: t.dividerStrong)),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          Expanded(
            child: Container(
              width: 2,
              color: isLast
                  ? t.dividerStrong.withValues(alpha: 0)
                  : t.dividerStrong,
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final rowW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final inlineTime = rowW >= (scale.isPhone ? 448.0 : 436.0);

        if (inlineTime) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildRailDot(),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 4, bottom: isLast ? 4 : 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        timeTrigger,
                        const SizedBox(width: 12),
                        Expanded(child: controlsRow),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildRailDot(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: timeTrigger,
                    ),
                  ),
                ],
              ),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 16,
                    child: Center(
                      child: Container(
                        width: 2,
                        color: isLast
                            ? t.dividerStrong.withValues(alpha: 0)
                            : t.dividerStrong,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4, bottom: isLast ? 4 : 10),
                      child: controlsRow,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WeekdayToggleButton extends StatefulWidget {
  const _WeekdayToggleButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_WeekdayToggleButton> createState() => _WeekdayToggleButtonState();
}

class _WeekdayToggleButtonState extends State<_WeekdayToggleButton> {
  bool _elasticPressing = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final activeRound = widget.selected || _elasticPressing;
    final baseBg = widget.selected ? t.primary.base : t.bgElevated;
    final bg = _elasticPressing
        ? vlPressBrighten(baseBg, tokens: t)
        : baseBg;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: VlElasticPress(
        onPressedChanged: (active) {
          if (mounted && _elasticPressing != active) {
            setState(() => _elasticPressing = active);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: _elasticPressing ? VlMotion.fast : VlMotion.morph,
            curve: VlMotion.standard,
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(activeRound ? 19 : 0),
              border: widget.selected
                  ? null
                  : Border.all(color: t.dividerHairline),
            ),
            child: Text(
              widget.label,
              style: TextStyle(
                color: widget.selected ? t.primary.ink : t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
