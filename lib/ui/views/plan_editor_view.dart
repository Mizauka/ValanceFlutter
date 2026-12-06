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
import 'plan/plan_editor_schedule_section.dart';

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
  late bool _syncAcrossDays;
  late List<PlanScheduleSlot> _templateSlots;
  late List<PlanScheduleSlot> _slots;
  late bool _reminderEnabled;
  bool _confirmDelete = false;

  String _lastSlotDose = '1';

  List<PlanScheduleSlot> get _activeSlotList =>
      _syncAcrossDays ? _templateSlots : _slots;

  static bool _allSelectedDaysIdentical(Plan p) {
    final days = p.weekdays.toSet().toList()..sort();
    if (days.length < 2) return false;
    List<String> sigFor(int wd) {
      final list = p.slotsForWeekday(wd);
      return [
        for (final s in list)
          '${s.time}|${s.doseAmount.toStringAsFixed(6)}|${p.routeForSlot(s)}|${p.doseUnitForSlot(s)}',
      ];
    }

    final base = sigFor(days.first);
    if (base.isEmpty) return false;
    for (var i = 1; i < days.length; i++) {
      final other = sigFor(days[i]);
      if (other.length != base.length) return false;
      for (var j = 0; j < base.length; j++) {
        if (other[j] != base[j]) return false;
      }
    }
    return true;
  }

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
    _reminderEnabled = p.reminderEnabled;

    if (!widget.isEditingExisting && p.slots.isEmpty) {
      _syncAcrossDays = true;
      _templateSlots = [];
      _slots = [];
    } else if (_allSelectedDaysIdentical(p)) {
      _syncAcrossDays = true;
      final seedDay = (_weekdays.toList()..sort()).first;
      _templateSlots = [
        for (final s in p.slotsForWeekday(seedDay))
          s.copyWith(id: generateUuid()),
      ];
      _slots = [];
    } else {
      _syncAcrossDays = false;
      _templateSlots = [];
      _slots = List<PlanScheduleSlot>.from(p.slots);
    }

    final initialActive = _activeSlotList;
    if (initialActive.isNotEmpty && initialActive.first.doseAmount > 0) {
      _lastSlotDose = formatDoseAmount(initialActive.first.doseAmount);
    }
    for (final slot in initialActive) {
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
    _activeSlotList.removeWhere((s) => s.id == id);
    _slotDoseCtrls.remove(id)?.dispose();
  }

  void _rebuildControllersForActiveSlots() {
    for (final c in _slotDoseCtrls.values) {
      c.dispose();
    }
    _slotDoseCtrls.clear();
    for (final slot in _activeSlotList) {
      _slotDoseCtrls[slot.id] = TextEditingController(
        text: formatDoseAmount(slot.doseAmount),
      );
    }
  }

  void _setSyncAcrossDays(bool next) {
    if (next == _syncAcrossDays) return;
    setState(() {
      final sortedDays = _weekdays.toList()..sort();
      if (next) {
        // Switching per-day -> daily synced: seed template from the first selected day with slots
        List<PlanScheduleSlot> seed = const [];
        for (final wd in sortedDays) {
          final dayList = _slots.where((s) => s.weekday == wd).toList()
            ..sort(
              (a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight),
            );
          if (dayList.isNotEmpty) {
            seed = dayList;
            break;
          }
        }
        _templateSlots = [
          for (final s in seed)
            s.copyWith(
              id: generateUuid(),
              weekday: sortedDays.isNotEmpty ? sortedDays.first : 1,
            ),
        ];
        _slots = [];
      } else {
        // Switching daily synced -> per-day custom: materialize template across every selected day
        final ordered = List<PlanScheduleSlot>.from(_templateSlots)
          ..sort(
            (a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight),
          );
        _slots = [
          for (final wd in sortedDays)
            for (final tpl in ordered)
              tpl.copyWith(id: generateUuid(), weekday: wd),
        ];
        _templateSlots = [];
      }
      _syncAcrossDays = next;
      _rebuildControllersForActiveSlots();
    });
  }

  void _copyDayToOthers(int sourceWeekday, ValenceAppController ctrl) {
    if (_syncAcrossDays) return;
    final sourceSlots = _slots.where((s) => s.weekday == sourceWeekday).toList()
      ..sort((a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight));
    final otherDays = _weekdays.where((wd) => wd != sourceWeekday).toList()
      ..sort();
    if (sourceSlots.isEmpty || otherDays.isEmpty) return;

    setState(() {
      final toRemove = _slots
          .where((s) => s.weekday != sourceWeekday && _weekdays.contains(s.weekday))
          .toList();
      for (final s in toRemove) {
        _slots.removeWhere((item) => item.id == s.id);
        _slotDoseCtrls.remove(s.id)?.dispose();
      }
      for (final wd in otherDays) {
        for (final src in sourceSlots) {
          final cloned = src.copyWith(id: generateUuid(), weekday: wd);
          _slots.add(cloned);
          _slotDoseCtrls[cloned.id] = TextEditingController(
            text: formatDoseAmount(cloned.doseAmount),
          );
        }
      }
    });
    ctrl.toast.show(
      ctrl.messages.workflow.planCopiedDayToast(otherDays.length),
      tone: VlToastTone.success,
    );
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
      final targetList = _activeSlotList;
      for (var i = 0; i < targetList.length; i++) {
        final s = targetList[i];
        final curRoute = s.route?.isNotEmpty == true ? s.route! : defaultRoute;
        final nextRoute = supportedRoutes.contains(curRoute)
            ? curRoute
            : defaultRoute;
        final nextUnit = _unitForRoute(nextRoute, drug);
        targetList[i] = s.copyWith(route: nextRoute, doseUnit: nextUnit);
      }
    });
  }

  void _toggleWeekday(int weekday) {
    setState(() {
      if (_weekdays.contains(weekday)) {
        _weekdays.remove(weekday);
        if (!_syncAcrossDays) {
          final removed = _slots.where((s) => s.weekday == weekday).toList();
          for (final s in removed) {
            _removeSlotById(s.id);
          }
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
    final wf = ctrl.messages.workflow;
    final initialParts = (existing?.time ?? '09:00').split(':');
    final initialHour =
        (initialParts.isNotEmpty ? int.tryParse(initialParts[0]) : null) ?? 9;
    final initialMinute =
        (initialParts.length > 1 ? int.tryParse(initialParts[1]) : null) ?? 0;

    final subtitle = (_syncAcrossDays && _weekdays.length > 1)
        ? wf.planDailyScheduleHeader
        : pe.weekdaysFull[weekday - 1];

    final picked = await showVlTimePickerDialog(
      context: context,
      title: existing != null ? pe.editSlotTitle : pe.addSlotTitle,
      subtitle: subtitle,
      initialHour: initialHour,
      initialMinute: initialMinute,
      cancelText: pe.cancel,
      confirmText: pe.slotConfirmBtn,
    );

    if (picked == null || !mounted) return;
    final formattedTime =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      final list = _activeSlotList;
      if (existing != null) {
        final idx = list.indexWhere((s) => s.id == existing.id);
        if (idx >= 0) {
          list[idx] = existing.copyWith(time: formattedTime);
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
        list.add(slot);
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
    if (name.isEmpty ||
        _drugId.isEmpty ||
        _weekdays.isEmpty ||
        _activeSlotList.isEmpty) {
      return;
    }

    final sortedDays = _weekdays.toList()..sort();
    final List<PlanScheduleSlot> validSlots;
    if (_syncAcrossDays) {
      final validTemplates = _templateSlots.where(_isValidSlot).toList()
        ..sort((a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight));
      validSlots = [
        for (final wd in sortedDays)
          for (final tpl in validTemplates)
            tpl.copyWith(id: generateUuid(), weekday: wd),
      ];
    } else {
      validSlots =
          _slots
              .where((s) => _weekdays.contains(s.weekday) && _isValidSlot(s))
              .toList()
            ..sort((a, b) {
              final d = a.weekday.compareTo(b.weekday);
              if (d != 0) return d;
              return a.minutesFromMidnight.compareTo(b.minutesFromMidnight);
            });
    }
    if (validSlots.isEmpty) return;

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

            final activeSlots = _syncAcrossDays
                ? _templateSlots
                : _slots.where((s) => _weekdays.contains(s.weekday));
            final canSave =
                _nameCtrl.text.trim().isNotEmpty &&
                _drugId.isNotEmpty &&
                _weekdays.isNotEmpty &&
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

            final scheduleCard = PlanEditorWeeklyScheduleCard(
              ctrl: ctrl,
              drugId: _drugId,
              defaultRoute: _route,
              weekdays: _weekdays,
              slots: _slots,
              syncAcrossDays: _syncAcrossDays,
              templateSlots: _templateSlots,
              reminderEnabled: _reminderEnabled,
              doseCtrlForSlot: _doseCtrlForSlot,
              unitForRoute: _unitForRoute,
              routeOptionsFor: _routeOptionsFor,
              onToggleWeekday: _toggleWeekday,
              onToggleSyncAcrossDays: _setSyncAcrossDays,
              onCopyDayToOthers: (wd) => _copyDayToOthers(wd, ctrl),
              onOpenSlotDialog: (weekday, {existing}) => _openSlotDialog(
                context: context,
                ctrl: ctrl,
                weekday: weekday,
                existing: existing,
              ),
              onChangeSlotRoute: (slot, nextRoute, nextUnit) {
                setState(() {
                  final list = _activeSlotList;
                  final idx = list.indexWhere((s) => s.id == slot.id);
                  if (idx >= 0) {
                    list[idx] = list[idx].copyWith(
                      route: nextRoute,
                      doseUnit: nextUnit,
                    );
                  }
                  _route = nextRoute;
                  _doseUnit = nextUnit;
                });
              },
              onChangeSlotDose: (slot, parsed) {
                setState(() {
                  final list = _activeSlotList;
                  final idx = list.indexWhere((s) => s.id == slot.id);
                  if (idx >= 0) {
                    list[idx] = list[idx].copyWith(
                      doseAmount: parsed > 0 ? parsed : 0,
                    );
                  }
                  if (parsed > 0) {
                    _lastSlotDose = formatDoseAmount(parsed);
                  }
                });
              },
              onRemoveSlot: (id) => setState(() => _removeSlotById(id)),
              onToggleReminder: (next) => _toggleReminder(context, ctrl, next),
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
                        await ctrl.deletePlanWithUndo(widget.initialPlan.id);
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
}
