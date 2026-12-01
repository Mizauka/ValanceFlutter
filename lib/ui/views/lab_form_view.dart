import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../panels/right_panel.dart';

class LabFormView extends StatefulWidget {
  const LabFormView({super.key});

  @override
  State<LabFormView> createState() => _LabFormViewState();
}

class _LabFormViewState extends State<LabFormView> {
  String? _editingId;
  DateTime _dateTime = DateTime.now();
  final TextEditingController _concCtrl = TextEditingController();
  String _unit = 'pg/mL';
  String _groupId = '';
  bool _confirmDelete = false;
  LabResult? _lastSyncedLab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = ValenceScope.of(context);
    final lab = ctrl.workbench.editingLab;
    if (!identical(_lastSyncedLab, lab)) {
      _lastSyncedLab = lab;
      _confirmDelete = false;
      if (lab != null) {
        _editingId = lab.id;
        _dateTime = epochHoursToDateTime(lab.timeH);
        _concCtrl.text = lab.concValue.toString();
        _unit = kLabUnits.contains(lab.unit) ? lab.unit : 'pg/mL';
        _groupId = lab.groupId;
      } else {
        _editingId = null;
        _dateTime = DateTime.now();
        _concCtrl.text = '';
        _unit = 'pg/mL';
        _groupId = '';
      }
    }
  }

  @override
  void dispose() {
    _concCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final rp = ctrl.messages.rightPanel;
    final t = context.vl;
    final scale = context.vlScale;

    final groupOpts = buildLabGroupOptions(ctrl);
    var selectedDisplay = rp.allGroups;
    if (_groupId.isNotEmpty) {
      final hit = groupOpts
          .where((g) => g.id.toLowerCase() == _groupId.toLowerCase())
          .firstOrNull;
      selectedDisplay = hit != null ? hit.label : _groupId;
    }

    final concVal = double.tryParse(_concCtrl.text.trim());
    final canSave = concVal != null && concVal.isFinite && concVal > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VlDateTimePicker(
          label: rp.labTimeLabel,
          value: _dateTime,
          onChanged: (dt) => setState(() => _dateTime = dt),
        ),
        const SizedBox(height: 12),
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
            const SizedBox(width: 10),
            Expanded(
              child: VlSelect<String>(
                label: rp.unitLabel,
                value: _unit,
                options: [
                  for (final u in kLabUnits) VlSelectOption(value: u, label: u),
                ],
                onChanged: (u) => setState(() => _unit = u),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          rp.groupLabel,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        VlButton(
          variant: VlButtonVariant.outline,
          shape: VlButtonShape.morph,
          block: true,
          iconRight: 'chevron-right',
          onPressed: () => _openGroupDialog(context, ctrl, groupOpts),
          child: Text(selectedDisplay),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (_editingId != null) ...[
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
                    await ctrl.engine.removeLabResult(_editingId!);
                    ctrl.workbench.clearEditingLab();
                    ctrl.toast.show(
                      rp.toasts.labDeleted,
                      tone: VlToastTone.info,
                    );
                    ctrl.workbench.closeMobileSheet();
                  },
                  child: Text(
                    _confirmDelete ? rp.confirmDeleteBtn : rp.deleteBtn,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              flex: 16,
              child: VlButton(
                variant: VlButtonVariant.primary,
                shape: VlButtonShape.morph,
                icon: 'check',
                disabled: !canSave,
                onPressed: () async {
                  final lab = LabResult(
                    id: _editingId ?? generateUuid(),
                    timeH: dateTimeToEpochHours(_dateTime),
                    concValue: concVal!,
                    unit: _unit,
                    groupId: _groupId.trim(),
                  );
                  final isEdit = _editingId != null;
                  await ctrl.engine.addLabResult(lab);
                  ctrl.workbench.clearEditingLab();
                  ctrl.toast.show(
                    isEdit ? rp.toasts.labUpdated : rp.toasts.labAdded,
                    tone: VlToastTone.success,
                  );
                  ctrl.workbench.closeMobileSheet();
                },
                child: Text(
                  _editingId != null ? rp.updateLabBtn : rp.saveLabBtn,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openGroupDialog(
    BuildContext context,
    ValenceAppController ctrl,
    List<LabGroupOption> groupOpts,
  ) async {
    final rp = ctrl.messages.rightPanel;
    var search = '';

    await showVlDialog<void>(
      context: context,
      title: rp.groupDialogTitle,
      maxWidth: 440,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setS) {
          final t = dlgCtx.vl;

          final q = search.trim().toLowerCase();
          final filtered = q.isEmpty
              ? groupOpts.take(60).toList()
              : groupOpts
                    .where(
                      (g) =>
                          g.id.toLowerCase().contains(q) ||
                          g.label.toLowerCase().contains(q) ||
                          g.sub.toLowerCase().contains(q),
                    )
                    .take(80)
                    .toList();

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                value: search,
                shape: VlInputShape.pill,
                prefixIcon: 'search',
                clearable: true,
                placeholder: rp.groupSearchPlaceholder,
                onChanged: (v) => setS(() => search = v),
              ),
              const SizedBox(height: 10),
              Container(
                height: 310,
                decoration: BoxDecoration(
                  color: t.bgBase,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: ListView(
                  children: [
                    _DialogGroupRow(
                      label: rp.allGroups,
                      active: _groupId.isEmpty,
                      onTap: () {
                        setState(() => _groupId = '');
                        Navigator.of(dlgCtx).pop();
                      },
                    ),
                    for (final opt in filtered)
                      _DialogGroupRow(
                        label: opt.label,
                        sub: opt.sub,
                        active: _groupId.toLowerCase() == opt.id.toLowerCase(),
                        onTap: () {
                          setState(() {
                            _groupId = opt.id;
                            if (kLabUnits.contains(opt.defaultUnit)) {
                              _unit = opt.defaultUnit;
                            }
                          });
                          Navigator.of(dlgCtx).pop();
                        },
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

class _DialogGroupRow extends StatelessWidget {
  const _DialogGroupRow({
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
        padding: const EdgeInsets.fromLTRB(0, 9, 12, 9),
        decoration: BoxDecoration(
          color: active ? t.primary.soft : Colors.transparent,
          border: Border(bottom: BorderSide(color: t.dividerHairline)),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 20,
              color: active ? t.primary.base : Colors.transparent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontMd,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (sub != null) ...[
              const SizedBox(width: 8),
              Text(
                sub!,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
