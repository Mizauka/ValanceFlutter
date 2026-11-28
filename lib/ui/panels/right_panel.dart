import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';
import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_preferences_store.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
import '../../state/workbench_store.dart';
import '../views/dose_route_extras_fields.dart';

const List<String> kLabUnits = [
  'pg/mL',
  'pmol/L',
  'ng/mL',
  'ng/dL',
  'nmol/L',
  'µg/mL',
  'mg/L',
  'mg/dL',
];

class LabGroupOption {
  const LabGroupOption({
    required this.id,
    required this.label,
    required this.sub,
    required this.defaultUnit,
  });

  final String id;
  final String label;
  final String sub;
  final String defaultUnit;
}

const Map<String, ({String zh, String en, String unit})> _kDefaultGroupMeta = {
  'E2': (zh: '雌二醇 (E2)', en: 'Estradiol (E2)', unit: 'pg/mL'),
  'T': (zh: '睾酮 (T)', en: 'Testosterone (T)', unit: 'ng/dL'),
  'CPA': (zh: '醋酸环丙孕酮 (CPA)', en: 'Cyproterone Acetate (CPA)', unit: 'ng/mL'),
  'BICA': (zh: '比卡鲁胺 (BICA)', en: 'Bicalutamide (BICA)', unit: 'ng/mL'),
  'P4': (zh: '黄体酮 (P4)', en: 'Progesterone (P4)', unit: 'ng/mL'),
};

List<LabGroupOption> buildLabGroupOptions(ValenceAppController ctrl) {
  final loc = ctrl.locale.locale;
  final isEn = loc == VlLocale.en;
  final map = <String, LabGroupOption>{};

  _kDefaultGroupMeta.forEach((id, meta) {
    map[id] = LabGroupOption(
      id: id,
      label: isEn ? meta.en : meta.zh,
      sub: id,
      defaultUnit: meta.unit,
    );
  });

  for (final r in ctrl.engine.rawResults) {
    final id = r.groupId.isNotEmpty ? r.groupId : r.drugName;
    if (id.isEmpty || map.containsKey(id)) continue;
    map[id] = LabGroupOption(
      id: id,
      label: isEn ? r.drugName : (r.zhName ?? r.drugName),
      sub: id,
      defaultUnit: r.displayUnit.isNotEmpty ? r.displayUnit : 'ng/mL',
    );
  }

  for (final d in ctrl.engine.allDrugs) {
    if (!ctrl.prefs.showJournalDrugs && d.source == DrugSource.journal) {
      continue;
    }
    final id = d.groupId.isNotEmpty ? d.groupId : d.name;
    if (id.isEmpty || map.containsKey(id)) continue;
    map[id] = LabGroupOption(
      id: id,
      label: getDrugPrimaryName(d, loc),
      sub: d.groupId.isNotEmpty ? d.groupId : d.name,
      defaultUnit: d.displayUnit.isNotEmpty ? d.displayUnit : 'ng/mL',
    );
  }

  for (final lab in ctrl.engine.labResults) {
    if (lab.groupId.isNotEmpty && !map.containsKey(lab.groupId)) {
      map[lab.groupId] = LabGroupOption(
        id: lab.groupId,
        label: lab.groupId,
        sub: lab.groupId,
        defaultUnit: lab.unit.isNotEmpty ? lab.unit : 'pg/mL',
      );
    }
  }

  return map.values.toList();
}

class RightPanel extends StatefulWidget {
  const RightPanel({
    super.key,
    this.hideHeader = false,
    this.calibrationOnly = false,
  });

  final bool hideHeader;
  final bool calibrationOnly;

  @override
  State<RightPanel> createState() => _RightPanelState();
}

class _RightPanelState extends State<RightPanel> {
  // Inline lab form state
  bool _showLabForm = false;
  String? _editingLabId;
  DateTime _labDateTime = DateTime.now();
  final TextEditingController _concCtrl = TextEditingController();
  String _labUnit = 'pg/mL';
  String _labGroupId = '';
  String _labGroupSearch = '';

  // Dose inspector state
  String? _syncedDoseId;
  final TextEditingController _editAmountCtrl = TextEditingController();
  String _editRoute = 'oral';
  DoseExtras _editExtras = const DoseExtras();
  DateTime _editDateTime = DateTime.now();
  bool _confirmDeleteDose = false;

  // HRT Target controllers synced on mode switch / reset
  HrtTargetMode _lastSyncedMode = HrtTargetMode.none;
  final TextEditingController _lowMinCtrl = TextEditingController();
  final TextEditingController _lowMaxCtrl = TextEditingController();
  final TextEditingController _midMinCtrl = TextEditingController();
  final TextEditingController _midMaxCtrl = TextEditingController();
  final TextEditingController _highMinCtrl = TextEditingController();
  final TextEditingController _highMaxCtrl = TextEditingController();

  @override
  void dispose() {
    _concCtrl.dispose();
    _editAmountCtrl.dispose();
    _lowMinCtrl.dispose();
    _lowMaxCtrl.dispose();
    _midMinCtrl.dispose();
    _midMaxCtrl.dispose();
    _highMinCtrl.dispose();
    _highMaxCtrl.dispose();
    super.dispose();
  }

  void _syncHrtBandControllers(ActiveHrtTarget? target) {
    if (target == null) {
      _lastSyncedMode = HrtTargetMode.none;
      return;
    }
    String fmt(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
    if (_lastSyncedMode != target.mode) {
      _lastSyncedMode = target.mode;
      _lowMinCtrl.text = fmt(target.bands.lowMin);
      _lowMaxCtrl.text = fmt(target.bands.lowMax);
      _midMinCtrl.text = fmt(target.bands.midMin);
      _midMaxCtrl.text = fmt(target.bands.midMax);
      _highMinCtrl.text = fmt(target.bands.highMin);
      _highMaxCtrl.text = fmt(target.bands.highMax);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.workbench,
        ctrl.engine,
        ctrl.prefs,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final rp = msg.rightPanel;
        final loc = ctrl.locale.locale;
        final showCal = widget.calibrationOnly ||
            ctrl.workbench.rightTab == RightPanelTab.calibration;

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: t.dividerHairline),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(scrollDirection: Axis.horizontal, physics: const NeverScrollableScrollPhysics(), child: VlTabs(
                          activeValue: ctrl.workbench.rightTab.name,
                          items: [
                            VlDockItem(
                              id: RightPanelTab.calibration.name,
                              icon: 'biotech',
                              label: rp.tabCalibration,
                            ),
                            VlDockItem(
                              id: RightPanelTab.inspector.name,
                              icon: 'sliders',
                              label: rp.tabInspector,
                            ),
                          ],
                          onChanged: (val) => ctrl.workbench.setRightTab(
                            val == RightPanelTab.inspector.name
                                ? RightPanelTab.inspector
                                : RightPanelTab.calibration,
                          ),
                        ),
                        )),
                      if (ctrl.workbench.rightTab == RightPanelTab.calibration)
                        Padding(
                          padding: EdgeInsets.only(right: scale.panePad),
                          child: VlButton(
                            size: VlButtonSize.xs,
                            variant: VlButtonVariant.secondary,
                            shape: VlButtonShape.pill,
                            icon: _showLabForm ? 'close' : 'plus',
                            onPressed: () {
                              if (widget.calibrationOnly) {
                                ctrl.workbench.openLabSheet(locale: loc);
                                return;
                              }
                              setState(() {
                                if (_showLabForm) {
                                  _showLabForm = false;
                                } else {
                                  _resetLabForm();
                                  _showLabForm = true;
                                }
                              });
                            },
                            child: Text(
                              _showLabForm ? rp.collapseBtn : rp.addBtn,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: widget.calibrationOnly
                    ? VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          scale.panePad,
                          scale.panePad,
                          scale.panePad,
                          scale.isPhone
                              ? VlDockSheet.dockedClearance(context)
                              : scale.panePad,
                        ),
                        child: _buildCalibrationTab(context, ctrl),
                      )
                    : VlTransitionSwitcher(
                        activeKey: showCal ? 'calibration' : 'inspector',
                        preset: VlTransitionPreset.slideFadeH,
                        direction: showCal ? -1 : 1,
                        child: VlScrollArea(
                          key: ValueKey(showCal ? 'rp-cal' : 'rp-ins'),
                          padding: EdgeInsets.fromLTRB(
                            scale.panePad,
                            scale.panePad,
                            scale.panePad,
                            scale.isPhone
                                ? VlDockSheet.dockedClearance(context)
                                : scale.panePad,
                          ),
                          child: showCal
                              ? _buildCalibrationTab(context, ctrl)
                              : _buildInspectorTab(context, ctrl),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalibrationTab(
    BuildContext context,
    ValenceAppController ctrl,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
    final rp = ctrl.messages.rightPanel;
    final loc = ctrl.locale.locale;
    final model = ctrl.engine.calibrationModel;
    final target = ctrl.prefs.activeHrtTarget;
    _syncHrtBandControllers(target);

    ({String valueText, String label, Color color})? hrtStatus;
    if (target != null) {
      for (final s in ctrl.engine.summaries) {
        if (s.groupId == target.groupId || s.name == target.groupId) {
          final rawVal = s.calibratedCurrent ?? s.current;
          final inTargetUnit =
              convertConcentration(rawVal, s.unit, target.unit);
          final zone = evaluateHrtTargetZone(inTargetUnit, target.bands);
          final (label, color) = switch (zone) {
            HrtTargetZone.below => (rp.zoneBelow, const Color(0xFF64748B)),
            HrtTargetZone.low => (rp.zoneLow, const Color(0xFF0EA5E9)),
            HrtTargetZone.mid => (rp.zoneMid, const Color(0xFF16A34A)),
            HrtTargetZone.high => (rp.zoneHigh, const Color(0xFFD97706)),
            HrtTargetZone.above => (rp.zoneAbove, const Color(0xFFDC2626)),
          };
          hrtStatus = (
            valueText: '${inTargetUnit.toStringAsFixed(1)} ${target.unit}',
            label: label,
            color: color,
          );
          break;
        }
      }
    }

    final groupOpts = buildLabGroupOptions(ctrl);
    final q = _labGroupSearch.trim().toLowerCase();
    final filteredGroups = q.isEmpty
        ? groupOpts.take(30).toList()
        : groupOpts
            .where(
              (g) =>
                  g.id.toLowerCase().contains(q) ||
                  g.label.toLowerCase().contains(q) ||
                  g.sub.toLowerCase().contains(q),
            )
            .take(40)
            .toList();

    final labs = ctrl.engine.labResults;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Posterior Model
        Text(
          rp.posteriorModel,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: scale.fontSm,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 8),
        VlSegmentedControl<CalibrationModelType>(
          value: model,
          surface: VlSegmentSurface.activity,
          fullWidth: true,
          options: [
            VlSegmentOption(
              value: CalibrationModelType.ratio,
              label: rp.modelRatio,
            ),
            VlSegmentOption(
              value: CalibrationModelType.ouKalman,
              label: rp.modelOuKalman,
            ),
          ],
          onChanged: (m) => ctrl.engine.setCalibrationModel(m),
        ),
        const SizedBox(height: 6),
        Text(
          model == CalibrationModelType.ouKalman
              ? rp.descOuKalman
              : rp.descRatio,
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.fontXs,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 14),

        // HRT Target Expectation Section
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
                  Text(
                    rp.hrtTargetTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (target != null)
                    VlButton(
                      size: VlButtonSize.xs,
                      variant: VlButtonVariant.ghost,
                      onPressed: () {
                        ctrl.prefs.resetHrtTargetBands(target.mode);
                        _lastSyncedMode = HrtTargetMode.none;
                        _syncHrtBandControllers(ctrl.prefs.activeHrtTarget);
                      },
                      child: Text(rp.hrtTargetReset),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              VlSegmentedControl<HrtTargetMode>(
                value: ctrl.prefs.hrtTargetMode,
                surface: VlSegmentSurface.surface,
                fullWidth: true,
                options: [
                  VlSegmentOption(
                    value: HrtTargetMode.none,
                    label: rp.hrtModeNone,
                  ),
                  VlSegmentOption(
                    value: HrtTargetMode.feminizing,
                    label: rp.hrtModeFeminizing,
                  ),
                  VlSegmentOption(
                    value: HrtTargetMode.masculinizing,
                    label: rp.hrtModeMasculinizing,
                  ),
                ],
                onChanged: (m) => ctrl.prefs.setHrtTargetMode(m),
              ),
              if (target != null) ...[
                if (hrtStatus != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border.all(color: t.dividerHairline),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          target.groupId,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontXs,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: t.bgActivity,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${hrtStatus.valueText} · ${hrtStatus.label}',
                            style: TextStyle(
                              color: hrtStatus.color,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                _HrtBandRow(
                  label: rp.bandLow,
                  accent: const Color(0xFF0EA5E9),
                  unit: target.unit,
                  minCtrl: _lowMinCtrl,
                  maxCtrl: _lowMaxCtrl,
                  onMinChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    lowMin: v,
                  ),
                  onMaxChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    lowMax: v,
                  ),
                ),
                const SizedBox(height: 6),
                _HrtBandRow(
                  label: rp.bandMid,
                  accent: const Color(0xFF16A34A),
                  unit: target.unit,
                  minCtrl: _midMinCtrl,
                  maxCtrl: _midMaxCtrl,
                  onMinChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    midMin: v,
                  ),
                  onMaxChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    midMax: v,
                  ),
                ),
                const SizedBox(height: 6),
                _HrtBandRow(
                  label: rp.bandHigh,
                  accent: const Color(0xFFD97706),
                  unit: target.unit,
                  minCtrl: _highMinCtrl,
                  maxCtrl: _highMaxCtrl,
                  onMinChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    highMin: v,
                  ),
                  onMaxChanged: (v) => ctrl.prefs.updateHrtTargetBands(
                    target.mode,
                    highMax: v,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Inline Lab Entry Form (Desktop/Dual)
        if (_showLabForm) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            color: t.bgActivity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _editingLabId != null
                      ? rp.labFormTitleEdit
                      : rp.labFormTitleAdd,
                  style: TextStyle(
                    color: t.secondary.text,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                VlDateTimePicker(
                  label: rp.labTimeLabel,
                  value: _labDateTime,
                  onChanged: (dt) => setState(() => _labDateTime = dt),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: VlInput(
                        controller: _concCtrl,
                        label: rp.concLabel,
                        placeholder: rp.concPlaceholder,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: VlSelect<String>(
                        label: rp.unitLabel,
                        value: _labUnit,
                        options: [
                          for (final u in kLabUnits)
                            VlSelectOption(value: u, label: u),
                        ],
                        onChanged: (u) => setState(() => _labUnit = u),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  rp.groupLabel,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                VlInput(
                  value: _labGroupSearch,
                  shape: VlInputShape.pill,
                  prefixIcon: 'search',
                  clearable: true,
                  placeholder: rp.groupSearchPlaceholder,
                  onChanged: (v) => setState(() => _labGroupSearch = v),
                ),
                const SizedBox(height: 6),
                Container(
                  constraints: const BoxConstraints(maxHeight: 164),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border.all(color: t.dividerHairline),
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      _DesktopGroupRow(
                        label: rp.allGroups,
                        active: _labGroupId.isEmpty,
                        onTap: () => setState(() => _labGroupId = ''),
                      ),
                      for (final opt in filteredGroups)
                        _DesktopGroupRow(
                          label: opt.label,
                          sub: opt.sub,
                          active: _labGroupId.toLowerCase() ==
                              opt.id.toLowerCase(),
                          onTap: () => setState(() {
                            _labGroupId = opt.id;
                            if (kLabUnits.contains(opt.defaultUnit)) {
                              _labUnit = opt.defaultUnit;
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                VlButton(
                  variant: VlButtonVariant.primary,
                  shape: VlButtonShape.morph,
                  block: true,
                  icon: 'check',
                  disabled: !_canSaveLab,
                  onPressed: () => _saveLab(ctrl),
                  child: Text(
                    _editingLabId != null ? rp.updateLabBtn : rp.saveLabBtn,
                  ),
                ),
              ],
            ),
          ),
        ],

        // Lab Results List
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              rp.labRecordsCount(labs.length),
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (labs.isNotEmpty)
              GestureDetector(
                onTap: () async {
                  await ctrl.engine.clearLabResults();
                  ctrl.toast.show(
                    rp.toasts.labsCleared,
                    tone: VlToastTone.info,
                  );
                },
                child: Text(
                  rp.clearLabsBtn,
                  style: TextStyle(
                    color: t.danger.text,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (labs.isEmpty)
          Text(
            rp.labsEmptyHint,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontSm,
              height: 1.55,
            ),
          )
        else
          for (final lab in labs)
            GestureDetector(
              onTap: () {
                if (widget.calibrationOnly) {
                  ctrl.workbench.openLabSheet(lab: lab, locale: loc);
                  return;
                }
                setState(() {
                  _editingLabId = lab.id;
                  _labDateTime = epochHoursToDateTime(lab.timeH);
                  _concCtrl.text = lab.concValue.toString();
                  _labUnit = kLabUnits.contains(lab.unit) ? lab.unit : 'pg/mL';
                  _labGroupId = lab.groupId;
                  _showLabForm = true;
                });
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(
                  color: t.bgActivity,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Container(width: 4, color: t.secondary.base),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${formatDoseAmount(lab.concValue)} ${lab.unit}',
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.fontMd,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.secondary.soft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      lab.groupId.isNotEmpty
                                          ? lab.groupId
                                          : rp.allGroups,
                                      style: TextStyle(
                                        color: t.secondary.text,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatEpochHours(lab.timeH),
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      VlIconButton(
                        icon: 'trash',
                        size: VlIconButtonSize.xs,
                        tone: VlIconButtonTone.danger,
                        surface: VlIconButtonSurface.transparent,
                        onPressed: () async {
                          await ctrl.engine.removeLabResult(lab.id);
                          ctrl.toast.show(
                            rp.toasts.labDeleted,
                            tone: VlToastTone.info,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildInspectorTab(
    BuildContext context,
    ValenceAppController ctrl,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
    final rp = ctrl.messages.rightPanel;
    final loc = ctrl.locale.locale;

    final doseId = ctrl.workbench.editingDoseId;
    DisplayDose? activeDose;
    if (doseId != null) {
      for (final d in ctrl.engine.doses) {
        if (d.doseId == doseId) {
          activeDose = d;
          break;
        }
      }
    }

    if (activeDose == null) {
      _syncedDoseId = null;
      return VlEmptyState(
        compact: true,
        shape: M3ShapeName.clover4,
        icon: 'sliders',
        title: rp.unselectedDoseTitle,
        description: rp.unselectedDoseDesc,
      );
    }

    final d = activeDose;
    if (_syncedDoseId != d.doseId) {
      _syncedDoseId = d.doseId;
      _confirmDeleteDose = false;
      _editAmountCtrl.text =
          double.parse(d.displayAmount.toStringAsFixed(4)).toString();
      _editRoute = d.routeOfAdministration.isNotEmpty
          ? d.routeOfAdministration
          : 'oral';
      _editExtras = d.extras ?? const DoseExtras();
      _editDateTime = DateTime.fromMillisecondsSinceEpoch(
        (d.timestamp * 1000.0).round(),
      );
    }

    final drug = ctrl.engine.getDrug(d.drugId);
    final routes = drug != null && drug.routes.isNotEmpty
        ? drug.routes
        : [RouteInfo(route: _editRoute, unit: d.displayUnit)];
    var activeUnit = d.displayUnit;
    for (final r in routes) {
      if (r.route == _editRoute) {
        activeUnit = r.unit;
        break;
      }
    }
    final isPatchRemove = _editRoute.toLowerCase() == 'patchremove';
    final rawAmt = double.tryParse(_editAmountCtrl.text.trim());
    final rLow = _editRoute.toLowerCase();
    final canSaveDose = isPatchRemove ||
        (rawAmt != null && rawAmt > 0) ||
        ((rLow == 'patchapply' || rLow == 'pellet') &&
            (_editExtras.releaseRateUgDay ?? 0) > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: t.bgActivity,
            border: Border(left: BorderSide(color: t.primary.base, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                resolveDisplayDrugName(
                  d.drugId,
                  d.drugName,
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
                d.drugId,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isPatchRemove) ...[
              Expanded(
                child: VlInput(
                  controller: _editAmountCtrl,
                  label: rp.doseAmountLabel(activeUnit),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: VlSelect<String>(
                label: rp.routeLabel,
                value: _editRoute,
                options: [
                  for (final r in routes)
                    VlSelectOption(
                      value: r.route,
                      label: getLocalizedRouteLabel(r.route, loc),
                    ),
                ],
                onChanged: (r) => setState(() => _editRoute = r),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DoseRouteExtrasFields(
          drug: drug,
          route: _editRoute,
          unit: activeUnit,
          extras: _editExtras,
          onChanged: (ex) => setState(() => _editExtras = ex),
        ),
        const SizedBox(height: 10),
        VlDateTimePicker(
          label: rp.doseTimeLabel,
          value: _editDateTime,
          onChanged: (dt) => setState(() => _editDateTime = dt),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 14,
              child: VlButton(
                variant: VlButtonVariant.primary,
                shape: VlButtonShape.morph,
                icon: 'check',
                disabled: !canSaveDose,
                onPressed: () async {
                  final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
                  final amt = isPatchRemove || rawAmt == null ? 0.0 : rawAmt;
                  final amountMg = isPatchRemove
                      ? 0.0
                      : doseToMg(amt, activeUnit, densityGPerMl: density, weightKg: ctrl.engine.weight);
                  await ctrl.engine.updateDose(
                    DoseRecord(
                      doseId: d.doseId,
                      drugId: d.drugId,
                      doseAmount: amountMg,
                      timestamp: dateTimeToEpochHours(_editDateTime),
                      route: _editRoute,
                      inputUnit: activeUnit,
                      extras: _editExtras,
                    ),
                  );
                  ctrl.toast.show(
                    rp.toasts.doseUpdated,
                    tone: VlToastTone.success,
                  );
                },
                child: Text(rp.saveChangesBtn),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 10,
              child: VlButton(
                variant: VlButtonVariant.danger,
                shape: VlButtonShape.morph,
                icon: 'trash',
                onPressed: () async {
                  if (!_confirmDeleteDose) {
                    setState(() => _confirmDeleteDose = true);
                    return;
                  }
                  await ctrl.engine.removeDose(d.doseId);
                  ctrl.workbench.clearEditingDose();
                  _confirmDeleteDose = false;
                  ctrl.toast.show(
                    rp.toasts.doseDeleted,
                    tone: VlToastTone.info,
                  );
                },
                child: Text(
                  _confirmDeleteDose ? rp.confirmDeleteBtn : rp.deleteBtn,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  bool get _canSaveLab {
    final c = double.tryParse(_concCtrl.text.trim());
    return c != null && c.isFinite && c > 0;
  }

  void _resetLabForm() {
    _editingLabId = null;
    _labDateTime = DateTime.now();
    _concCtrl.text = '';
    _labUnit = 'pg/mL';
    _labGroupId = '';
  }

  Future<void> _saveLab(ValenceAppController ctrl) async {
    if (!_canSaveLab) return;
    final isEdit = _editingLabId != null;
    final lab = LabResult(
      id: _editingLabId ?? generateUuid(),
      timeH: dateTimeToEpochHours(_labDateTime),
      concValue: double.parse(_concCtrl.text.trim()),
      unit: _labUnit,
      groupId: _labGroupId.trim(),
    );
    await ctrl.engine.addLabResult(lab);
    setState(() {
      _showLabForm = false;
      _resetLabForm();
    });
    final rp = ctrl.messages.rightPanel;
    ctrl.toast.show(
      isEdit ? rp.toasts.labUpdated : rp.toasts.labAdded,
      tone: VlToastTone.success,
    );
  }
}

class _HrtBandRow extends StatelessWidget {
  const _HrtBandRow({
    required this.label,
    required this.accent,
    required this.unit,
    required this.minCtrl,
    required this.maxCtrl,
    required this.onMinChanged,
    required this.onMaxChanged,
  });

  final String label;
  final Color accent;
  final String unit;
  final TextEditingController minCtrl;
  final TextEditingController maxCtrl;
  final ValueChanged<double> onMinChanged;
  final ValueChanged<double> onMaxChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              label,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: _CompactNumField(controller: minCtrl, onCommit: onMinChanged),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              '–',
              style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
            ),
          ),
          Expanded(
            child: _CompactNumField(controller: maxCtrl, onCommit: onMaxChanged),
          ),
          const SizedBox(width: 6),
          Text(
            unit,
            style: TextStyle(color: t.textMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _CompactNumField extends StatelessWidget {
  const _CompactNumField({
    required this.controller,
    required this.onCommit,
  });

  final TextEditingController controller;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: t.bgActivity,
        border: Border.all(color: t.dividerHairline),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: TextStyle(
          color: t.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
        ),
        onChanged: (raw) {
          final v = double.tryParse(raw.trim());
          if (v != null && v.isFinite && v >= 0) onCommit(v);
        },
      ),
    );
  }
}

class _DesktopGroupRow extends StatelessWidget {
  const _DesktopGroupRow({
    required this.label,
    this.sub,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String? sub;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(0, 7, 9, 7),
        decoration: BoxDecoration(
          color: active ? t.primary.soft : Colors.transparent,
          border: Border(bottom: BorderSide(color: t.dividerHairline)),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 18,
              color: active ? t.primary.base : Colors.transparent,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (sub != null) ...[
              const SizedBox(width: 6),
              Text(
                sub!,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
