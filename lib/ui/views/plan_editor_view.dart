import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';
import '../widgets/android_keep_alive_dialog.dart';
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
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;

  late String _drugId;
  late String _drugName;
  late String _route;
  late String _doseUnit;
  late Set<int> _weekdays;
  late List<PlanScheduleSlot> _slots;
  late bool _reminderEnabled;

  String _search = '';
  String _activeSource = 'all';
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
    _weekdays = p.weekdays.isNotEmpty
        ? p.weekdays.toSet()
        : {1, 2, 3, 4, 5, 6, 7};
    _slots = List<PlanScheduleSlot>.from(p.slots);
    _reminderEnabled = p.reminderEnabled;
    if (_slots.isNotEmpty && _slots.first.doseAmount > 0) {
      _lastSlotDose = formatDoseAmount(_slots.first.doseAmount);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _selectDrug(DrugRecord drug, VlLocale locale) {
    final firstRoute = drug.routes.isNotEmpty ? drug.routes.first : null;
    setState(() {
      _drugId = drug.drugId;
      _drugName = getDrugPrimaryName(drug, locale);
      _route = firstRoute?.route ?? 'oral';
      _doseUnit = firstRoute?.unit ?? drug.doseUnit;
    });
  }

  void _selectRoute(String route, DrugRecord? drug) {
    var nextUnit = _doseUnit;
    if (drug != null) {
      for (final r in drug.routes) {
        if (r.route == route) {
          nextUnit = r.unit.isNotEmpty ? r.unit : drug.doseUnit;
          break;
        }
      }
    }
    setState(() {
      _route = route;
      _doseUnit = nextUnit;
    });
  }

  void _toggleWeekday(int weekday) {
    setState(() {
      if (_weekdays.contains(weekday)) {
        _weekdays.remove(weekday);
        _slots.removeWhere((s) => s.weekday == weekday);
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
    var pickedHour =
        (initialParts.isNotEmpty ? int.tryParse(initialParts[0]) : null) ?? 9;
    var pickedMinute =
        (initialParts.length > 1 ? int.tryParse(initialParts[1]) : null) ?? 0;
    final amountCtrl = TextEditingController(
      text: existing != null
          ? formatDoseAmount(existing.doseAmount)
          : _lastSlotDose,
    );

    final result = await showVlDialog<({String time, double amount})>(
      context: context,
      title: existing != null ? pe.editSlotTitle : pe.addSlotTitle,
      maxWidth: 400,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final t = ctx.vl;
          final scale = ctx.vlScale;
          final parsedAmt = double.tryParse(amountCtrl.text.trim()) ?? 0;
          final valid = parsedAmt > 0;
          final formattedTime =
              '${pickedHour.toString().padLeft(2, '0')}:${pickedMinute.toString().padLeft(2, '0')}';
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pe.weekdaysFull[weekday - 1],
                style: TextStyle(
                  color: t.primary.text,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                pe.slotTimeLabel,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              VlTimePicker(
                hour: pickedHour,
                minute: pickedMinute,
                onChanged: (h, m) => setDialogState(() {
                  pickedHour = h;
                  pickedMinute = m;
                }),
              ),
              const SizedBox(height: 10),
              VlInput(
                controller: amountCtrl,
                label: pe.amountLabel(_doseUnit),
                placeholder: pe.amountPlaceholder,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: VlButton(
                      variant: VlButtonVariant.neutral,
                      shape: VlButtonShape.morph,
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(pe.cancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: VlButton(
                      variant: VlButtonVariant.primary,
                      shape: VlButtonShape.morph,
                      disabled: !valid,
                      onPressed: () {
                        final amt = double.tryParse(amountCtrl.text.trim());
                        if (amt == null || amt <= 0) return;
                        Navigator.of(ctx)
                            .pop((time: formattedTime, amount: amt));
                      },
                      child: Text(pe.slotConfirmBtn),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    amountCtrl.dispose();

    if (result == null || !mounted) return;
    setState(() {
      _lastSlotDose = formatDoseAmount(result.amount);
      if (existing != null) {
        final idx = _slots.indexWhere((s) => s.id == existing.id);
        if (idx >= 0) {
          _slots[idx] = existing.copyWith(
            time: result.time,
            doseAmount: result.amount,
          );
        }
      } else {
        _slots.add(
          PlanScheduleSlot(
            id: generateUuid(),
            weekday: weekday,
            time: result.time,
            doseAmount: result.amount,
          ),
        );
      }
    });
  }

  Future<void> _openMobileDrugPicker({
    required BuildContext context,
    required ValenceAppController ctrl,
    required List<VlSegmentOption<String>> sourceOptions,
  }) async {
    final pe = ctrl.messages.planEditor;
    final loc = ctrl.locale.locale;
    final allowJournal = ctrl.prefs.showJournalDrugs;
    var query = '';
    var source = _activeSource;

    final picked = await showVlDialog<DrugRecord>(
      context: context,
      title: pe.selectDrugDialogTitle,
      maxWidth: 460,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final t = ctx.vl;
          final scale = ctx.vlScale;
          final q = query.trim().toLowerCase();
          final items = ctrl.engine.allDrugs.where((d) {
            if (!allowJournal && d.source == DrugSource.journal) return false;
            if (source != 'all' && d.source.name != source) return false;
            return ctrl.engine.matchesDrugQuery(d, q);
          }).toList();

          return SizedBox(
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VlInput(
                  value: query,
                  shape: VlInputShape.pill,
                  prefixIcon: 'search',
                  clearable: true,
                  placeholder: pe.searchPlaceholder,
                  onChanged: (v) => setModalState(() => query = v),
                ),
                const SizedBox(height: 8),
                VlSegmentedControl<String>(
                  value: source,
                  surface: VlSegmentSurface.activity,
                  fullWidth: true,
                  options: sourceOptions,
                  onChanged: (s) => setModalState(() => source = s),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Text(
                            pe.emptyDrugs,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontSm,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: items.length,
                          itemBuilder: (_, index) {
                            final d = items[index];
                            final active = _drugId == d.drugId;
                            return GestureDetector(
                              onTap: () => Navigator.of(ctx).pop(d),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? t.primary.soft
                                      : Colors.transparent,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: t.dividerHairline,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        getDrugPrimaryName(d, loc),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: active
                                              ? t.primary.text
                                              : t.textPrimary,
                                          fontSize: scale.fontSm,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      d.doseUnit,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: scale.fontXs,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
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
    final validSlots = _slots
        .where((s) => _weekdays.contains(s.weekday) && s.doseAmount > 0)
        .toList()
      ..sort((a, b) {
        final d = a.weekday.compareTo(b.weekday);
        if (d != 0) return d;
        return a.minutesFromMidnight.compareTo(b.minutesFromMidnight);
      });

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
      route: _route,
      doseUnit: _doseUnit,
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
        final isMobile = ctrl.workbench.isMobile || widget.inSheet;
        final allowJournal = ctrl.prefs.showJournalDrugs;
        if (!allowJournal && _activeSource == 'journal') {
          _activeSource = 'all';
        }

        final selectedDrug =
            _drugId.isNotEmpty ? ctrl.engine.getDrug(_drugId) : null;
        final displayDrugName = _drugId.isNotEmpty
            ? resolveDisplayDrugName(
                _drugId,
                _drugName,
                ctrl.engine.allDrugs,
                loc,
              )
            : '';

        final routeOptions = (selectedDrug?.routes.isNotEmpty == true)
            ? selectedDrug!.routes
                .map(
                  (r) => VlSelectOption(
                    value: r.route,
                    label: getLocalizedRouteLabel(r.route, loc),
                  ),
                )
                .toList()
            : [
                VlSelectOption(
                  value: _route,
                  label: getLocalizedRouteLabel(_route, loc),
                ),
              ];

        final sourceOptions = <VlSegmentOption<String>>[
          VlSegmentOption(value: 'all', label: msg.drugSources['all']!),
          VlSegmentOption(value: 'hrt', label: msg.drugSources['hrt']!),
          VlSegmentOption(value: 'custom', label: msg.drugSources['custom']!),
          if (allowJournal)
            VlSegmentOption(
              value: 'journal',
              label: msg.drugSources['journal']!,
            ),
        ];

        final canSave = _nameCtrl.text.trim().isNotEmpty &&
            _drugId.isNotEmpty &&
            _slots.isNotEmpty;

        final infoAndDrugCard = _buildInfoAndDrugCard(
          context: context,
          ctrl: ctrl,
          pe: pe,
          loc: loc,
          isMobile: isMobile,
          allowJournal: allowJournal,
          selectedDrug: selectedDrug,
          displayDrugName: displayDrugName,
          routeOptions: routeOptions,
          sourceOptions: sourceOptions,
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
                title: widget.isEditingExisting ? pe.editTitle : pe.newTitle,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VlButton(
                      size: VlButtonSize.sm,
                      variant: VlButtonVariant.neutral,
                      shape: VlButtonShape.morph,
                      onPressed: () => _finish(ctrl),
                      child: Text(pe.cancel),
                    ),
                    const SizedBox(width: 6),
                    VlButton(
                      size: VlButtonSize.sm,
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
            if (isMobile) ...[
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
            ],
          ],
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
    required bool allowJournal,
    required DrugRecord? selectedDrug,
    required String displayDrugName,
    required List<VlSelectOption<String>> routeOptions,
    required List<VlSegmentOption<String>> sourceOptions,
  }) {
    final t = context.vl;
    final scale = context.vlScale;

    final q = _search.trim().toLowerCase();
    final filteredDrugs = ctrl.engine.allDrugs.where((d) {
      if (!allowJournal && d.source == DrugSource.journal) return false;
      if (_activeSource != 'all' && d.source.name != _activeSource) return false;
      return ctrl.engine.matchesDrugQuery(d, q);
    }).toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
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
          // Single-drug selector
          Text(
            pe.drugSectionTitle,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (isMobile) ...[
            VlButton(
              variant: VlButtonVariant.outline,
              shape: VlButtonShape.morph,
              block: true,
              icon: 'flask',
              iconRight: 'chevron-right',
              onPressed: () => _openMobileDrugPicker(
                context: context,
                ctrl: ctrl,
                sourceOptions: sourceOptions,
              ),
              child: Text(
                displayDrugName.isNotEmpty
                    ? displayDrugName
                    : pe.selectDrugPlaceholder,
              ),
            ),
          ] else ...[
            if (displayDrugName.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: t.primary.soft,
                  border: Border(
                    left: BorderSide(color: t.primary.base, width: 3),
                  ),
                ),
                child: Row(
                  children: [
                    VlIcon('flask', size: 13, color: t.primary.text),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        displayDrugName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.primary.text,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      _doseUnit,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            VlInput(
              value: _search,
              shape: VlInputShape.pill,
              prefixIcon: 'search',
              clearable: true,
              placeholder: pe.searchPlaceholder,
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 8),
            VlSegmentedControl<String>(
              value: _activeSource,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: sourceOptions,
              onChanged: (s) => setState(() => _activeSource = s),
            ),
            const SizedBox(height: 8),
            Container(
              height: 170,
              decoration: BoxDecoration(
                color: t.bgActivity,
                border: Border.all(color: t.dividerHairline),
              ),
              child: filteredDrugs.isEmpty
                  ? Center(
                      child: Text(
                        pe.emptyDrugs,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: scale.fontSm,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredDrugs.length > 50
                          ? 50
                          : filteredDrugs.length,
                      itemBuilder: (_, index) {
                        final d = filteredDrugs[index];
                        final active = _drugId == d.drugId;
                        return GestureDetector(
                          onTap: () => _selectDrug(d, loc),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  active ? t.primary.soft : Colors.transparent,
                              border: Border(
                                bottom: BorderSide(color: t.dividerHairline),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    getDrugPrimaryName(d, loc),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: active
                                          ? t.primary.text
                                          : t.textPrimary,
                                      fontSize: scale.fontSm,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  d.doseUnit,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
          if (_drugId.isNotEmpty) ...[
            const SizedBox(height: 10),
            VlSelect<String>(
              label: pe.routeLabel,
              value: _route,
              options: routeOptions,
              onChanged: (r) => _selectRoute(r, selectedDrug),
            ),
          ],
          const SizedBox(height: 12),
          // Native reminder toggle
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.bgActivity,
              border: Border.all(color: t.dividerHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    VlIcon('bell', size: 13, color: t.primary.text),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pe.reminderTitle,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    VlSwitch(
                      value: _reminderEnabled,
                      onChanged: (next) => _toggleReminder(context, ctrl, next),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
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
      ),
    );
  }

  Widget _buildWeeklyScheduleCard({
    required BuildContext context,
    required ValenceAppController ctrl,
    required PlanEditorMessages pe,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final sortedDays = _weekdays.toList()..sort();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pe.weekdaysLabel,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var wd = 1; wd <= 7; wd++)
                GestureDetector(
                  onTap: () => _toggleWeekday(wd),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _weekdays.contains(wd)
                          ? t.primary.base
                          : t.bgActivity,
                      border: Border.all(
                        color: _weekdays.contains(wd)
                            ? t.primary.base
                            : t.dividerHairline,
                      ),
                    ),
                    child: Text(
                      pe.weekdaysShort[wd - 1],
                      style: TextStyle(
                        color: _weekdays.contains(wd)
                            ? t.primary.ink
                            : t.textPrimary,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (sortedDays.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                pe.noDaysSelectedHint,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontSm),
              ),
            )
          else
            for (final wd in sortedDays) ...[
              _buildDayScheduleSection(
                context: context,
                ctrl: ctrl,
                pe: pe,
                weekday: wd,
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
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
    final daySlots = _slots.where((s) => s.weekday == weekday).toList()
      ..sort((a, b) => a.minutesFromMidnight.compareTo(b.minutesFromMidnight));

    return Container(
      decoration: BoxDecoration(
        color: t.bgActivity,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            child: Row(
              children: [
                Text(
                  pe.weekdaysFull[weekday - 1],
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  color: t.primary.soft,
                  child: Text(
                    pe.slotCountBadge(daySlots.length),
                    style: TextStyle(
                      color: t.primary.text,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                VlButton(
                  size: VlButtonSize.sm,
                  variant: VlButtonVariant.secondary,
                  shape: VlButtonShape.morph,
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
          ),
          Divider(height: 1, thickness: 1, color: t.dividerHairline),
          if (daySlots.isEmpty)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                pe.dayEmptySlotsHint,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
              ),
            )
          else
            for (var i = 0; i < daySlots.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: i > 0
                      ? Border(top: BorderSide(color: t.dividerHairline))
                      : null,
                ),
                child: Row(
                  children: [
                    VlIcon('clock', size: 12, color: t.primary.text),
                    const SizedBox(width: 6),
                    Text(
                      daySlots[i].time,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${formatDoseAmount(daySlots[i].doseAmount)} $_doseUnit',
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    VlIconButton(
                      size: VlIconButtonSize.xs,
                      icon: 'edit',
                      onPressed: () => _openSlotDialog(
                        context: context,
                        ctrl: ctrl,
                        weekday: weekday,
                        existing: daySlots[i],
                      ),
                    ),
                    const SizedBox(width: 4),
                    VlIconButton(
                      size: VlIconButtonSize.xs,
                      tone: VlIconButtonTone.danger,
                      icon: 'x',
                      onPressed: () => setState(
                        () => _slots.removeWhere((s) => s.id == daySlots[i].id),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
