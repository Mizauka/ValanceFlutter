import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../state/app_scope.dart';

class DoseRouteExtrasFields extends StatefulWidget {
  const DoseRouteExtrasFields({
    super.key,
    required this.drug,
    required this.route,
    required this.unit,
    required this.extras,
    required this.onChanged,
  });

  final DrugRecord? drug;
  final String route;
  final String unit;
  final DoseExtras extras;
  final ValueChanged<DoseExtras> onChanged;

  @override
  State<DoseRouteExtrasFields> createState() => _DoseRouteExtrasFieldsState();
}

class _DoseRouteExtrasFieldsState extends State<DoseRouteExtrasFields> {
  late TextEditingController _holdCtrl;
  late TextEditingController _rateCtrl;
  late TextEditingController _wearCtrl;

  @override
  void initState() {
    super.initState();
    _holdCtrl = TextEditingController(
      text: widget.extras.sublingualHoldMin?.toString() ?? '',
    );
    _rateCtrl = TextEditingController(
      text: widget.extras.releaseRateUgDay?.toString() ?? '',
    );
    _wearCtrl = TextEditingController(
      text: widget.extras.patchWearH?.toString() ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant DoseRouteExtrasFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.extras.sublingualHoldMin != widget.extras.sublingualHoldMin) {
      final t = widget.extras.sublingualHoldMin?.toString() ?? '';
      if (_holdCtrl.text != t) _holdCtrl.text = t;
    }
    if (oldWidget.extras.releaseRateUgDay != widget.extras.releaseRateUgDay) {
      final t = widget.extras.releaseRateUgDay?.toString() ?? '';
      if (_rateCtrl.text != t) _rateCtrl.text = t;
    }
    if (oldWidget.extras.patchWearH != widget.extras.patchWearH) {
      final t = widget.extras.patchWearH?.toString() ?? '';
      if (_wearCtrl.text != t) _wearCtrl.text = t;
    }
  }

  @override
  void dispose() {
    _holdCtrl.dispose();
    _rateCtrl.dispose();
    _wearCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final msg = ctrl.messages.routeExtras;
    final t = context.vl;
    final scale = context.vlScale;

    final routeLow = widget.route.toLowerCase();
    final isDualSublingual =
        routeLow == 'sublingual' &&
        (widget.drug?.routeParams?['sublingual']?['sublingual_dual'] == 1);
    final isSiteGel =
        routeLow == 'gel' &&
        widget.drug?.routeParams?['gel']?['gel_arm'] != null;
    final isPatchApplyOrPellet =
        routeLow == 'patchapply' || routeLow == 'pellet';
    final isPatchRemove = routeLow == 'patchremove';
    final isTrackedOnly =
        widget.drug != null &&
        (widget.drug!.trackedOnly ||
            widget.drug!.modelType == ModelType.trackedOnly);

    if (!isDualSublingual &&
        !isSiteGel &&
        !isPatchApplyOrPellet &&
        !isPatchRemove &&
        !isTrackedOnly) {
      return const SizedBox.shrink();
    }

    final defaultWear =
        widget.drug?.routeParams?[routeLow]?['default_wear_h']?.toString() ??
        (routeLow == 'pellet' ? '2160' : '84');

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.bgActivity,
        border: Border(left: BorderSide(color: t.secondary.base, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isTrackedOnly)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                msg.trackedOnlyNote,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  height: 1.5,
                ),
              ),
            ),
          if (isPatchRemove)
            Text(
              msg.patchRemoveNote,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                height: 1.5,
              ),
            ),
          if (isDualSublingual) ...[
            Text(
              msg.slTierLabel,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            VlSegmentedControl<SublingualTier>(
              value: widget.extras.sublingualTier ?? SublingualTier.standard,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(
                  value: SublingualTier.quick,
                  label: msg.tierQuick,
                ),
                VlSegmentOption(
                  value: SublingualTier.casual,
                  label: msg.tierCasual,
                ),
                VlSegmentOption(
                  value: SublingualTier.standard,
                  label: msg.tierStandard,
                ),
                VlSegmentOption(
                  value: SublingualTier.strict,
                  label: msg.tierStrict,
                ),
              ],
              onChanged: (tier) => widget.onChanged(
                DoseExtras(
                  sublingualTier: tier,
                  sublingualHoldMin: widget.extras.sublingualHoldMin,
                  sublingualTheta: widget.extras.sublingualTheta,
                  gelSite: widget.extras.gelSite,
                  releaseRateUgDay: widget.extras.releaseRateUgDay,
                  patchWearH: widget.extras.patchWearH,
                ),
              ),
            ),
            const SizedBox(height: 10),
            VlInput(
              controller: _holdCtrl,
              label: msg.slCustomLabel,
              placeholder: msg.slCustomPlaceholder,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (raw) {
                final v = double.tryParse(raw.trim());
                widget.onChanged(
                  DoseExtras(
                    sublingualTier: widget.extras.sublingualTier,
                    sublingualHoldMin: (v != null && v > 0) ? v : null,
                    sublingualTheta: widget.extras.sublingualTheta,
                    gelSite: widget.extras.gelSite,
                    releaseRateUgDay: widget.extras.releaseRateUgDay,
                    patchWearH: widget.extras.patchWearH,
                  ),
                );
              },
            ),
          ],
          if (isSiteGel) ...[
            Text(
              msg.gelSiteLabel,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            VlSegmentedControl<GelSite>(
              value: widget.extras.gelSite ?? GelSite.arm,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: GelSite.arm, label: msg.gelArm),
                VlSegmentOption(value: GelSite.thigh, label: msg.gelThigh),
                VlSegmentOption(value: GelSite.scrotal, label: msg.gelScrotal),
              ],
              onChanged: (site) => widget.onChanged(
                DoseExtras(
                  sublingualTier: widget.extras.sublingualTier,
                  sublingualHoldMin: widget.extras.sublingualHoldMin,
                  sublingualTheta: widget.extras.sublingualTheta,
                  gelSite: site,
                  releaseRateUgDay: widget.extras.releaseRateUgDay,
                  patchWearH: widget.extras.patchWearH,
                ),
              ),
            ),
          ],
          if (isPatchApplyOrPellet)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: VlInput(
                    controller: _rateCtrl,
                    label: msg.releaseRateLabel,
                    placeholder: widget.unit.contains('/d')
                        ? msg.releaseRateSpecified
                        : msg.releaseRateExample,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (raw) {
                      final v = double.tryParse(raw.trim());
                      widget.onChanged(
                        DoseExtras(
                          sublingualTier: widget.extras.sublingualTier,
                          sublingualHoldMin: widget.extras.sublingualHoldMin,
                          sublingualTheta: widget.extras.sublingualTheta,
                          gelSite: widget.extras.gelSite,
                          releaseRateUgDay: (v != null && v > 0) ? v : null,
                          patchWearH: widget.extras.patchWearH,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VlInput(
                    controller: _wearCtrl,
                    label: msg.wearDurationLabel,
                    placeholder: msg.wearDefaultPlaceholder(defaultWear),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (raw) {
                      final v = double.tryParse(raw.trim());
                      widget.onChanged(
                        DoseExtras(
                          sublingualTier: widget.extras.sublingualTier,
                          sublingualHoldMin: widget.extras.sublingualHoldMin,
                          sublingualTheta: widget.extras.sublingualTheta,
                          gelSite: widget.extras.gelSite,
                          releaseRateUgDay: widget.extras.releaseRateUgDay,
                          patchWearH: (v != null && v > 0) ? v : null,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
