import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';

class PlanEditorView extends StatefulWidget {
  const PlanEditorView({
    super.key,
    this.inSheet = false,
    required this.initialPlan,
    required this.isEditingExisting,
    required this.onDone,
  });

  final bool inSheet;
  final Plan initialPlan;
  final bool isEditingExisting;
  final VoidCallback onDone;

  @override
  State<PlanEditorView> createState() => _PlanEditorViewState();
}

class _PlanEditorViewState extends State<PlanEditorView> {
  late String _planId;
  late String _createdAt;
  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late List<PlanDose> _doses;
  late bool _reminderEnabled;
  late int _reminderHour;
  late int _reminderMinute;
  late TextEditingController _reminderDaysCtrl;

  String _drugSearch = '';
  DrugRecord? _selectedDrug;
  final TextEditingController _doseAmtCtrl = TextEditingController();
  String _doseRoute = 'oral';
  final TextEditingController _intervalCtrl = TextEditingController(text: '24');
  final TextEditingController _durationCtrl = TextEditingController(text: '7');

  @override
  void initState() {
    super.initState();
    _syncFromInitial();
  }

  @override
  void didUpdateWidget(covariant PlanEditorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPlan.id != widget.initialPlan.id) {
      _syncFromInitial();
    }
  }

  void _syncFromInitial() {
    final p = widget.initialPlan;
    _planId = p.id;
    _createdAt = p.createdAt;
    _nameCtrl = TextEditingController(text: p.name);
    _descCtrl = TextEditingController(text: p.description);
    _doses = [...p.doses];
    _reminderEnabled = p.reminder?.enabled ?? false;
    final parts = (p.reminder?.time ?? '09:00').split(':');
    _reminderHour = int.tryParse(parts.first) ?? 9;
    _reminderMinute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    _reminderDaysCtrl = TextEditingController(
      text: '${p.reminder?.intervalDays ?? 1}',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _reminderDaysCtrl.dispose();
    _doseAmtCtrl.dispose();
    _intervalCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final msg = ctrl.messages;
    final pe = msg.planEditor;
    final loc = ctrl.locale.locale;
    final allowJournal = ctrl.prefs.showJournalDrugs;

    final q = _drugSearch.trim().toLowerCase();
    final filteredDrugs = q.isEmpty
        ? ctrl.engine.allDrugs
              .where(
                (d) =>
                    d.source == DrugSource.hrt || d.source == DrugSource.custom,
              )
              .take(18)
              .toList()
        : ctrl.engine.allDrugs
              .where(
                (d) =>
                    (allowJournal || d.source != DrugSource.journal) &&
                    ctrl.engine.matchesDrugQuery(d, q),
              )
              .take(24)
              .toList();

    var activeUnit = 'mg';
    if (_selectedDrug != null) {
      activeUnit = _selectedDrug!.doseUnit;
      for (final r in _selectedDrug!.routes) {
        if (r.route == _doseRoute) {
          activeUnit = r.unit;
          break;
        }
      }
    }

    final amtVal = double.tryParse(_doseAmtCtrl.text.trim());
    final ivVal = double.tryParse(_intervalCtrl.text.trim());
    final durVal = double.tryParse(_durationCtrl.text.trim());
    final canAddItem =
        _selectedDrug != null &&
        amtVal != null &&
        amtVal > 0 &&
        ivVal != null &&
        ivVal > 0 &&
        durVal != null &&
        durVal > 0;

    final leftBox = _EditorBox(
      header: pe.infoHeader(_doses.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            controller: _nameCtrl,
            label: pe.nameLabel,
            placeholder: pe.namePlaceholder,
          ),
          const SizedBox(height: 10),
          VlInput(
            controller: _descCtrl,
            label: pe.descLabel,
            placeholder: pe.descPlaceholder,
          ),
          const SizedBox(height: 10),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VlIcon('bell', size: 13, color: t.secondary.text),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              pe.reminderTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    VlButton(
                      size: VlButtonSize.xs,
                      variant: _reminderEnabled
                          ? VlButtonVariant.secondary
                          : VlButtonVariant.neutral,
                      shape: VlButtonShape.pill,
                      onPressed: () =>
                          setState(() => _reminderEnabled = !_reminderEnabled),
                      child: Text(
                        _reminderEnabled ? pe.reminderOn : pe.reminderOff,
                      ),
                    ),
                  ],
                ),
                if (_reminderEnabled) ...[
                  const SizedBox(height: 10),
                  VlTimePicker(
                    hour: _reminderHour,
                    minute: _reminderMinute,
                    onChanged: (h, m) => setState(() {
                      _reminderHour = h;
                      _reminderMinute = m;
                    }),
                  ),
                  const SizedBox(height: 8),
                  VlInput(
                    controller: _reminderDaysCtrl,
                    label: pe.reminderIntervalLabel,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_doses.isEmpty)
            Text(
              pe.emptyDosesHint,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontSm,
                height: 1.5,
              ),
            )
          else
            for (var idx = 0; idx < _doses.length; idx++) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: t.bgActivity,
                  border: Border(
                    left: BorderSide(color: t.primary.base, width: 3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resolveDisplayDrugName(
                              _doses[idx].drugId,
                              _doses[idx].drugName,
                              ctrl.engine.allDrugs,
                              loc,
                            ),
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontMd,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            pe.doseSummary(
                              _doses[idx].doseAmount,
                              _doses[idx].doseUnit,
                              getLocalizedRouteLabel(_doses[idx].route, loc),
                              _doses[idx].intervalH,
                              _doses[idx].durationD,
                            ),
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                            ),
                          ),
                        ],
                      ),
                    ),
                    VlIconButton(
                      icon: 'trash',
                      size: VlIconButtonSize.xs,
                      tone: VlIconButtonTone.danger,
                      onPressed: () => setState(() => _doses.removeAt(idx)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
        ],
      ),
    );

    final rightBox = _EditorBox(
      header: pe.addDrugHeader,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            value: _drugSearch,
            shape: VlInputShape.pill,
            prefixIcon: 'search',
            clearable: true,
            placeholder: pe.searchPlaceholder,
            onChanged: (v) => setState(() => _drugSearch = v),
          ),
          const SizedBox(height: 8),
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: t.bgBase,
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
                : ListView(
                    children: [
                      for (final d in filteredDrugs)
                        GestureDetector(
                          onTap: () => setState(() {
                            _selectedDrug = d;
                            _doseRoute = d.routes.isNotEmpty
                                ? d.routes.first.route
                                : 'oral';
                          }),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(0, 7, 10, 7),
                            decoration: BoxDecoration(
                              color: _selectedDrug?.drugId == d.drugId
                                  ? t.secondary.soft
                                  : Colors.transparent,
                              border: Border(
                                bottom: BorderSide(color: t.dividerHairline),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 3,
                                  height: 18,
                                  color: _selectedDrug?.drugId == d.drugId
                                      ? t.secondary.base
                                      : Colors.transparent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    getDrugPrimaryName(d, loc),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textPrimary,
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
                        ),
                    ],
                  ),
          ),
          if (_selectedDrug != null) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: VlInput(
                    controller: _doseAmtCtrl,
                    label: pe.amountLabel(activeUnit),
                    placeholder: pe.amountPlaceholder,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VlSelect<String>(
                    label: pe.routeLabel,
                    value: _doseRoute,
                    options: [
                      for (final r in _selectedDrug!.routes)
                        VlSelectOption(
                          value: r.route,
                          label: getLocalizedRouteLabel(r.route, loc),
                        ),
                    ],
                    onChanged: (r) => setState(() => _doseRoute = r),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: VlInput(
                    controller: _intervalCtrl,
                    label: pe.intervalLabel,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VlInput(
                    controller: _durationCtrl,
                    label: pe.durationLabel,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            VlButton(
              variant: VlButtonVariant.secondary,
              shape: VlButtonShape.morph,
              block: true,
              icon: 'plus',
              disabled: !canAddItem,
              onPressed: () {
                final d = _selectedDrug!;
                setState(() {
                  _doses.add(
                    PlanDose(
                      drugId: d.drugId,
                      drugName: d.zhName ?? d.name,
                      doseAmount: amtVal!,
                      doseUnit: activeUnit,
                      route: _doseRoute,
                      intervalH: ivVal!,
                      durationD: durVal!,
                    ),
                  );
                  _doseAmtCtrl.text = '';
                  _selectedDrug = null;
                  _drugSearch = '';
                });
              },
              child: Text(pe.addBtn(getDrugPrimaryName(_selectedDrug!, loc))),
            ),
          ],
        ],
      ),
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
                  onPressed: widget.onDone,
                  child: Text(pe.cancel),
                ),
                const SizedBox(width: 8),
                VlButton(
                  size: VlButtonSize.sm,
                  variant: VlButtonVariant.primary,
                  icon: 'check',
                  onPressed: () => _handleSave(ctrl),
                  child: Text(pe.saveBtn),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 680) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [leftBox, const SizedBox(height: 12), rightBox],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: leftBox),
                const SizedBox(width: 12),
                Expanded(child: rightBox),
              ],
            );
          },
        ),
        if (widget.inSheet) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: VlButton(
                  variant: VlButtonVariant.neutral,
                  shape: VlButtonShape.morph,
                  onPressed: widget.onDone,
                  child: Text(pe.cancel),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 16,
                child: VlButton(
                  variant: VlButtonVariant.primary,
                  shape: VlButtonShape.morph,
                  icon: 'check',
                  onPressed: () => _handleSave(ctrl),
                  child: Text(pe.saveBtn),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _handleSave(ValenceAppController ctrl) async {
    final msg = ctrl.messages;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final name = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : msg.plans.unnamed;
    final timeStr =
        '${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}';
    final plan = Plan(
      id: _planId,
      name: name,
      description: _descCtrl.text.trim(),
      createdAt: _createdAt.isNotEmpty ? _createdAt : nowIso,
      updatedAt: nowIso,
      doses: [..._doses],
      reminder: PlanReminder(
        enabled: _reminderEnabled,
        time: timeStr,
        intervalDays: (int.tryParse(_reminderDaysCtrl.text.trim()) ?? 1).clamp(
          1,
          90,
        ),
      ),
    );
    await ctrl.engine.savePlan(plan);
    ctrl.toast.show(msg.planEditor.savedToast(name), tone: VlToastTone.success);
    widget.onDone();
  }
}

class _EditorBox extends StatelessWidget {
  const _EditorBox({required this.header, required this.child});

  final String header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: t.bgActivity,
            child: Text(
              header,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(12), child: child),
        ],
      ),
    );
  }
}
