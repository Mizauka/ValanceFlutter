import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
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
  String _route = 'oral';
  DoseExtras _extras = const DoseExtras();
  DateTime _dateTime = DateTime.now();
  bool _confirmDelete = false;

  @override
  void dispose() {
    _amtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages.doseEdit;
        final loc = ctrl.locale.locale;
        final doseId = ctrl.workbench.editingDoseId;
        final dose = ctrl.engine.doses
            .where((d) => d.doseId == doseId)
            .firstOrNull;
        if (dose == null) return const SizedBox.shrink();

        if (_syncedId != dose.doseId) {
          _syncedId = dose.doseId;
          _confirmDelete = false;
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

        final drug = ctrl.engine.getDrug(dose.drugId);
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

        return Padding(
          padding: widget.inSheet ? EdgeInsets.zero : const EdgeInsets.all(12),
          child: Container(
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border.all(color: t.dividerHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  color: t.bgActivity,
                  padding: const EdgeInsets.fromLTRB(0, 0, 12, 0),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 4, color: t.primary.base),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  resolveDisplayDrugName(
                                    dose.drugId,
                                    dose.drugName,
                                    ctrl.engine.allDrugs,
                                    loc,
                                  ),
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: scale.fontLg,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  dose.drugId,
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
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isPatchRemove) ...[
                            Expanded(
                              child: VlInput(
                                controller: _amtCtrl,
                                label: msg.amountLabel(activeUnit),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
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
                                _confirmDelete
                                    ? msg.confirmDelete
                                    : msg.deleteBtn,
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
                                final density =
                                    drug?.parameters['density_g_per_ml'] ?? 1.0;
                                final amt = isPatchRemove || rawAmt == null
                                    ? 0.0
                                    : rawAmt;
                                final amountMg = isPatchRemove
                                    ? 0.0
                                    : doseToMg(
                                        amt,
                                        activeUnit,
                                        densityGPerMl: density,
                                        weightKg: ctrl.engine.weight,
                                      );
                                await ctrl.engine.updateDose(
                                  DoseRecord(
                                    doseId: dose.doseId,
                                    drugId: dose.drugId,
                                    doseAmount: amountMg,
                                    timestamp: dateTimeToEpochHours(_dateTime),
                                    route: _route,
                                    inputUnit: activeUnit,
                                    extras: _extras,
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
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
