import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';
import '../widgets/android_keep_alive_dialog.dart';
import '../widgets/drug_picker_panel.dart';
import '../widgets/flat_ui.dart';

class PlanEditorView extends StatefulWidget {
  const PlanEditorView({
    super.key,
    required this.initialPlan,
    required this.isEditingExisting,
    this.inSheet = false,
    this.onDone,
  });

  final Plan initialPlan;
  final bool isEditingExisting;
  final bool inSheet;
  final VoidCallback? onDone;

  @override
  State<PlanEditorView> createState() => _PlanEditorViewState();
}

class _PlanEditorViewState extends State<PlanEditorView> {
  static const double _twoColumnMinWidth = 660.0;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  final Map<String, TextEditingController> _slotDoseCtrls = {};

  late String _drugId;
  late String _drugName;
  late String _route;
  late String _doseUnit;
  late Set<int> _weekdays;
  late List<PlanScheduleSlot> _slots;
  late bool _reminderEnabled;
  bool _confirmDelete = false;

  String _lastSlotDose = '1';

  @override
  void initState() {
    super.initState();
    final p = widget.initialPlan;
    _nameCtrl = TextEditingController(text: p.name);
    _descCtrl = TextEditingController(text: p.description);
    _drugId = p.drugId;
    _drugName = p.drugName;
    _route = p.route.isNotEmpty ? p.route : 'oral';
    _doseUnit = p.doseUnit.isNotEmpty ? p.doseUnit : 'mg';
    _weekdays = p.weekdays.toSet();
    _slots = List<PlanScheduleSlot>.from(p.slots);
    _reminderEnabled = p.reminderEnabled;
    if (_slots.isNotEmpty && _slots.first.doseAmount > 0) {
      _lastSlotDose = formatDoseAmount(_slots.first.doseAmount);
    }
    for (final slot in _slots) {
      _slotDoseCtrls[slot.id] = TextEditingController(
        text: formatDoseAmount(slot.doseAmount),
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    for (final c in _slotDoseCtrls.values) {
      c.dispose();
    }
    _slotDoseCtrls.clear();
    super.dispose();
  }

  TextEditingController _doseCtrlForSlot(PlanScheduleSlot slot) {
    return _slotDoseCtrls.putIfAbsent(
      slot.id,
      () => TextEditingController(text: formatDoseAmount(slot.doseAmount)),
    );
  }

  void _removeSlotById(String id) {
    _slots.removeWhere((s) => s.id == id);
    _slotDoseCtrls.remove(id)?.dispose();
  }

  double get _resolvedDefaultDose {
    final last = double.tryParse(_lastSlotDose);
    if (last != null && last > 0) return last;
    return 1.0;
  }

  static const List<String> _fallbackRoutes = [
    'oral',
    'sublingual',
    'injection',
    'sc',
    'gel',
    'transdermal',
    'patchApply',
    'nasal',
    'rectal',
  ];

  String _unitForRoute(String route, DrugRecord? drug) {
    if (drug != null) {
      for (final r in drug.routes) {
        if (r.route == route) {
          return r.unit.isNotEmpty ? r.unit : drug.doseUnit;
        }
      }
      return drug.doseUnit;
    }
    return _doseUnit;
  }

  List<VlSelectOption<String>> _routeOptionsFor({
    required DrugRecord? selectedDrug,
    required String currentRoute,
    required VlLocale locale,
  }) {
    final keys = <String>[];
    if (selectedDrug != null && selectedDrug.routes.isNotEmpty) {
      for (final r in selectedDrug.routes) {
        if (!keys.contains(r.route)) keys.add(r.route);
      }
    } else {
      keys.addAll(_fallbackRoutes);
    }
    if (currentRoute.isNotEmpty && !keys.contains(currentRoute)) {
      keys.insert(0, currentRoute);
    }
    return [
      for (final r in keys)
        VlSelectOption(
          value: r,
          label: getLocalizedRouteLabel(r, locale),
        ),
    ];
  }

  bool _isValidSlot(PlanScheduleSlot slot) {
    final r = (slot.route?.isNotEmpty == true ? slot.route! : _route)
        .toLowerCase();
    return slot.doseAmount > 0 || r == 'patchremove';
  }

  void _selectDrug(DrugRecord drug, VlLocale locale) {
    final firstRoute = drug.routes.isNotEmpty ? drug.routes.first : null;
    final defaultRoute = firstRoute?.route ?? 'oral';
    final defaultUnit = firstRoute?.unit ?? drug.doseUnit;
    final supportedRoutes = {for (final r in drug.routes) r.route};

    setState(() {
      _drugId = drug.drugId;
      _drugName = getDrugPrimaryName(drug, locale);
      _route = defaultRoute;
      _doseUnit = defaultUnit;
      for (var i = 0; i < _slots.length; i++) {
        final s = _slots[i];
        final curRoute = s.route?.isNotEmpty == true ? s.route! : defaultRoute;
        final nextRoute = supportedRoutes.contains(curRoute)
            ? curRoute
            : defaultRoute;
        final nextUnit = _unitForRoute(nextRoute, drug);
        _slots[i] = s.copyWith(route: nextRoute, doseUnit: nextUnit);
      }
    });
  }

  void _toggleWeekday(int weekday) {
    setState(() {
      if (_weekdays.contains(weekday)) {
        _weekdays.remove(weekday);
        final removed = _slots.where((s) => s.weekday == weekday).toList();
        for (final s in removed) {
          _removeSlotById(s.id);
        }
      } else {
        _weekdays.add(weekday);
      }
    });
  }

  Future<void> _openSlotDialog({
    required BuildContext context,
    required ValenceAppController ctrl,
    required int weekday,
    PlanScheduleSlot? existing,
  }) async {
    final pe = ctrl.messages.planEditor;
    final initialParts = (existing?.time ?? '09:00').split(':');
    final initialHour =
        (initialParts.isNotEmpty ? int.tryParse(initialParts[0]) : null) ?? 9;
    final initialMinute =
        (initialParts.length > 1 ? int.tryParse(initialParts[1]) : null) ?? 0;

    final picked = await showVlTimePickerDialog(
      context: context,
      title: existing != null ? pe.editSlotTitle : pe.addSlotTitle,
      subtitle: pe.weekdaysFull[weekday - 1],
      initialHour: initialHour,
      initialMinute: initialMinute,
      cancelText: pe.cancel,
      confirmText: pe.slotConfirmBtn,
    );

    if (picked == null || !mounted) return;
    final formattedTime =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (existing != null) {
        final idx = _slots.indexWhere((s) => s.id == existing.id);
        if (idx >= 0) {
          _slots[idx] = existing.copyWith(time: formattedTime);
        }
      } else {
        final amount = _resolvedDefaultDose;
        final slot = PlanScheduleSlot(
          id: generateUuid(),
          weekday: weekday,
          time: formattedTime,
          doseAmount: amount,
          route: _route,
          doseUnit: _doseUnit,
        );
        _slots.add(slot);
        _slotDoseCtrls[slot.id] = TextEditingController(
          text: formatDoseAmount(amount),
        );
      }
    });
  }

  Future<void> _openMobileDrugPicker({
    required BuildContext context,
    required ValenceAppController ctrl,
  }) async {
    final pe = ctrl.messages.planEditor;
    final loc = ctrl.locale.locale;
    unawaited(ctrl.preloadDeferredJournalData());

    final picked = await showVlDialog<DrugRecord>(
      context: context,
      title: pe.selectDrugDialogTitle,
      maxWidth: 460,
      builder: (ctx) => DrugPickerPanel(
        height: 400,
        selectedDrugId: _drugId,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        searchPlaceholder: pe.searchPlaceholder,
        emptyText: pe.emptyDrugs,
        onSelect: (d) => Navigator.of(ctx).pop(d),
      ),
    );

    if (picked != null && mounted) {
      _selectDrug(picked, loc);
    }
  }

  Future<void> _toggleReminder(
    BuildContext context,
    ValenceAppController ctrl,
    bool next,
  ) async {
    if (!next) {
      setState(() => _reminderEnabled = false);
      return;
    }
    final bridge = PlatformBridge.instance;
    if (bridge.supportsNotifications) {
      final state = await bridge.requestNotificationPermission();
      if (!mounted) return;
      if (state == NotificationPermissionState.denied) {
        ctrl.toast.show(
          ctrl.messages.settings.toasts.notifDenied,
          tone: VlToastTone.warning,
        );
      }
      if (bridge.needsAndroidKeepAliveNotice && context.mounted) {
        await showAndroidKeepAliveDialog(context, ctrl);
      }
    }
    if (mounted) {
      setState(() => _reminderEnabled = true);
    }
  }

  Future<void> _save(ValenceAppController ctrl) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _drugId.isEmpty || _slots.isEmpty) return;

    final sortedDays = _weekdays.toList()..sort();
    final validSlots =
        _slots
            .where((s) => _weekdays.contains(s.weekday) && _isValidSlot(s))
            .toList()
          ..sort((a, b) {
            final d = a.weekday.compareTo(b.weekday);
            if (d != 0) return d;
            return a.minutesFromMidnight.compareTo(b.minutesFromMidnight);
          });

    final primaryRoute =
        validSlots.isNotEmpty && (validSlots.first.route?.isNotEmpty == true)
        ? validSlots.first.route!
        : _route;
    final primaryUnit =
        validSlots.isNotEmpty && (validSlots.first.doseUnit?.isNotEmpty == true)
        ? validSlots.first.doseUnit!
        : _doseUnit;

    final nowIso = DateTime.now().toIso8601String();
    final saved = Plan(
      id: widget.initialPlan.id,
      name: name,
      description: _descCtrl.text.trim(),
      createdAt: widget.initialPlan.createdAt.isEmpty
          ? nowIso
          : widget.initialPlan.createdAt,
      updatedAt: nowIso,
      drugId: _drugId,
      drugName: _drugName,
      route: primaryRoute,
      doseUnit: primaryUnit,
      weekdays: sortedDays,
      slots: validSlots,
      reminderEnabled: _reminderEnabled,
    );

    await ctrl.engine.savePlan(saved);
    ctrl.toast.show(
      ctrl.messages.planEditor.savedToast(saved.name),
      tone: VlToastTone.success,
    );
    _finish(ctrl);
  }

  void _finish(ValenceAppController ctrl) {
    if (widget.onDone != null) {
      widget.onDone!();
    } else if (widget.inSheet) {
      ctrl.workbench.closeMobileSheet();
    } else {
      ctrl.workbench.closeTab('plan-editor');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return ListenableBuilder(
          listenable: Listenable.merge([
            ctrl.engine,
            ctrl.prefs,
            ctrl.locale,
            ctrl.workbench,
          ]),
          builder: (context, _) {
            final msg = ctrl.messages;
            final pe = msg.planEditor;
            final loc = ctrl.locale.locale;
            final isCompact =
                ctrl.workbench.isMobile ||
                widget.inSheet ||
                availW < _twoColumnMinWidth;

            final displayDrugName = _drugId.isNotEmpty
                ? resolveDisplayDrugName(
                    _drugId,
                    _drugName,
                    ctrl.engine.allDrugs,
                    loc,
                  )
                : '';

            final activeSlots = _slots.where(
              (s) => _weekdays.contains(s.weekday),
            );
            final canSave =
                _nameCtrl.text.trim().isNotEmpty &&
                _drugId.isNotEmpty &&
                activeSlots.isNotEmpty &&
                activeSlots.every(_isValidSlot);

            final infoAndDrugCard = _buildInfoAndDrugCard(
              context: context,
              ctrl: ctrl,
              pe: pe,
              loc: loc,
              isMobile: isCompact,
              displayDrugName: displayDrugName,
            );

            final scheduleCard = _buildWeeklyScheduleCard(
              context: context,
              ctrl: ctrl,
              pe: pe,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.inSheet) ...[
                  WorkspaceViewHeader(
                    title: widget.isEditingExisting
                        ? pe.editTitle
                        : pe.newTitle,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VlButton(
                          variant: VlButtonVariant.neutral,
                          shape: VlButtonShape.morph,
                          onPressed: () => _finish(ctrl),
                          child: Text(pe.cancel),
                        ),
                        const SizedBox(width: 8),
                        VlButton(
                          variant: VlButtonVariant.primary,
                          shape: VlButtonShape.morph,
                          disabled: !canSave,
                          onPressed: () => _save(ctrl),
                          child: Text(pe.saveBtn),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (isCompact) ...[
                  infoAndDrugCard,
                  const SizedBox(height: 12),
                  scheduleCard,
                  if (!canSave) ...[
                    const SizedBox(height: 8),
                    Text(
                      pe.needDrugAndSlotHint,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ],
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: infoAndDrugCard),
                      const SizedBox(width: 12),
                      Expanded(flex: 6, child: scheduleCard),
                    ],
                  ),
                if (widget.inSheet) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: VlButton(
                          variant: VlButtonVariant.neutral,
                          shape: VlButtonShape.morph,
                          onPressed: () => _finish(ctrl),
                          child: Text(pe.cancel),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: VlButton(
                          variant: VlButtonVariant.primary,
                          shape: VlButtonShape.morph,
                          disabled: !canSave,
                          onPressed: () => _save(ctrl),
                          child: Text(pe.saveBtn),
                        ),
                      ),
                    ],
                  ),
                  if (widget.isEditingExisting) ...[
                    const SizedBox(height: 8),
                    VlButton(
                      variant: VlButtonVariant.danger,
                      shape: VlButtonShape.morph,
                      block: true,
                      icon: 'trash',
                      onPressed: () async {
                        if (!_confirmDelete) {
                          setState(() => _confirmDelete = true);
                          return;
                        }
                        final pName = widget.initialPlan.name.isNotEmpty
                            ? widget.initialPlan.name
                            : msg.plans.unnamed;
                        await ctrl.engine.deletePlan(widget.initialPlan.id);
                        ctrl.toast.show(
                          msg.plans.deletedToast(pName),
                          tone: VlToastTone.info,
                        );
                        _finish(ctrl);
                      },
                      child: Text(
                        _confirmDelete
                            ? msg.doseEdit.confirmDelete
                            : msg.doseEdit.deleteBtn,
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildInfoAndDrugCard({
    required BuildContext context,
    required ValenceAppController ctrl,
    required PlanEditorMessages pe,
    required VlLocale loc,
    required bool isMobile,
    required String displayDrugName,
  }) {
    final t = context.vl;
    final scale = context.vlScale;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VlInput(
          controller: _nameCtrl,
          label: pe.nameLabel,
          placeholder: pe.namePlaceholder,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        VlInput(
          controller: _descCtrl,
          label: pe.descLabel,
          placeholder: pe.descPlaceholder,
        ),
        const SizedBox(height: 12),
        Text(
          pe.drugSectionTitle,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: scale.fontSm,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        if (isMobile)
          VlButton(
            variant: VlButtonVariant.outline,
            shape: VlButtonShape.morph,
            block: true,
            icon: 'flask',
            iconRight: 'chevron-right',
            onPressed: () =>
                _openMobileDrugPicker(context: context, ctrl: ctrl),
            child: Text(
              displayDrugName.isNotEmpty
                  ? displayDrugName
                  : pe.selectDrugPlaceholder,
            ),
          )
        else
          DrugPickerPanel(
            height: 340,
            selectedDrugId: _drugId,
            padding: const EdgeInsets.only(bottom: 8),
            searchPlaceholder: pe.searchPlaceholder,
            emptyText: pe.emptyDrugs,
            onSelect: (d) => _selectDrug(d, loc),
          ),
      ],
    );

    if (isMobile) {
      return content;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      color: t.bgSurface,
      child: content,
    );
  }

  Widget _buildWeeklyScheduleCard({
    required BuildContext context,
    required ValenceAppController ctrl,
    required PlanEditorMessages pe,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    const sunToSat = [7, 1, 2, 3, 4, 5, 6];
    final sortedDays = [
      for (final wd in sunToSat)
        if (_weekdays.contains(wd)) wd,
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
                () {
                  final selected = _weekdays.contains(wd);
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => _toggleWeekday(wd),
                      child: AnimatedContainer(
                        duration: VlMotion.morph,
                        curve: VlMotion.standard,
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? t.primary.base : t.bgElevated,
                          borderRadius: BorderRadius.circular(
                            selected ? 19 : 0,
                          ),
                          border: selected
                              ? null
                              : Border.all(color: t.dividerHairline),
                        ),
                        child: Text(
                          pe.weekdaysSunToSat[wd % 7],
                          style: TextStyle(
                            color: selected ? t.primary.ink : t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 18),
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
        else
          for (var i = 0; i < sortedDays.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _buildDayScheduleSection(
              context: context,
              ctrl: ctrl,
              pe: pe,
              weekday: sortedDays[i],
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
                    value: _reminderEnabled,
                    onChanged: (next) => _toggleReminder(context, ctrl, next),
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

  Widget _buildDayScheduleSection({
    required BuildContext context,
    required ValenceAppController ctrl,
    required PlanEditorMessages pe,
    required int weekday,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final daySlots = _slots.where((s) => s.weekday == weekday).toList()
      ..sort((a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight));
    final dotColor = _drugId.isNotEmpty
        ? ctrl.colors.getSubstanceFlutterColor(_drugId)
        : t.primary.base;
    final selectedDrug = _drugId.isNotEmpty
        ? ctrl.engine.getDrug(_drugId)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: VlTimelineDateRow(
                date: pe.weekdaysFull[weekday - 1],
                count: daySlots.length,
                isFirst: true,
                isLast: daySlots.isEmpty,
              ),
            ),
            const SizedBox(width: 8),
            VlButton(
              size: VlButtonSize.md,
              variant: VlButtonVariant.outline,
              shape: VlButtonShape.pill,
              icon: 'plus',
              onPressed: () => _openSlotDialog(
                context: context,
                ctrl: ctrl,
                weekday: weekday,
              ),
              child: Text(pe.addSlotBtn),
            ),
          ],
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
            _buildSlotTimelineRow(
              context: context,
              ctrl: ctrl,
              weekday: weekday,
              slot: daySlots[i],
              dotColor: dotColor,
              selectedDrug: selectedDrug,
              locale: loc,
              isLast: i == daySlots.length - 1,
            ),
      ],
    );
  }

  Widget _buildSlotTimelineRow({
    required BuildContext context,
    required ValenceAppController ctrl,
    required int weekday,
    required PlanScheduleSlot slot,
    required Color dotColor,
    required DrugRecord? selectedDrug,
    required VlLocale locale,
    required bool isLast,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final pe = ctrl.messages.planEditor;
    final doseCtrl = _doseCtrlForSlot(slot);
    final slotRoute =
        slot.route != null && slot.route!.isNotEmpty ? slot.route! : _route;
    final slotUnit = slot.doseUnit != null && slot.doseUnit!.isNotEmpty
        ? slot.doseUnit!
        : _unitForRoute(slotRoute, selectedDrug);
    final slotRouteOptions = _routeOptionsFor(
      selectedDrug: selectedDrug,
      currentRoute: slotRoute,
      locale: locale,
    );

    final timeTrigger = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openSlotDialog(
          context: context,
          ctrl: ctrl,
          weekday: weekday,
          existing: slot,
        ),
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
                final nextUnit = _unitForRoute(nextRoute, selectedDrug);
                setState(() {
                  final idx = _slots.indexWhere((s) => s.id == slot.id);
                  if (idx >= 0) {
                    _slots[idx] = _slots[idx].copyWith(
                      route: nextRoute,
                      doseUnit: nextUnit,
                    );
                  }
                  _route = nextRoute;
                  _doseUnit = nextUnit;
                });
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
                setState(() {
                  final idx = _slots.indexWhere((s) => s.id == slot.id);
                  if (idx >= 0) {
                    _slots[idx] = _slots[idx].copyWith(
                      doseAmount: parsed > 0 ? parsed : 0,
                    );
                  }
                  if (parsed > 0) {
                    _lastSlotDose = formatDoseAmount(parsed);
                  }
                });
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        VlIconButton(
          size: VlIconButtonSize.md,
          icon: 'clock',
          onPressed: () => _openSlotDialog(
            context: context,
            ctrl: ctrl,
            weekday: weekday,
            existing: slot,
          ),
        ),
        const SizedBox(width: 4),
        VlIconButton(
          size: VlIconButtonSize.md,
          tone: VlIconButtonTone.danger,
          icon: 'close',
          onPressed: () => setState(() => _removeSlotById(slot.id)),
        ),
      ],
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
                SizedBox(
                  width: 16,
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(width: 2, color: t.dividerStrong),
                      ),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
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
                ),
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
                  SizedBox(
                    width: 16,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(width: 2, color: t.dividerStrong),
                        ),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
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
                  ),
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
