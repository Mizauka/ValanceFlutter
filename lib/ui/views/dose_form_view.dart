import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import 'dose_route_extras_fields.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import '../widgets/plan_slot_picker_dialog.dart';

class DoseFormView extends StatefulWidget {
  const DoseFormView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<DoseFormView> createState() => _DoseFormViewState();
}

class _DoseFormViewState extends State<DoseFormView> {
  String _search = '';
  String _activeSource = 'all';
  int _displayedCount = 60;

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
        _applyPlanSlot(ctrl, p, p.nearestSlotForTime(DateTime.now()),
            showToast: false);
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
    _selectedRoute = plan.route.isNotEmpty
        ? plan.route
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
          plan.doseUnit,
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
    setState(() => _applyPlanSlot(ctrl, plan, nearest, showToast: !plan.hasVaryingDoses));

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

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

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
        final isMobile = ctrl.workbench.isMobile;
        final allowJournal = ctrl.prefs.showJournalDrugs;
        if (!allowJournal && _activeSource == 'journal') {
          _activeSource = 'all';
        }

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

        final q = _search.trim().toLowerCase();
        final filtered = ctrl.engine.allDrugs.where((d) {
          if (!allowJournal && d.source == DrugSource.journal) return false;
          if (_activeSource != 'all' && d.source.name != _activeSource) {
            return false;
          }
          return ctrl.engine.matchesDrugQuery(d, q);
        }).toList();
        final displayDrugs = filtered.length > _displayedCount
            ? filtered.sublist(0, _displayedCount)
            : filtered;
        final hasMore = _displayedCount < filtered.length;

        final usablePlans = ctrl.engine.plans
            .where((p) => p.isConfigured)
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: df.title, badge: df.autoConvertBadge),
              const SizedBox(height: 14),
            ],
            if (usablePlans.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VlIcon('calendar', size: 12, color: t.primary.text),
                            const SizedBox(width: 5),
                            Text(
                              df.applyPlanTitle,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Flexible(
                          child: Text(
                            df.applyPlanTip,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in usablePlans)
                          GestureDetector(
                            onTap: () => _onTapPlanPreset(ctrl, p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _activePlan?.id == p.id
                                    ? t.primary.base
                                    : t.bgChip,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    p.name.isNotEmpty
                                        ? p.name
                                        : msg.plans.unnamed,
                                    style: TextStyle(
                                      color: _activePlan?.id == p.id
                                          ? t.primary.ink
                                          : t.textPrimary,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    msg.planEditor.slotCountBadge(
                                      p.slots.length,
                                    ),
                                    style: TextStyle(
                                      color: _activePlan?.id == p.id
                                          ? t.primary.ink.withValues(
                                              alpha: 0.85,
                                            )
                                          : t.textMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (isMobile) ...[
              VlButton(
                variant: VlButtonVariant.outline,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'flask',
                iconRight: 'chevron-right',
                onPressed: () => _openMobileSubstancePicker(
                  context: context,
                  ctrl: ctrl,
                  sourceOptions: sourceOptions,
                ),
                child: Text(
                  _selectedDrug != null
                      ? getDrugPrimaryName(_selectedDrug!, loc)
                      : df.selectSubstancePlaceholder,
                ),
              ),
              const SizedBox(height: 12),
              _buildFormColumn(context, ctrl),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      height: 460,
                      decoration: BoxDecoration(
                        color: t.bgSurface,
                        border: Border.all(color: t.dividerHairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                VlInput(
                                  value: _search,
                                  shape: VlInputShape.pill,
                                  prefixIcon: 'search',
                                  clearable: true,
                                  placeholder: df.searchPlaceholder,
                                  onChanged: (v) => setState(() {
                                    _search = v;
                                    _displayedCount = 60;
                                  }),
                                ),
                                const SizedBox(height: 8),
                                VlSegmentedControl<String>(
                                  value: _activeSource,
                                  surface: VlSegmentSurface.activity,
                                  fullWidth: true,
                                  options: sourceOptions,
                                  onChanged: (s) =>
                                      setState(() => _activeSource = s),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: t.dividerHairline,
                          ),
                          Expanded(
                            child: ListView(
                              children: [
                                for (final d in displayDrugs)
                                  _DrugPickRow(
                                    drug: d,
                                    loc: loc,
                                    active: _selectedDrug?.drugId == d.drugId,
                                    onTap: () => setState(() => _selectDrug(d)),
                                  ),
                                if (hasMore)
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: VlButton(
                                      variant: VlButtonVariant.secondary,
                                      shape: VlButtonShape.morph,
                                      block: true,
                                      onPressed: () =>
                                          setState(() => _displayedCount += 60),
                                      child: Text(
                                        df.loadMore(
                                          filtered.length - _displayedCount,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(flex: 6, child: _buildFormColumn(context, ctrl)),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildFormColumn(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    final msg = ctrl.messages;
    final df = msg.doseForm;
    final isMobile = ctrl.workbench.isMobile;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: _selectedDrug != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_activePlan != null && _activePlan!.hasVaryingDoses)
                  _buildActivePlanSlotBar(context, ctrl, _activePlan!),
                _buildSingleDrugForm(context, ctrl, isMobile),
              ],
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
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
                  const SizedBox(height: 10),
                  Text(
                    df.emptyTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    df.emptyDesc,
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
    );
  }

  Widget _buildSingleDrugForm(
    BuildContext context,
    ValenceAppController ctrl,
    bool isMobile,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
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
        : 1.0;
    final alerts = evaluateCandidateInteractions(
      candidateDrug: drug,
      candidateTimeH: dateTimeToEpochHours(_dateTime),
      candidateRoute: _selectedRoute,
      candidateDoseMg: candMg,
      candidateExtras: _doseExtras,
      existingDoses: [
        for (final d in ctrl.engine.doses)
          DoseRecord(
            doseId: d.doseId,
            drugId: d.drugId,
            doseAmount: d.doseAmount,
            timestamp: d.timeH,
            route: d.routeOfAdministration,
            inputUnit: d.displayUnit,
            extras: d.extras,
          ),
      ],
      getDrug: ctrl.engine.getDrug,
      config: ctrl.engine.ddiConfig,
    );

    final primary = getDrugPrimaryName(drug, loc);
    final secondary = getDrugSecondaryName(drug, loc);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: t.bgActivity,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: primary,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontLg,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (secondary.isNotEmpty)
                            TextSpan(
                              text: ' · $secondary',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      drug.groupId.isNotEmpty
                          ? df.groupPrefix(drug.groupId)
                          : drug.drugId,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ],
                ),
              ),
              VlButton(
                size: VlButtonSize.sm,
                variant: VlButtonVariant.neutral,
                onPressed: () {
                  if (isMobile) {
                    final srcOpts = <VlSegmentOption<String>>[
                      VlSegmentOption(
                        value: 'all',
                        label: msg.drugSources['all']!,
                      ),
                      VlSegmentOption(
                        value: 'hrt',
                        label: msg.drugSources['hrt']!,
                      ),
                      VlSegmentOption(
                        value: 'custom',
                        label: msg.drugSources['custom']!,
                      ),
                      if (ctrl.prefs.showJournalDrugs)
                        VlSegmentOption(
                          value: 'journal',
                          label: msg.drugSources['journal']!,
                        ),
                    ];
                    _openMobileSubstancePicker(
                      context: context,
                      ctrl: ctrl,
                      sourceOptions: srcOpts,
                    );
                  } else {
                    setState(() => _selectedDrug = null);
                  }
                },
                child: Text(df.changeDrugBtn),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tiers != null) ...[
                _DosageTiersBox(tiers: tiers, liveEval: liveEval, msg: msg),
                const SizedBox(height: 10),
              ],
              if (alerts.isNotEmpty) ...[
                _DdiAlertsBlock(
                  alerts: alerts,
                  localeName: loc.name,
                  headerForAlert: (w) => df.ddiAlertWith(
                    resolveDisplayDrugName(
                      w.drugBId,
                      w.drugBName,
                      ctrl.engine.allDrugs,
                      loc,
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
              _QuickTimeChips(
                df: df,
                onOffsetMinutes: (m) => setState(
                  () =>
                      _dateTime = DateTime.now().subtract(Duration(minutes: m)),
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
          ),
        ),
      ],
    );
  }

  Widget _buildActivePlanSlotBar(
    BuildContext context,
    ValenceAppController ctrl,
    Plan plan,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
    final now = DateTime.now();
    final todaySlots = plan.slotsForWeekday(now.weekday);
    final slots = todaySlots.isNotEmpty ? todaySlots : plan.slots;
    final nearest = plan.nearestSlotForTime(now);
    final df = ctrl.messages.doseForm;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgActivity,
        border: Border(bottom: BorderSide(color: t.dividerHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              VlIcon('clock', size: 12, color: t.primary.text),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  df.selectSlotDialogTitle,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() {
                  _activePlan = null;
                  _activePlanSlotId = null;
                }),
                child: Text(
                  df.cancelPreset,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in slots)
                GestureDetector(
                  onTap: () => setState(
                    () => _applyPlanSlot(ctrl, plan, s, showToast: false),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _activePlanSlotId == s.id
                          ? t.primary.base
                          : t.bgSurface,
                      border: Border.all(
                        color: _activePlanSlotId == s.id
                            ? t.primary.base
                            : t.dividerHairline,
                      ),
                    ),
                    child: Text(
                      '${s.time} · ${formatDoseAmount(s.doseAmount)}${plan.doseUnit}${nearest?.id == s.id ? ' (${df.nearestSlotBadge})' : ''}',
                      style: TextStyle(
                        color: _activePlanSlotId == s.id
                            ? t.primary.ink
                            : t.textPrimary,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmHighRiskDdiIfNeeded(
    BuildContext context,
    ValenceAppController ctrl,
    List<ActiveDdiWarning> alerts,
  ) async {
    final highRisk = alerts.where((a) => isHighRiskDdi(a.severity)).toList();
    if (highRisk.isEmpty) return true;
    final msg = ctrl.messages;
    final df = msg.doseForm;
    final loc = ctrl.locale.locale;
    final confirmed = await showVlDialog<bool>(
      context: context,
      title: df.highRiskDialogTitle,
      description: df.highRiskDialogDesc,
      tone: VlDialogTone.danger,
      maxWidth: 480,
      builder: (dlgCtx) => SingleChildScrollView(
        child: _DdiAlertsBlock(
          alerts: highRisk,
          localeName: loc.name,
          headerForAlert: (w) =>
              '${resolveDisplayDrugName(w.drugAId, w.drugAName, ctrl.engine.allDrugs, loc)} + ${resolveDisplayDrugName(w.drugBId, w.drugBName, ctrl.engine.allDrugs, loc)}',
          msg: msg,
        ),
      ),
      footerBuilder: (dlgCtx) => Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            shape: VlButtonShape.morph,
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(df.highRiskCancelBtn),
          ),
          VlButton(
            variant: VlButtonVariant.danger,
            shape: VlButtonShape.morph,
            icon: 'warning',
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(df.highRiskConfirmBtn),
          ),
        ],
      ),
    );
    return confirmed == true;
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

    final candidateAlerts = evaluateCandidateInteractions(
      candidateDrug: drug,
      candidateTimeH: dateTimeToEpochHours(_dateTime),
      candidateRoute: _selectedRoute,
      candidateDoseMg: amountMg > 0 ? amountMg : 1.0,
      candidateExtras: extrasPayload,
      existingDoses: [
        for (final d in ctrl.engine.doses)
          DoseRecord(
            doseId: d.doseId,
            drugId: d.drugId,
            doseAmount: d.doseAmount,
            timestamp: d.timeH,
            route: d.routeOfAdministration,
            inputUnit: d.displayUnit,
            extras: d.extras,
          ),
      ],
      getDrug: ctrl.engine.getDrug,
      config: ctrl.engine.ddiConfig,
    );
    final proceed = await _confirmHighRiskDdiIfNeeded(
      context,
      ctrl,
      candidateAlerts,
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
    required List<VlSegmentOption<String>> sourceOptions,
  }) async {
    final msg = ctrl.messages;
    final df = msg.doseForm;
    final loc = ctrl.locale.locale;

    await showVlDialog<void>(
      context: context,
      title: df.selectSubstanceDialogTitle,
      maxWidth: 460,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setS) {
          final t = dlgCtx.vl;
          final allowJournal = ctrl.prefs.showJournalDrugs;
          final q = _search.trim().toLowerCase();
          final filtered = ctrl.engine.allDrugs.where((d) {
            if (!allowJournal && d.source == DrugSource.journal) return false;
            if (_activeSource != 'all' && d.source.name != _activeSource) {
              return false;
            }
            return ctrl.engine.matchesDrugQuery(d, q);
          }).toList();
          final vis = filtered.length > _displayedCount
              ? filtered.sublist(0, _displayedCount)
              : filtered;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                value: _search,
                shape: VlInputShape.pill,
                prefixIcon: 'search',
                clearable: true,
                placeholder: df.searchPlaceholder,
                onChanged: (v) {
                  setState(() {
                    _search = v;
                    _displayedCount = 60;
                  });
                  setS(() {});
                },
              ),
              const SizedBox(height: 8),
              VlSegmentedControl<String>(
                value: _activeSource,
                surface: VlSegmentSurface.activity,
                fullWidth: true,
                options: sourceOptions,
                onChanged: (src) {
                  setState(() => _activeSource = src);
                  setS(() {});
                },
              ),
              const SizedBox(height: 8),
              Container(
                height: 310,
                decoration: BoxDecoration(
                  color: t.bgBase,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: ListView(
                  children: [
                    for (final d in vis)
                      _DrugPickRow(
                        drug: d,
                        loc: loc,
                        active: _selectedDrug?.drugId == d.drugId,
                        onTap: () {
                          setState(() => _selectDrug(d));
                          Navigator.of(dlgCtx).pop();
                        },
                      ),
                    if (_displayedCount < filtered.length)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: VlButton(
                          variant: VlButtonVariant.secondary,
                          shape: VlButtonShape.morph,
                          block: true,
                          onPressed: () {
                            setState(() => _displayedCount += 60);
                            setS(() {});
                          },
                          child: Text(
                            df.loadMore(filtered.length - _displayedCount),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DrugPickRow extends StatelessWidget {
  const _DrugPickRow({
    required this.drug,
    required this.loc,
    required this.active,
    required this.onTap,
  });

  final DrugRecord drug;
  final VlLocale loc;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final primary = getDrugPrimaryName(drug, loc);
    final secondary = getDrugSecondaryName(drug, loc);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(0, 8, 10, 8),
        decoration: BoxDecoration(
          color: active ? t.primary.soft : Colors.transparent,
          border: Border(bottom: BorderSide(color: t.dividerHairline)),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 22,
              color: active ? t.primary.base : Colors.transparent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: primary,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (secondary.isNotEmpty)
                      TextSpan(
                        text: ' · $secondary',
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: scale.fontXs,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (drug.groupId.isNotEmpty ||
                (drug.category ?? '').isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: t.bgChip,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  drug.groupId.isNotEmpty ? drug.groupId : drug.category!,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Text(
              drug.doseUnit,
              style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
            ),
          ],
        ),
      ),
    );
  }
}

class _DosageTiersBox extends StatelessWidget {
  const _DosageTiersBox({
    required this.tiers,
    this.liveEval,
    required this.msg,
  });

  final DosageTiers tiers;
  final DoseSeverityEvaluation? liveEval;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    String tierLabel(DoseSeverityTier tier) => switch (tier) {
      DoseSeverityTier.light => msg.curve.tierLight,
      DoseSeverityTier.common => msg.curve.tierCommon,
      DoseSeverityTier.strong => msg.curve.tierStrong,
      DoseSeverityTier.danger => msg.curve.tierDanger,
    };

    return Container(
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
              Text(
                msg.doseForm.dosageTiersTitle,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (liveEval != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: hexToColor(liveEval!.color).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < math.min(12, liveEval!.dots); i++)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            color: hexToColor(liveEval!.color),
                            shape: BoxShape.circle,
                          ),
                        ),
                      Text(
                        liveEval!.dangerRatio >= 1.5
                            ? '${tierLabel(liveEval!.tier)} ${liveEval!.dangerRatio.toStringAsFixed(1)}×'
                            : tierLabel(liveEval!.tier),
                        style: TextStyle(
                          color: hexToColor(liveEval!.color),
                          fontSize: scale.fontXs,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierLight,
                  range: '< ${formatDoseAmount(tiers.common)}',
                  accent: const Color(0xFF16A34A),
                  active: liveEval?.tier == DoseSeverityTier.light,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierCommon,
                  range:
                      '${formatDoseAmount(tiers.common)}–${formatDoseAmount(tiers.strong)}',
                  accent: const Color(0xFF0284C7),
                  active: liveEval?.tier == DoseSeverityTier.common,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierStrong,
                  range:
                      '${formatDoseAmount(tiers.strong)}–${formatDoseAmount(tiers.danger)}',
                  accent: const Color(0xFFD97706),
                  active: liveEval?.tier == DoseSeverityTier.strong,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierDanger,
                  range: '≥ ${formatDoseAmount(tiers.danger)} ${tiers.unit}',
                  accent: const Color(0xFFDC2626),
                  active: liveEval?.tier == DoseSeverityTier.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TierCell extends StatelessWidget {
  const _TierCell({
    required this.name,
    required this.range,
    required this.accent,
    required this.active,
  });

  final String name;
  final String range;
  final Color accent;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: active ? accent.withValues(alpha: 0.14) : t.bgSurface,
        border: Border(top: BorderSide(color: accent, width: 2.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            range,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickTimeChips extends StatelessWidget {
  const _QuickTimeChips({required this.df, required this.onOffsetMinutes});

  final DoseFormMessages df;
  final ValueChanged<int> onOffsetMinutes;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    Widget chip(String label, int mins) => GestureDetector(
      onTap: () => onOffsetMinutes(mins),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: t.bgChip,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontXs,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        chip(df.quickNow, 0),
        chip(df.quick30m, 30),
        chip(df.quick1h, 60),
        chip(df.quick12h, 720),
      ],
    );
  }
}

class _DdiAlertsBlock extends StatelessWidget {
  const _DdiAlertsBlock({
    required this.alerts,
    required this.localeName,
    required this.headerForAlert,
    required this.msg,
  });

  final List<ActiveDdiWarning> alerts;
  final String localeName;
  final String Function(ActiveDdiWarning w) headerForAlert;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hasHighRisk = alerts.any((a) => isHighRiskDdi(a.severity));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < alerts.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: ddiSeverityColor(alerts[i].severity)
                  .withValues(alpha: 0.08),
              border: Border(
                left: BorderSide(
                  color: ddiSeverityColor(alerts[i].severity),
                  width: 3,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    VlIcon(
                      'warning',
                      size: 13,
                      color: ddiSeverityColor(alerts[i].severity),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        headerForAlert(alerts[i]),
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: ddiSeverityColor(alerts[i].severity)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        ddiSeverityLabel(alerts[i].severity, msg),
                        style: TextStyle(
                          color: ddiSeverityColor(alerts[i].severity),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  alerts[i].summaryForCode(localeName),
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontXs,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (hasHighRisk) ...[
          const SizedBox(height: 6),
          const HighRiskMedicalPromptBar(compact: true),
        ],
      ],
    );
  }
}
