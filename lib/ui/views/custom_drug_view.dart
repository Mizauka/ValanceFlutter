import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';

class CustomDrugView extends StatefulWidget {
  const CustomDrugView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<CustomDrugView> createState() => _CustomDrugViewState();
}

class _CustomDrugViewState extends State<CustomDrugView> {
  DrugRecord? _syncedDrug;
  final TextEditingController _nameCtrl = TextEditingController();
  ModelType _modelType = ModelType.oneCompartment;
  final TextEditingController _groupCtrl = TextEditingController();
  String _doseUnit = 'mg';
  String _displayUnit = 'ng/mL';
  String _route = 'oral';
  final TextEditingController _mwCtrl = TextEditingController();
  final TextEditingController _hlCtrl = TextEditingController(text: '6');
  final TextEditingController _vdCtrl = TextEditingController(text: '1.5');
  final TextEditingController _kaCtrl = TextEditingController(text: '1.0');
  final TextEditingController _bioCtrl = TextEditingController(text: '0.8');
  final TextEditingController _k12Ctrl = TextEditingController(text: '0.1');
  final TextEditingController _k21Ctrl = TextEditingController(text: '0.04');

  bool _journalTag = false;
  final TextEditingController _extraTagsCtrl = TextEditingController();
  final TextEditingController _commonDoseCtrl = TextEditingController();
  final TextEditingController _onsetCtrl = TextEditingController();
  final TextEditingController _comeupCtrl = TextEditingController();
  final TextEditingController _peakCtrl = TextEditingController();
  final TextEditingController _offsetCtrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = ValenceScope.of(context);
    final editing = ctrl.workbench.editingCustomDrug;
    if (!identical(_syncedDrug, editing)) {
      _syncedDrug = editing;
      if (editing != null) {
        _nameCtrl.text = editing.name;
        _modelType = editing.modelType;
        _groupCtrl.text = editing.groupId;
        _doseUnit = editing.doseUnit.isNotEmpty ? editing.doseUnit : 'mg';
        _displayUnit = editing.displayUnit.isNotEmpty
            ? editing.displayUnit
            : 'ng/mL';
        _route = editing.routes.isNotEmpty
            ? editing.routes.first.route
            : 'oral';
        _mwCtrl.text = editing.molecularWeight > 0
            ? '${editing.molecularWeight}'
            : '';
        _hlCtrl.text = '${editing.parameters['half_life'] ?? 6}';
        _vdCtrl.text = '${editing.parameters['volume_of_distribution'] ?? 1.5}';
        _kaCtrl.text = '${editing.parameters['ka'] ?? 1.0}';
        _bioCtrl.text = '${editing.parameters['bioavailability'] ?? 0.8}';
        _k12Ctrl.text = '${editing.parameters['k12'] ?? 0.1}';
        _k21Ctrl.text = '${editing.parameters['k21'] ?? 0.04}';
        _journalTag = hasJournalTag(editing);
        _extraTagsCtrl.text = editing.tags
            .where((t) => t.trim().toLowerCase() != 'journal')
            .join(', ');
        final cdMg = editing.parameters['common_dose_mg'];
        _commonDoseCtrl.text = cdMg != null && cdMg > 0
            ? double.parse(
                mgToDoseUnit(
                  cdMg,
                  _doseUnit,
                  densityGPerMl: 1,
                  weightKg: ctrl.engine.weight,
                ).toStringAsFixed(4),
              ).toString()
            : '';
        final ph = editing.durationPhases?.values.firstOrNull;
        _onsetCtrl.text = ph?.onsetH != null ? '${ph!.onsetH}' : '';
        _comeupCtrl.text = ph?.comeupH != null ? '${ph!.comeupH}' : '';
        _peakCtrl.text = ph?.peakH != null ? '${ph!.peakH}' : '';
        _offsetCtrl.text = ph?.offsetH != null ? '${ph!.offsetH}' : '';
      } else {
        _nameCtrl.text = '';
        _modelType = ModelType.oneCompartment;
        _groupCtrl.text = '';
        _doseUnit = 'mg';
        _displayUnit = 'ng/mL';
        _route = 'oral';
        _mwCtrl.text = '';
        _hlCtrl.text = '6';
        _vdCtrl.text = '1.5';
        _kaCtrl.text = '1.0';
        _bioCtrl.text = '0.8';
        _k12Ctrl.text = '0.1';
        _k21Ctrl.text = '0.04';
        _journalTag = false;
        _extraTagsCtrl.text = '';
        _commonDoseCtrl.text = '';
        _onsetCtrl.text = '';
        _comeupCtrl.text = '';
        _peakCtrl.text = '';
        _offsetCtrl.text = '';
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _groupCtrl.dispose();
    _mwCtrl.dispose();
    _hlCtrl.dispose();
    _vdCtrl.dispose();
    _kaCtrl.dispose();
    _bioCtrl.dispose();
    _k12Ctrl.dispose();
    _k21Ctrl.dispose();
    _extraTagsCtrl.dispose();
    _commonDoseCtrl.dispose();
    _onsetCtrl.dispose();
    _comeupCtrl.dispose();
    _peakCtrl.dispose();
    _offsetCtrl.dispose();
    super.dispose();
  }

  bool get _canSave {
    final hl = double.tryParse(_hlCtrl.text.trim());
    final vd = double.tryParse(_vdCtrl.text.trim());
    final ka = double.tryParse(_kaCtrl.text.trim());
    final f = double.tryParse(_bioCtrl.text.trim());
    return _nameCtrl.text.trim().isNotEmpty &&
        hl != null &&
        hl > 0 &&
        vd != null &&
        vd > 0 &&
        ka != null &&
        ka > 0 &&
        f != null &&
        f > 0 &&
        f <= 1;
  }

  Future<void> _handleSave(ValenceAppController ctrl) async {
    if (!_canSave) return;
    final cdMsg = ctrl.messages.customDrug;
    final loc = ctrl.locale.locale;
    final hl = double.parse(_hlCtrl.text.trim());
    final slug = _nameCtrl.text.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9\u4e00-\u9fa5]+'),
      '_',
    );
    final drugId =
        ctrl.workbench.editingCustomDrug?.drugId ??
        'custom_${slug}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';

    final params = <String, double>{
      'half_life': hl,
      'volume_of_distribution': double.parse(_vdCtrl.text.trim()),
      'ka': double.parse(_kaCtrl.text.trim()),
      'bioavailability': double.parse(_bioCtrl.text.trim()),
      'k_clear': double.parse((math.ln2 / hl).toStringAsFixed(4)),
    };
    if (_modelType == ModelType.twoCompartment) {
      params['k12'] = double.tryParse(_k12Ctrl.text.trim()) ?? 0.1;
      params['k21'] = double.tryParse(_k21Ctrl.text.trim()) ?? 0.04;
    }
    final cdVal = double.tryParse(_commonDoseCtrl.text.trim());
    if (cdVal != null && cdVal > 0) {
      params['common_dose_mg'] = doseToMg(
        cdVal,
        _doseUnit,
        densityGPerMl: 1,
        weightKg: ctrl.engine.weight,
      );
    }

    final tags = <String>[];
    if (_journalTag) tags.add('journal');
    for (final raw in _extraTagsCtrl.text.split(RegExp(r'[,，\s]+'))) {
      final tag = raw.trim();
      if (tag.isNotEmpty &&
          !tags.any((x) => x.toLowerCase() == tag.toLowerCase())) {
        tags.add(tag);
      }
    }

    final pOn = double.tryParse(_onsetCtrl.text.trim());
    final pCu = double.tryParse(_comeupCtrl.text.trim());
    final pPk = double.tryParse(_peakCtrl.text.trim());
    final pOf = double.tryParse(_offsetCtrl.text.trim());
    final phase = <String, double>{};
    if (pOn != null && pOn >= 0) phase['onset_h'] = pOn;
    if (pCu != null && pCu >= 0) phase['comeup_h'] = pCu;
    if (pPk != null && pPk > 0) phase['peak_h'] = pPk;
    if (pOf != null && pOf > 0) phase['offset_h'] = pOf;

    final saved = await ctrl.engine.addDrug({
      'drug_id': drugId,
      'name': _nameCtrl.text.trim(),
      if (tags.isNotEmpty) 'tags': tags,
      if (_syncedDrug?.ddiClass != null && _syncedDrug!.ddiClass!.isNotEmpty)
        'ddi_class': _syncedDrug!.ddiClass,
      'model_type': _modelType.id,
      'depot_model': false,
      'group_id': _groupCtrl.text.trim(),
      'dose_unit': _doseUnit,
      'display_unit': _displayUnit,
      'molecular_weight': double.tryParse(_mwCtrl.text.trim()) ?? 0.0,
      'routes': [
        {'route': _route, 'unit': _doseUnit},
      ],
      'parameters': params,
      if (phase.isNotEmpty) 'duration_phases': {_route: phase},
    });

    ctrl.toast.show(
      ctrl.workbench.editingCustomDrug != null
          ? cdMsg.updatedToast
          : cdMsg.createdToast,
      tone: VlToastTone.success,
    );
    ctrl.workbench.closeTab('custom-drug');
    ctrl.workbench.openDrugDetailTab(saved, loc);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final cd = ctrl.messages.customDrug;
    final loc = ctrl.locale.locale;
    final t = context.vl;
    final scale = context.vlScale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.inSheet) ...[
          WorkspaceViewHeader(
            title: ctrl.workbench.editingCustomDrug != null
                ? cd.editTitle
                : cd.newTitle,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                VlButton(
                  size: VlButtonSize.sm,
                  variant: VlButtonVariant.neutral,
                  onPressed: () => ctrl.workbench.closeTab('custom-drug'),
                  child: Text(cd.cancel),
                ),
                const SizedBox(width: 8),
                VlButton(
                  size: VlButtonSize.sm,
                  variant: VlButtonVariant.primary,
                  icon: 'check',
                  disabled: !_canSave,
                  onPressed: () => _handleSave(ctrl),
                  child: Text(cd.saveBtn),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: Border.all(color: t.dividerHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                controller: _nameCtrl,
                label: cd.nameLabel,
                placeholder: cd.namePlaceholder,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: VlSelect<ModelType>(
                      label: cd.modelLabel,
                      value: _modelType,
                      options: [
                        VlSelectOption(
                          value: ModelType.oneCompartment,
                          label: cd.modelOne,
                        ),
                        VlSelectOption(
                          value: ModelType.twoCompartment,
                          label: cd.modelTwo,
                        ),
                      ],
                      onChanged: (v) => setState(() => _modelType = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VlSelect<String>(
                      label: cd.routeLabel,
                      value: _route,
                      options: [
                        for (final r in const [
                          'oral',
                          'sublingual',
                          'injection',
                          'gel',
                          'transdermal',
                          'rectal',
                        ])
                          VlSelectOption(
                            value: r,
                            label: getLocalizedRouteLabel(r, loc),
                          ),
                      ],
                      onChanged: (v) => setState(() => _route = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: VlSelect<String>(
                      label: cd.doseUnitLabel,
                      value: _doseUnit,
                      options: [
                        for (final u in const ['mg', 'µg', 'g', 'mL'])
                          VlSelectOption(value: u, label: u),
                      ],
                      onChanged: (v) => setState(() => _doseUnit = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VlSelect<String>(
                      label: cd.concUnitLabel,
                      value: _displayUnit,
                      options: [
                        for (final u in const [
                          'pg/mL',
                          'ng/mL',
                          'µg/mL',
                          'mg/L',
                        ])
                          VlSelectOption(value: u, label: u),
                      ],
                      onChanged: (v) => setState(() => _displayUnit = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VlInput(
                      controller: _hlCtrl,
                      label: cd.halfLifeLabel,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VlInput(
                      controller: _vdCtrl,
                      label: cd.vdLabel,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VlInput(
                      controller: _kaCtrl,
                      label: cd.kaLabel,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VlInput(
                      controller: _bioCtrl,
                      label: cd.fLabel,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (_modelType == ModelType.twoCompartment) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: VlInput(
                        controller: _k12Ctrl,
                        label: 'k12 (h⁻¹)',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: VlInput(
                        controller: _k21Ctrl,
                        label: 'k21 (h⁻¹)',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VlInput(
                      controller: _groupCtrl,
                      label: cd.groupLabel,
                      placeholder: cd.groupPlaceholder,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VlInput(
                      controller: _mwCtrl,
                      label: cd.mwLabel,
                      placeholder: cd.mwPlaceholder,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.bgActivity,
                  border: Border(
                    left: BorderSide(color: t.secondary.base, width: 3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cd.tagsTitle,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                cd.tagsDesc,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        VlButton(
                          size: VlButtonSize.sm,
                          variant: _journalTag
                              ? VlButtonVariant.secondary
                              : VlButtonVariant.neutral,
                          shape: VlButtonShape.pill,
                          icon: _journalTag ? 'check' : 'tag',
                          onPressed: () =>
                              setState(() => _journalTag = !_journalTag),
                          child: Text(_journalTag ? cd.tagMarked : cd.tagAdd),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    VlInput(
                      controller: _extraTagsCtrl,
                      label: cd.extraTagsLabel,
                      placeholder: cd.extraTagsPlaceholder,
                    ),
                    if (_journalTag) ...[
                      const SizedBox(height: 10),
                      VlInput(
                        controller: _commonDoseCtrl,
                        label: cd.commonDoseLabel(_doseUnit),
                        placeholder: cd.commonDosePlaceholder,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: VlInput(
                              controller: _onsetCtrl,
                              label: cd.onsetH,
                              placeholder: cd.autoPlaceholder,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: VlInput(
                              controller: _comeupCtrl,
                              label: cd.comeupH,
                              placeholder: cd.autoPlaceholder,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: VlInput(
                              controller: _peakCtrl,
                              label: cd.peakH,
                              placeholder: cd.autoPlaceholder,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: VlInput(
                              controller: _offsetCtrl,
                              label: cd.offsetH,
                              placeholder: cd.autoPlaceholder,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.inSheet) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: VlButton(
                        variant: VlButtonVariant.neutral,
                        shape: VlButtonShape.morph,
                        onPressed: () => ctrl.workbench.closeTab('custom-drug'),
                        child: Text(cd.cancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: VlButton(
                        variant: VlButtonVariant.primary,
                        shape: VlButtonShape.morph,
                        icon: 'check',
                        disabled: !_canSave,
                        onPressed: () => _handleSave(ctrl),
                        child: Text(cd.saveBtn),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
