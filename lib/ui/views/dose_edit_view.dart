import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../widgets/drug_picker_panel.dart';
import 'dose_form_widgets.dart';
import 'dose_route_extras_fields.dart';

class DoseEditView extends StatefulWidget {
  const DoseEditView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<DoseEditView> createState() => _DoseEditViewState();
}

class _DoseEditViewState extends State<DoseEditView> {
  String? _syncedId;
  final TextEditingController _amtCtrl = TextEditingController();
  String _drugId = '';
  String _route = 'oral';
  DoseExtras _extras = const DoseExtras();
  DateTime _dateTime = DateTime.now();
  bool _confirmDelete = false;

  @override
  void dispose() {
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _openSubstancePicker({
    required BuildContext context,
    required ValenceAppController ctrl,
  }) async {
    final msg = ctrl.messages;
    await showVlDialog<void>(
      context: context,
      title: msg.doseForm.selectSubstanceDialogTitle,
      maxWidth: 460,
      builder: (dlgCtx) => DrugPickerPanel(
        height: 400,
        selectedDrugId: _drugId,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        onSelect: (d) {
          setState(() {
            _drugId = d.drugId;
            if (d.routes.isNotEmpty &&
                !d.routes.any((r) => r.route == _route)) {
              _route = d.routes.first.route;
            }
            _extras = const DoseExtras();
          });
          Navigator.of(dlgCtx).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final fullMsg = ctrl.messages;
        final msg = fullMsg.doseEdit;
        final df = fullMsg.doseForm;
        final loc = ctrl.locale.locale;
        final doseId = ctrl.workbench.editingDoseId;
        final dose = ctrl.engine.doses
            .where((d) => d.doseId == doseId)
            .firstOrNull;
        if (dose == null) return const SizedBox.shrink();

        if (_syncedId != dose.doseId) {
          _syncedId = dose.doseId;
          _confirmDelete = false;
          _drugId = dose.drugId;
          _amtCtrl.text = double.parse(dose.displayAmount.toStringAsFixed(4))
              .toString();
          _route = dose.routeOfAdministration.isNotEmpty
              ? dose.routeOfAdministration
              : 'oral';
          _extras = dose.extras ?? const DoseExtras();
          _dateTime = DateTime.fromMillisecondsSinceEpoch(
            (dose.timestamp * 1000).round(),
          );
        }

        final activeDrugId = _drugId.isNotEmpty ? _drugId : dose.drugId;
        final drug = ctrl.engine.getDrug(activeDrugId);
        final routes = drug != null && drug.routes.isNotEmpty
            ? drug.routes
            : [RouteInfo(route: _route, unit: dose.displayUnit)];
        var activeUnit = dose.displayUnit;
        for (final r in routes) {
          if (r.route == _route) {
            activeUnit = r.unit;
            break;
          }
        }
        final isPatchRemove = _route.toLowerCase() == 'patchremove';
        final rawAmt = double.tryParse(_amtCtrl.text.trim());
        final rLow = _route.toLowerCase();
        final canSave =
            isPatchRemove ||
            (rawAmt != null && rawAmt > 0) ||
            ((rLow == 'patchapply' || rLow == 'pellet') &&
                (_extras.releaseRateUgDay ?? 0) > 0);
        final drugDisplayName = resolveDisplayDrugName(
          activeDrugId,
          drug?.name ?? dose.drugName,
          ctrl.engine.allDrugs,
          loc,
        );
        final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
        final tiers = (drug != null && isEffectJournalDrug(drug))
            ? getDosageTiers(drug, _route)
            : null;
        DoseSeverityEvaluation? liveEval;
        if (tiers != null && rawAmt != null && rawAmt > 0) {
          final weightKg = ctrl.engine.weight;
          final mg = doseToMg(
            rawAmt,
            activeUnit,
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
        final candMg = (!isPatchRemove && rawAmt != null && rawAmt > 0)
            ? doseToMg(
                rawAmt,
                activeUnit,
                densityGPerMl: density,
                weightKg: ctrl.engine.weight,
              )
            : 1.0;
        final alerts = drug != null
            ? evaluateCandidateDdiAlerts(
                ctrl: ctrl,
                candidateDrug: drug,
                candidateTimeH: dateTimeToEpochHours(_dateTime),
                candidateRoute: _route,
                candidateDoseMg: candMg,
                candidateExtras: _extras,
                excludeDoseId: dose.doseId,
              )
            : const <ActiveDdiWarning>[];

        final formBody = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            VlButton(
              variant: VlButtonVariant.outline,
              shape: VlButtonShape.morph,
              block: true,
              icon: 'flask',
              iconRight: 'chevron-right',
              onPressed: () =>
                  _openSubstancePicker(context: context, ctrl: ctrl),
              child: Text(drugDisplayName),
            ),
            const SizedBox(height: 12),
            if (tiers != null) ...[
              DosageTiersBox(tiers: tiers, liveEval: liveEval, msg: fullMsg),
              const SizedBox(height: 10),
            ],
            if (alerts.isNotEmpty) ...[
              DdiAlertsBlock(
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
                msg: fullMsg,
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isPatchRemove) ...[
                  Expanded(
                    child: VlInput(
                      controller: _amtCtrl,
                      label: msg.amountLabel(activeUnit),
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
                    label: msg.routeLabel,
                    value: _route,
                    options: [
                      for (final r in routes)
                        VlSelectOption(
                          value: r.route,
                          label: getLocalizedRouteLabel(r.route, loc),
                        ),
                    ],
                    onChanged: (r) => setState(() => _route = r),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DoseRouteExtrasFields(
              drug: drug,
              route: _route,
              unit: activeUnit,
              extras: _extras,
              onChanged: (ex) => setState(() => _extras = ex),
            ),
            const SizedBox(height: 10),
            VlDateTimePicker(
              label: msg.timeLabel,
              value: _dateTime,
              onChanged: (dt) => setState(() => _dateTime = dt),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 10,
                  child: VlButton(
                    variant: VlButtonVariant.danger,
                    shape: VlButtonShape.morph,
                    icon: 'trash',
                    onPressed: () async {
                      if (!_confirmDelete) {
                        setState(() => _confirmDelete = true);
                        return;
                      }
                      await ctrl.engine.removeDose(dose.doseId);
                      ctrl.workbench.clearEditingDose();
                      ctrl.toast.show(
                        msg.deletedToast,
                        tone: VlToastTone.info,
                      );
                      ctrl.workbench.closeMobileSheet();
                    },
                    child: Text(
                      _confirmDelete ? msg.confirmDelete : msg.deleteBtn,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 15,
                  child: VlButton(
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.morph,
                    icon: 'check',
                    disabled: !canSave,
                    onPressed: () async {
                      final amt = isPatchRemove || rawAmt == null ? 0.0 : rawAmt;
                      final amountMg = isPatchRemove
                          ? 0.0
                          : doseToMg(
                              amt,
                              activeUnit,
                              densityGPerMl: density,
                              weightKg: ctrl.engine.weight,
                            );
                      final saveAlerts = drug != null
                          ? evaluateCandidateDdiAlerts(
                              ctrl: ctrl,
                              candidateDrug: drug,
                              candidateTimeH: dateTimeToEpochHours(_dateTime),
                              candidateRoute: _route,
                              candidateDoseMg: amountMg,
                              candidateExtras: _extras,
                              excludeDoseId: dose.doseId,
                            )
                          : const <ActiveDdiWarning>[];
                      final proceed = await confirmHighRiskDdiIfNeeded(
                        context: context,
                        ctrl: ctrl,
                        alerts: saveAlerts,
                      );
                      if (!proceed || !mounted) return;

                      await ctrl.engine.updateDose(
                        DoseRecord(
                          doseId: dose.doseId,
                          drugId: activeDrugId,
                          doseAmount: amountMg,
                          timestamp: dateTimeToEpochHours(_dateTime),
                          route: _route,
                          inputUnit: activeUnit,
                          extras: _extras,
                          memberId: dose.memberId,
                        ),
                      );
                      ctrl.toast.show(
                        msg.updatedToast,
                        tone: VlToastTone.success,
                      );
                      ctrl.workbench.closeMobileSheet();
                    },
                    child: Text(msg.saveBtn),
                  ),
                ),
              ],
            ),
          ],
        );

        return Padding(
          padding: widget.inSheet ? EdgeInsets.zero : const EdgeInsets.all(12),
          child: formBody,
        );
      },
    );
  }
}
