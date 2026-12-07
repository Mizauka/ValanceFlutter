import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feeling_composer.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import 'dose_form_sections.dart';
import 'dose_route_extras_fields.dart';
import 'dose_form_widgets.dart';
import '../widgets/drug_picker_panel.dart';
import '../widgets/flat_ui.dart';
import '../widgets/plan_slot_picker_dialog.dart';

class DoseFormView extends StatefulWidget {
  const DoseFormView({
    super.key,
    this.inSheet = false,
    this.hidePlanPresets = false,
  });

  final bool inSheet;
  final bool hidePlanPresets;

  @override
  State<DoseFormView> createState() => _DoseFormViewState();
}

class _DoseFormViewState extends State<DoseFormView> {
  String _entryMode = 'dose';
  int _entryDirection = 1;

  DrugRecord? _selectedDrug;
  final TextEditingController _amountCtrl = TextEditingController();
  String _selectedRoute = 'oral';
  DoseExtras _doseExtras = const DoseExtras();
  DateTime _dateTime = DateTime.now();
  bool _saving = false;

  Plan? _activePlan;
  String? _activePlanSlotId;
  int _lastOpenNonce = -1;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _consumePresets(ValenceAppController ctrl) {
    final wb = ctrl.workbench;
    if (_lastOpenNonce != wb.addDoseOpenNonce) {
      _lastOpenNonce = wb.addDoseOpenNonce;
      _dateTime = DateTime.now();
    }
    final presetDrugId = wb.addDosePresetDrugId;
    final presetPlanId = wb.addDosePresetPlanId;
    if (presetDrugId != null) {
      final d = ctrl.engine.getDrug(presetDrugId);
      if (d != null) {
        _selectDrug(d);
      }
      wb.clearAddDosePresets();
    } else if (presetPlanId != null) {
      final p = ctrl.engine.plans
          .where((x) => x.id == presetPlanId)
          .firstOrNull;
      if (p != null) {
        _applyPlanSlot(
          ctrl,
          p,
          p.nearestSlotForTime(DateTime.now()),
          showToast: false,
        );
      }
      wb.clearAddDosePresets();
    }
  }

  void _selectDrug(DrugRecord drug) {
    _activePlan = null;
    _activePlanSlotId = null;
    _selectedDrug = drug;
    _amountCtrl.text = '';
    _selectedRoute = drug.routes.isNotEmpty ? drug.routes.first.route : 'oral';
    _doseExtras = const DoseExtras();
  }

  void _applyPlanSlot(
    ValenceAppController ctrl,
    Plan plan,
    PlanScheduleSlot? slot, {
    bool showToast = true,
  }) {
    if (!plan.isConfigured || slot == null) return;
    final matched = ctrl.engine.getDrug(plan.drugId);
    if (matched == null) return;

    _dateTime = DateTime.now();
    _activePlan = plan;
    _activePlanSlotId = slot.id;
    _selectedDrug = matched;
    final slotRoute = plan.routeForSlot(slot);
    _selectedRoute = slotRoute.isNotEmpty
        ? slotRoute
        : (matched.routes.isNotEmpty ? matched.routes.first.route : 'oral');
    _doseExtras = const DoseExtras();
    _amountCtrl.text = formatDoseAmount(slot.doseAmount);

    if (showToast) {
      final msg = ctrl.messages;
      final planName = plan.name.isNotEmpty ? plan.name : msg.plans.unnamed;
      ctrl.toast.show(
        msg.doseForm.autoMatchedSlotToast(
          planName,
          slot.time,
          slot.doseAmount,
          plan.doseUnitForSlot(slot),
        ),
        tone: VlToastTone.info,
      );
    }
  }

  Future<void> _onTapPlanPreset(ValenceAppController ctrl, Plan plan) async {
    if (!plan.isConfigured) return;
    final now = DateTime.now();
    final nearest = plan.nearestSlotForTime(now);
    if (nearest == null) return;

    // Auto-apply the nearest slot immediately so the form is ready.
    setState(
      () =>
          _applyPlanSlot(ctrl, plan, nearest, showToast: !plan.hasVaryingDoses),
    );

    // When different time slots have different doses, prompt the user to
    // confirm the auto-matched nearest slot or pick another slot.
    if (plan.hasVaryingDoses && mounted) {
      final picked = await showPlanSlotPickerDialog(
        context: context,
        ctrl: ctrl,
        plan: plan,
        referenceTime: now,
      );
      if (picked != null && mounted) {
        setState(() => _applyPlanSlot(ctrl, plan, picked, showToast: true));
      }
    }
  }

  static const double _twoColumnMinWidth = 660.0;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return ListenableBuilder(
          listenable: Listenable.merge([
            ctrl.engine,
            ctrl.prefs,
            ctrl.workbench,
            ctrl.locale,
          ]),
          builder: (context, _) {
            _consumePresets(ctrl);

            final msg = ctrl.messages;
            final df = msg.doseForm;
            final loc = ctrl.locale.locale;
            final isCompact =
                ctrl.workbench.isMobile ||
                widget.inSheet ||
                availW < _twoColumnMinWidth;

            final usablePlans = ctrl.engine.plans
                .where((p) => p.isConfigured)
                .toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.inSheet) ...[
                  WorkspaceViewHeader(
                    title: df.title,
                    badge: df.autoConvertBadge,
                  ),
                  const SizedBox(height: 12),
                  VlSegmentedControl<String>(
                    value: _entryMode,
                    surface: VlSegmentSurface.activity,
                    fullWidth: true,
                    options: [
                      VlSegmentOption(value: 'dose', label: df.dockTabDose),
                      VlSegmentOption(value: 'mood', label: df.dockTabMood),
                    ],
                    onChanged: (next) => setState(() {
                      _entryDirection = next == 'mood' ? 1 : -1;
                      _entryMode = next;
                    }),
                  ),
                  const SizedBox(height: 14),
                ],
                VlTransitionSwitcher(
                  activeKey: _entryMode,
                  direction: _entryDirection,
                  preset: VlTransitionPreset.slideFadeH,
                  child: (!widget.inSheet && _entryMode == 'mood')
                      ? const FeelingComposer(expanded: true)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!widget.hidePlanPresets &&
                                usablePlans.isNotEmpty) ...[
                              DoseFormPlanPresetsBar(
                                plans: usablePlans,
                                activePlanId: _activePlan?.id,
                                msg: msg,
                                onTapPlan: (p) => _onTapPlanPreset(ctrl, p),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (isCompact) ...[
                              VlButton(
                                variant: VlButtonVariant.outline,
                                shape: VlButtonShape.morph,
                                block: true,
                                icon: 'flask',
                                iconRight: 'chevron-right',
                                onPressed: () => _openMobileSubstancePicker(
                                  context: context,
                                  ctrl: ctrl,
                                ),
                                child: Text(
                                  _selectedDrug != null
                                      ? getDrugPrimaryName(_selectedDrug!, loc)
                                      : df.selectSubstancePlaceholder,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildFormColumn(context, ctrl, isCompact),
                            ] else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: DrugPickerPanel(
                                      height: 460,
                                      selectedDrugId: _selectedDrug?.drugId,
                                      onSelect: (d) =>
                                          setState(() => _selectDrug(d)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 6,
                                    child: _buildFormColumn(
                                      context,
                                      ctrl,
                                      isCompact,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildFormColumn(
    BuildContext context,
    ValenceAppController ctrl,
    bool isCompact,
  ) {
    final t = context.vl;
    final msg = ctrl.messages;
    final df = msg.doseForm;

    final recentDoses = [...ctrl.engine.doses]
      ..sort((a, b) => b.timeH.compareTo(a.timeH));
    final recentThree = recentDoses.take(3).toList();

    final body = _selectedDrug != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_activePlan != null && _activePlan!.hasVaryingDoses) ...[
                DoseFormActivePlanSlotBar(
                  ctrl: ctrl,
                  plan: _activePlan!,
                  activeSlotId: _activePlanSlotId,
                  onSelectSlot: (s) => setState(
                    () => _applyPlanSlot(ctrl, _activePlan!, s, showToast: false),
                  ),
                  onCancelPreset: () => setState(() {
                    _activePlan = null;
                    _activePlanSlotId = null;
                  }),
                ),
                if (isCompact) const SizedBox(height: 10),
              ],
              _buildSingleDrugForm(context, ctrl, isCompact),
            ],
          )
        : recentThree.isNotEmpty
        ? DoseFormRecentDosesSection(
            ctrl: ctrl,
            recent: recentThree,
            onPickDose: (drug, d) {
              setState(() {
                _selectDrug(drug);
                if (d.routeOfAdministration.isNotEmpty) {
                  _selectedRoute = d.routeOfAdministration;
                }
                _amountCtrl.text = formatDoseAmount(d.doseAmount);
              });
            },
          )
        : VlEmptyState(
            compact: true,
            shape: M3ShapeName.clover4,
            icon: 'flask',
            title: df.emptyTitle,
            description: df.emptyDesc,
          );

    if (isCompact) {
      return body;
    }
    return Container(color: t.bgSurface, child: body);
  }

  Widget _buildSingleDrugForm(
    BuildContext context,
    ValenceAppController ctrl,
    bool isMobile,
  ) {
    final msg = ctrl.messages;
    final df = msg.doseForm;
    final loc = ctrl.locale.locale;
    final drug = _selectedDrug!;

    final routes = drug.routes.isNotEmpty
        ? drug.routes
        : const [RouteInfo(route: 'oral', unit: 'mg')];
    var currentUnit = drug.doseUnit;
    for (final r in routes) {
      if (r.route == _selectedRoute) {
        currentUnit = r.unit;
        break;
      }
    }
    final isPatchRemove = _selectedRoute.toLowerCase() == 'patchremove';
    final rawAmt = double.tryParse(_amountCtrl.text.trim());
    final rLow = _selectedRoute.toLowerCase();
    final canSave =
        isPatchRemove ||
        (rawAmt != null && rawAmt > 0) ||
        ((rLow == 'patchapply' || rLow == 'pellet') &&
            (_doseExtras.releaseRateUgDay ?? 0) > 0);

    final tiers = isEffectJournalDrug(drug)
        ? getDosageTiers(drug, _selectedRoute)
        : null;
    DoseSeverityEvaluation? liveEval;
    if (tiers != null && rawAmt != null && rawAmt > 0) {
      final density = drug.parameters['density_g_per_ml'] ?? 1.0;
      final weightKg = ctrl.engine.weight;
      final mg = doseToMg(
        rawAmt,
        currentUnit,
        densityGPerMl: density,
        weightKg: weightKg,
      );
      final inTierUnit = mgToDoseUnit(
        mg,
        tiers.unit,
        densityGPerMl: density,
        weightKg: weightKg,
      );
      liveEval = evaluateDoseSeverity(inTierUnit, tiers);
    }

    // Evaluate DDI alerts against active in-effect doses using configured rules & duration.
    final density = drug.parameters['density_g_per_ml'] ?? 1.0;
    final candMg = (rawAmt != null && rawAmt > 0)
        ? doseToMg(
            rawAmt,
            currentUnit,
            densityGPerMl: density,
            weightKg: ctrl.engine.weight,
          )
        : 0.0;
    final alerts = evaluateCandidateDdiAlerts(
      ctrl: ctrl,
      candidateDrug: drug,
      candidateTimeH: dateTimeToEpochHours(_dateTime),
      candidateRoute: _selectedRoute,
      candidateDoseMg: candMg,
      candidateExtras: _doseExtras,
    );

    final formFields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tiers != null) ...[
          DosageTiersBox(tiers: tiers, liveEval: liveEval, msg: msg),
          const SizedBox(height: 10),
        ],
        if (alerts.isNotEmpty) ...[
          DdiAlertsBlock(
            alerts: alerts,
            localeName: loc.name,
            headerForAlert: (w) => df.ddiAlertWith(
              formatDdiParticipantsLabel(
                w,
                ctrl.engine.allDrugs,
                loc,
                excludeDrugId: drug.drugId,
              ),
            ),
            msg: msg,
          ),
          const SizedBox(height: 8),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isPatchRemove) ...[
              Expanded(
                child: VlInput(
                  controller: _amountCtrl,
                  label: df.amountLabel(currentUnit),
                  placeholder: df.amountPlaceholder,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: VlSelect<String>(
                label: df.routeLabel,
                value: _selectedRoute,
                options: [
                  for (final r in routes)
                    VlSelectOption(
                      value: r.route,
                      label:
                          '${getLocalizedRouteLabel(r.route, loc)} (${r.unit})',
                    ),
                ],
                onChanged: (r) => setState(() => _selectedRoute = r),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DoseRouteExtrasFields(
          drug: drug,
          route: _selectedRoute,
          unit: currentUnit,
          extras: _doseExtras,
          onChanged: (ex) => setState(() => _doseExtras = ex),
        ),
        const SizedBox(height: 10),
        VlDateTimePicker(
          label: df.doseTimeLabel,
          value: _dateTime,
          onChanged: (dt) => setState(() => _dateTime = dt),
        ),
        const SizedBox(height: 8),
        QuickTimeChips(
          df: df,
          onOffsetMinutes: (m) => setState(
            () => _dateTime = DateTime.now().subtract(Duration(minutes: m)),
          ),
        ),
        const SizedBox(height: 14),
        VlButton(
          variant: VlButtonVariant.primary,
          shape: VlButtonShape.morph,
          block: true,
          icon: 'check',
          disabled: !canSave || _saving,
          onPressed: () => _handleSaveSingle(
            ctrl: ctrl,
            drug: drug,
            currentUnit: currentUnit,
            isPatchRemove: isPatchRemove,
          ),
          child: Text(_saving ? df.savingBtn : df.saveAndViewBtn),
        ),
      ],
    );

    if (isMobile) {
      return formFields;
    }
    return Padding(padding: const EdgeInsets.all(12), child: formFields);
  }

  Future<void> _handleSaveSingle({
    required ValenceAppController ctrl,
    required DrugRecord drug,
    required String currentUnit,
    required bool isPatchRemove,
  }) async {
    final rawAmt = double.tryParse(_amountCtrl.text.trim());
    final amount = isPatchRemove || rawAmt == null ? 0.0 : rawAmt;
    final density = drug.parameters['density_g_per_ml'] ?? 1.0;
    final weightKg = ctrl.engine.weight;
    final amountMg = isPatchRemove
        ? 0.0
        : doseToMg(
            amount,
            currentUnit,
            densityGPerMl: density,
            weightKg: weightKg,
          );
    var extrasPayload = _doseExtras;
    if (_selectedRoute.toLowerCase() == 'patchapply' &&
        currentUnit.toLowerCase().contains('/d') &&
        amount > 0 &&
        (extrasPayload.releaseRateUgDay ?? 0) <= 0) {
      extrasPayload = extrasPayload.copyWith(releaseRateUgDay: amount);
    }

    final candidateAlerts = evaluateCandidateDdiAlerts(
      ctrl: ctrl,
      candidateDrug: drug,
      candidateTimeH: dateTimeToEpochHours(_dateTime),
      candidateRoute: _selectedRoute,
      candidateDoseMg: amountMg,
      candidateExtras: extrasPayload,
    );
    final proceed = await confirmHighRiskDdiIfNeeded(
      context: context,
      ctrl: ctrl,
      alerts: candidateAlerts,
    );
    if (!proceed || !mounted) return;

    setState(() => _saving = true);
    try {
      final df = ctrl.messages.doseForm;
      final loc = ctrl.locale.locale;

      await ctrl.engine.addDose(
        DoseRecord(
          doseId: generateUuid(),
          drugId: drug.drugId,
          doseAmount: amountMg,
          timestamp: dateTimeToEpochHours(_dateTime),
          route: _selectedRoute,
          inputUnit: currentUnit,
          extras: extrasPayload,
        ),
      );
      final name = getDrugPrimaryName(drug, loc);
      ctrl.toast.show(
        isPatchRemove
            ? df.recordedPatchRemove(name)
            : df.recordedDose(name, amount, currentUnit),
        tone: VlToastTone.success,
      );
      _amountCtrl.text = '';
      _doseExtras = const DoseExtras();
      _dateTime = DateTime.now();
      if (ctrl.workbench.isMobile) {
        ctrl.workbench.closeTab('add-dose');
      } else {
        ctrl.workbench.openCurveTab();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openMobileSubstancePicker({
    required BuildContext context,
    required ValenceAppController ctrl,
  }) async {
    final df = ctrl.messages.doseForm;
    unawaited(ctrl.preloadDeferredJournalData());

    await showVlDialog<void>(
      context: context,
      title: df.selectSubstanceDialogTitle,
      maxWidth: 460,
      builder: (dlgCtx) => DrugPickerPanel(
        height: 400,
        selectedDrugId: _selectedDrug?.drugId,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        onSelect: (d) {
          setState(() => _selectDrug(d));
          Navigator.of(dlgCtx).pop();
        },
      ),
    );
  }
}

