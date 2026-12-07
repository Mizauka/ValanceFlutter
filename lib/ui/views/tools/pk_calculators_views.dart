import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../widgets/flat_ui.dart';
import '../insights/insights_models.dart';
import 'tools_math.dart';

/// 1. Half-Life Calculator (`半衰期计算器`)
class HalfLifeCalculatorView extends StatefulWidget {
  const HalfLifeCalculatorView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<HalfLifeCalculatorView> createState() => _HalfLifeCalculatorViewState();
}

class _HalfLifeCalculatorViewState extends State<HalfLifeCalculatorView> {
  final TextEditingController _doseCtrl = TextEditingController(text: '100');
  final TextEditingController _hlCtrl = TextEditingController(text: '12');
  final TextEditingController _elapsedCtrl = TextEditingController(text: '24');
  String _selectedDrugId = '';

  @override
  void dispose() {
    _doseCtrl.dispose();
    _hlCtrl.dispose();
    _elapsedCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final presetDrugs = [
          for (final d in ctrl.engine.allDrugs)
            if (ctrl.isDrugVisible(d) && extractDrugHalfLifeH(d) != null) d,
        ].take(60).toList();

        final dose = double.tryParse(_doseCtrl.text.trim()) ?? 0.0;
        final hl = double.tryParse(_hlCtrl.text.trim()) ?? 0.0;
        final elapsed = double.tryParse(_elapsedCtrl.text.trim()) ?? 0.0;
        final ke = eliminationRateFromHalfLife(hl);
        final remNow = remainingAfterHours(
          initialDoseMg: dose,
          halfLifeH: hl,
          elapsedH: elapsed,
        );
        final pctNow = dose > 0 ? ((remNow / dose) * 100).clamp(0.0, 100.0) : 0.0;
        final curve = buildHalfLifeCurve(initialDoseMg: dose, halfLifeH: hl);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolHalfLifeTitle),
              const SizedBox(height: 10),
            ],
            if (presetDrugs.isNotEmpty) ...[
              _ToolFieldLabel(it.hlPresetDrugLabel),
              VlSelect<String>(
                value: _selectedDrugId,
                options: [
                  const VlSelectOption(value: '', label: '—'),
                  for (final d in presetDrugs)
                    VlSelectOption(
                      value: d.drugId,
                      label:
                          '${getDrugPrimaryName(d, loc)} (${formatCompactDurationH(extractDrugHalfLifeH(d)!, loc)})',
                    ),
                ],
                onChanged: (id) {
                  setState(() {
                    _selectedDrugId = id;
                    final d = ctrl.engine.getDrug(id);
                    final h = extractDrugHalfLifeH(d);
                    if (h != null) {
                      _hlCtrl.text = h >= 10
                          ? h.toStringAsFixed(1)
                          : h.toStringAsFixed(2);
                    }
                  });
                },
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.hlInitialDoseLabel),
                      VlInput(
                        key: const ValueKey('tool-hl-dose-input'),
                        controller: _doseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.hlHalfLifeLabel),
                      VlInput(
                        key: const ValueKey('tool-hl-halflife-input'),
                        controller: _hlCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ToolFieldLabel(it.hlElapsedLabel),
            VlInput(
              key: const ValueKey('tool-hl-elapsed-input'),
              controller: _elapsedCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ToolMetricTile(
                    label: it.hlRemainingNow,
                    value:
                        '${formatDoseAmount(remNow)} mg (${pctNow.toStringAsFixed(1)}%)',
                    accent: t.primary.base,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ToolMetricTile(
                    label: it.hlEliminationRate,
                    value: '${ke.toStringAsFixed(4)} h⁻¹',
                    accent: t.secondary.base,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: SizedBox(
                height: 150,
                child: CustomPaint(
                  painter: _SingleLineCurvePainter(
                    tokens: t,
                    color: t.primary.base,
                    xs: [for (final p in curve) p.hour],
                    ys: [for (final p in curve) p.amount],
                    markerX: elapsed,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FlatSectionHeader(title: it.hlMilestonesHeader),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                children: [
                  for (final frac in const [0.5, 0.25, 0.1, 0.05, 0.01]) ...[
                    if (frac != 0.5)
                      Container(height: 1, color: t.dividerHairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${(frac * 100).round()}%',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${formatDoseAmount(dose * frac)} mg',
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            formatCompactDurationH(
                              hoursToFraction(
                                halfLifeH: hl,
                                targetFraction: frac,
                              ),
                              loc,
                            ),
                            style: TextStyle(
                              color: t.primary.text,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            _ToolDisclaimerBox(it.toolDisclaimerBanner),
          ],
        );
      },
    );
  }
}

/// 2. Steady State Calculator (`稳态`)
class SteadyStateCalculatorView extends StatefulWidget {
  const SteadyStateCalculatorView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<SteadyStateCalculatorView> createState() =>
      _SteadyStateCalculatorViewState();
}

class _SteadyStateCalculatorViewState extends State<SteadyStateCalculatorView> {
  final TextEditingController _doseCtrl = TextEditingController(text: '20');
  final TextEditingController _tauCtrl = TextEditingController(text: '24');
  final TextEditingController _hlCtrl = TextEditingController(text: '36');
  final TextEditingController _bioCtrl = TextEditingController(text: '100');

  @override
  void dispose() {
    _doseCtrl.dispose();
    _tauCtrl.dispose();
    _hlCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final dose = double.tryParse(_doseCtrl.text.trim()) ?? 0;
        final tau = double.tryParse(_tauCtrl.text.trim()) ?? 0;
        final hl = double.tryParse(_hlCtrl.text.trim()) ?? 0;
        final bio = ((double.tryParse(_bioCtrl.text.trim()) ?? 100) / 100.0)
            .clamp(0.01, 1.0);
        final res = computeSteadyState(
          doseMg: dose,
          intervalH: tau,
          halfLifeH: hl,
          bioavailability: bio,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolSteadyStateTitle),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.ssDoseLabel),
                      VlInput(
                        key: const ValueKey('tool-ss-dose-input'),
                        controller: _doseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.ssIntervalLabel),
                      VlInput(
                        key: const ValueKey('tool-ss-tau-input'),
                        controller: _tauCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.ssHalfLifeLabel),
                      VlInput(
                        key: const ValueKey('tool-ss-hl-input'),
                        controller: _hlCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.ssBioavailLabel),
                      VlInput(
                        controller: _bioCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ToolMetricTile(
                    label: it.ssAccumulationFactor,
                    value: '×${res.accumulationR.toStringAsFixed(2)}',
                    accent: t.primary.base,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ToolMetricTile(
                    label: it.ssPeakTroughRatio,
                    value: '${res.peakTroughRatio.toStringAsFixed(2)} : 1',
                    accent: t.secondary.base,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ToolMetricTile(
                    label: it.ssTimeTo90,
                    value: formatCompactDurationH(res.timeTo90H, loc),
                    accent: t.info.base,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ToolMetricTile(
                    label: it.ssTimeTo97,
                    value: formatCompactDurationH(res.timeTo97H, loc),
                    accent: t.success.base,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: SizedBox(
                height: 155,
                child: CustomPaint(
                  painter: _SingleLineCurvePainter(
                    tokens: t,
                    color: t.secondary.base,
                    xs: [for (final p in res.trajectory) p.hour],
                    ys: [for (final p in res.trajectory) p.amount],
                    horizontalRefY: res.avgBodyMg,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                children: [
                  _KeyValRow(
                    it.ssPeakBodyAmount,
                    '${formatDoseAmount(res.peakBodyMg)} mg',
                  ),
                  Container(height: 1, color: t.dividerHairline),
                  _KeyValRow(
                    it.ssTroughBodyAmount,
                    '${formatDoseAmount(res.troughBodyMg)} mg',
                  ),
                  Container(height: 1, color: t.dividerHairline),
                  _KeyValRow(
                    it.ssAvgBodyAmount,
                    '${formatDoseAmount(res.avgBodyMg)} mg',
                  ),
                  Container(height: 1, color: t.dividerHairline),
                  _KeyValRow(
                    it.ssLoadingRef,
                    '${formatDoseAmount(res.loadingDoseRefMg)} mg',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _ToolDisclaimerBox(it.toolDisclaimerBanner),
          ],
        );
      },
    );
  }
}

/// 3. Post-Injection Blood Level Simulator (`注射后血药水平`)
class InjectionLevelToolView extends StatefulWidget {
  const InjectionLevelToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<InjectionLevelToolView> createState() => _InjectionLevelToolViewState();
}

class _InjectionLevelToolViewState extends State<InjectionLevelToolView> {
  String? _selectedDrugId;
  final TextEditingController _doseCtrl = TextEditingController(text: '4');
  final TextEditingController _intervalCtrl = TextEditingController(text: '5');
  final TextEditingController _weightCtrl = TextEditingController(text: '60');
  bool _steadyState = true;
  bool _weightInit = false;

  @override
  void dispose() {
    _doseCtrl.dispose();
    _intervalCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  List<DrugRecord> _resolveInjectableEsters(ValenceAppController ctrl) {
    final found = <DrugRecord>[
      for (final d in ctrl.engine.allDrugs)
        if (d.depotModel ||
            d.routes.any(
              (r) =>
                  r.route.toLowerCase() == 'injection' ||
                  r.route.toLowerCase() == 'im' ||
                  r.route.toLowerCase() == 'sc',
            ))
          d,
    ];
    if (found.isNotEmpty) return found;
    return [
      const DrugRecord(
        drugId: 'sim_fallback_ev',
        name: 'Estradiol Valerate (EV)',
        zhName: '戊酸雌二醇 (EV)',
        modelType: ModelType.multiCompartment,
        groupId: 'E2',
        doseUnit: 'mg',
        routes: [RouteInfo(route: 'injection', unit: 'mg')],
        displayUnit: 'pg/mL',
        molecularWeight: 356.5,
        depotModel: true,
        parameters: {
          'frac_fast': 0.5,
          'k1_fast': 0.045,
          'k1_slow': 0.012,
          'hydrolysis_k2': 0.08,
          'k_clear': 0.41,
          'volume_of_distribution': 12.0,
        },
        source: DrugSource.hrt,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;

    if (!_weightInit) {
      _weightInit = true;
      _weightCtrl.text = formatDoseAmount(ctrl.engine.weight);
    }

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final esters = _resolveInjectableEsters(ctrl);
        final activeEster = esters.firstWhere(
          (e) => e.drugId == _selectedDrugId,
          orElse: () => esters.first,
        );
        final dose = double.tryParse(_doseCtrl.text.trim()) ?? 0;
        final intervalDays = double.tryParse(_intervalCtrl.text.trim()) ?? 0;
        final weight = double.tryParse(_weightCtrl.text.trim()) ?? ctrl.engine.weight;

        final sim = simulateInjectableEster(
          ester: activeEster,
          allDrugs: ctrl.engine.allDrugs,
          doseMg: dose,
          intervalDays: intervalDays,
          weightKg: weight,
          steadyState: _steadyState,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolInjectionTitle),
              const SizedBox(height: 10),
            ],
            _ToolFieldLabel(it.injEsterLabel),
            VlSelect<String>(
              key: const ValueKey('tool-inj-ester-select'),
              value: activeEster.drugId,
              options: [
                for (final e in esters)
                  VlSelectOption(
                    value: e.drugId,
                    label: getDrugPrimaryName(e, loc),
                  ),
              ],
              onChanged: (id) => setState(() => _selectedDrugId = id),
            ),
            const SizedBox(height: 10),
            VlSegmentedControl<bool>(
              value: _steadyState,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: true, label: it.injModeSteady),
                VlSegmentOption(value: false, label: it.injModeSingle),
              ],
              onChanged: (v) => setState(() => _steadyState = v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.injDoseLabel),
                      VlInput(
                        key: const ValueKey('tool-inj-dose-input'),
                        controller: _doseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.injIntervalDaysLabel),
                      VlInput(
                        key: const ValueKey('tool-inj-interval-input'),
                        controller: _intervalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ToolFieldLabel(it.injWeightLabel),
                      VlInput(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (sim != null) ...[
              Row(
                children: [
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.injPeakLabel,
                      value: formatConcentration(sim.peak, sim.unit),
                      accent: t.primary.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.injTroughLabel,
                      value: formatConcentration(sim.trough, sim.unit),
                      accent: t.secondary.base,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.injMeanLabel,
                      value: formatConcentration(sim.mean, sim.unit),
                      accent: t.info.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.injTmaxLabel,
                      value: formatCompactDurationH(sim.tMaxDays * 24.0, loc),
                      accent: t.warning.base,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    painter: _SingleLineCurvePainter(
                      tokens: t,
                      color: t.primary.base,
                      xs: sim.timeDays,
                      ys: sim.concentrations,
                      horizontalRefY: sim.mean,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            _ToolDisclaimerBox(it.toolDisclaimerBanner),
          ],
        );
      },
    );
  }
}

/// 4. Solution / Volumetric Calculator (`溶液计算`)
class SolutionCalculatorView extends StatefulWidget {
  const SolutionCalculatorView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<SolutionCalculatorView> createState() => _SolutionCalculatorViewState();
}

enum _SolutionMode { conc, dose, dilute }

class _SolutionCalculatorViewState extends State<SolutionCalculatorView> {
  _SolutionMode _mode = _SolutionMode.conc;
  final TextEditingController _massCtrl = TextEditingController(text: '100');
  final TextEditingController _volCtrl = TextEditingController(text: '10');
  final TextEditingController _concCtrl = TextEditingController(text: '40');
  final TextEditingController _targetDoseCtrl = TextEditingController(
    text: '4',
  );
  final TextEditingController _stockConcCtrl = TextEditingController(
    text: '40',
  );
  final TextEditingController _targetConcCtrl = TextEditingController(
    text: '10',
  );
  final TextEditingController _finalVolCtrl = TextEditingController(text: '10');

  @override
  void dispose() {
    _massCtrl.dispose();
    _volCtrl.dispose();
    _concCtrl.dispose();
    _targetDoseCtrl.dispose();
    _stockConcCtrl.dispose();
    _targetConcCtrl.dispose();
    _finalVolCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final mass = double.tryParse(_massCtrl.text.trim()) ?? 0;
        final vol = double.tryParse(_volCtrl.text.trim()) ?? 0;
        final conc = double.tryParse(_concCtrl.text.trim()) ?? 0;
        final targetDose = double.tryParse(_targetDoseCtrl.text.trim()) ?? 0;
        final stockC = double.tryParse(_stockConcCtrl.text.trim()) ?? 0;
        final targetC = double.tryParse(_targetConcCtrl.text.trim()) ?? 0;
        final finalV = double.tryParse(_finalVolCtrl.text.trim()) ?? 0;

        final calcConc = computeConcentrationMgPerMl(
          massMg: mass,
          volumeMl: vol,
        );
        final calcVol = computeDoseVolumeMl(
          targetDoseMg: targetDose,
          concentrationMgPerMl: conc,
        );
        final calcDilute = computeDilutionVolumes(
          stockConcMgPerMl: stockC,
          targetConcMgPerMl: targetC,
          finalVolumeMl: finalV,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolSolutionTitle),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<_SolutionMode>(
              value: _mode,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: _SolutionMode.conc, label: it.solModeConc),
                VlSegmentOption(value: _SolutionMode.dose, label: it.solModeDose),
                VlSegmentOption(
                  value: _SolutionMode.dilute,
                  label: it.solModeDilute,
                ),
              ],
              onChanged: (v) => setState(() => _mode = v),
            ),
            const SizedBox(height: 14),
            if (_mode == _SolutionMode.conc) ...[
              _ToolFieldLabel(it.solMassMgLabel),
              VlInput(
                key: const ValueKey('tool-sol-mass-input'),
                controller: _massCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              _ToolFieldLabel(it.solVolumeMlLabel),
              VlInput(
                key: const ValueKey('tool-sol-vol-input'),
                controller: _volCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _ToolMetricTile(
                label: it.solResultConc,
                value:
                    '${calcConc.toStringAsFixed(3)} mg/mL · ${(calcConc * 1000).toStringAsFixed(0)} mcg/mL',
                accent: t.primary.base,
              ),
            ] else if (_mode == _SolutionMode.dose) ...[
              _ToolFieldLabel(it.solConcLabel),
              VlInput(
                key: const ValueKey('tool-sol-conc-input'),
                controller: _concCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              _ToolFieldLabel(it.solTargetDoseLabel),
              VlInput(
                key: const ValueKey('tool-sol-dose-input'),
                controller: _targetDoseCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.solResultVol,
                      value: '${calcVol.toStringAsFixed(3)} mL',
                      accent: t.primary.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.solResultUnits100,
                      value: '${(calcVol * 100).toStringAsFixed(1)} U',
                      accent: t.secondary.base,
                    ),
                  ),
                ],
              ),
              if (vol > 0 && calcVol > 0) ...[
                const SizedBox(height: 8),
                _ToolMetricTile(
                  label: it.solResultTotalDoses,
                  value: '${(vol / calcVol).floor()}',
                  accent: t.info.base,
                ),
              ],
            ] else ...[
              _ToolFieldLabel(it.solStockConcLabel),
              VlInput(
                controller: _stockConcCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              _ToolFieldLabel(it.solTargetConcLabel),
              VlInput(
                controller: _targetConcCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              _ToolFieldLabel(it.solFinalVolLabel),
              VlInput(
                controller: _finalVolCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.solResultStockVol,
                      value: '${calcDilute.stockMl.toStringAsFixed(3)} mL',
                      accent: t.primary.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ToolMetricTile(
                      label: it.solResultDiluentVol,
                      value: '${calcDilute.diluentMl.toStringAsFixed(3)} mL',
                      accent: t.secondary.base,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            _ToolDisclaimerBox(it.solSafetyNote),
          ],
        );
      },
    );
  }
}

class _SingleLineCurvePainter extends CustomPainter {
  const _SingleLineCurvePainter({
    required this.tokens,
    required this.color,
    required this.xs,
    required this.ys,
    this.markerX,
    this.horizontalRefY,
  });

  final VlThemeTokens tokens;
  final Color color;
  final List<double> xs;
  final List<double> ys;
  final double? markerX;
  final double? horizontalRefY;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1;
    for (final f in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final y = size.height * (1.0 - f);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (xs.length < 2 || ys.length < 2) return;
    final minX = xs.first;
    final maxX = math.max(minX + 1e-6, xs.last);
    final maxY = math.max(1e-6, ys.reduce(math.max) * 1.1);

    if (horizontalRefY != null && horizontalRefY! > 0) {
      final ry = size.height * (1.0 - (horizontalRefY! / maxY).clamp(0.0, 1.0));
      canvas.drawLine(
        Offset(0, ry),
        Offset(size.width, ry),
        Paint()
          ..color = tokens.textMuted.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
    }

    final linePath = Path();
    final areaPath = Path();
    for (var i = 0; i < xs.length; i++) {
      final px = ((xs[i] - minX) / (maxX - minX)) * size.width;
      final py = size.height * (1.0 - (ys[i] / maxY).clamp(0.0, 1.0));
      if (i == 0) {
        linePath.moveTo(px, py);
        areaPath.moveTo(px, size.height);
        areaPath.lineTo(px, py);
      } else {
        linePath.lineTo(px, py);
        areaPath.lineTo(px, py);
      }
    }
    areaPath.lineTo(size.width, size.height);
    areaPath.close();

    canvas.drawPath(areaPath, Paint()..color = color.withValues(alpha: 0.14));
    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    if (markerX != null && markerX! >= minX && markerX! <= maxX) {
      final mx = ((markerX! - minX) / (maxX - minX)) * size.width;
      canvas.drawLine(
        Offset(mx, 0),
        Offset(mx, size.height),
        Paint()
          ..color = tokens.warning.base
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SingleLineCurvePainter oldDelegate) => true;
}

class _ToolFieldLabel extends StatelessWidget {
  const _ToolFieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          color: context.vl.textSecondary,
          fontSize: context.vlScale.fontXs,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ToolMetricTile extends StatelessWidget {
  const _ToolMetricTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: accent, width: 2),
          left: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontMd,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyValRow extends StatelessWidget {
  const _KeyValRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: t.textSecondary, fontSize: scale.fontSm),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolDisclaimerBox extends StatelessWidget {
  const _ToolDisclaimerBox(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          left: BorderSide(color: t.warning.base, width: 3),
          top: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: t.textMuted,
          fontSize: scale.fontXs,
          height: 1.45,
        ),
      ),
    );
  }
}
