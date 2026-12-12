part of 'inventory_view.dart';

class _InventoryEditorDialogBody extends StatefulWidget {
  const _InventoryEditorDialogBody({
    required this.ctrl,
    this.existing,
  });

  final ValenceAppController ctrl;
  final InventoryItem? existing;

  @override
  State<_InventoryEditorDialogBody> createState() =>
      _InventoryEditorDialogBodyState();
}

class _InventoryEditorDialogBodyState
    extends State<_InventoryEditorDialogBody> {
  late final List<DrugRecord> _visibleDrugs;
  late final List<String> _unitOptions;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _strengthCtrl;
  late final TextEditingController _thresholdCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _noteCtrl;

  late String _selectedDrugId;
  late String _selectedDrugName;
  String _drugQuery = '';
  late String _unit;
  late bool _autoDeduct;

  @override
  void initState() {
    super.initState();
    final ctrl = widget.ctrl;
    final existing = widget.existing;
    final oi = ctrl.messages.onboardingInventory;
    _visibleDrugs = [
      for (final d in ctrl.engine.allDrugs)
        if (ctrl.isDrugVisible(d)) d,
    ];
    _selectedDrugId = existing?.drugId ?? '';
    _selectedDrugName = existing?.drugName ?? '';
    _qtyCtrl = TextEditingController(
      text: existing != null ? formatDoseAmount(existing.quantity) : '30',
    );
    _strengthCtrl = TextEditingController(
      text: existing?.amountPerUnitMg != null
          ? formatDoseAmount(existing!.amountPerUnitMg!)
          : '',
    );
    _thresholdCtrl = TextEditingController(
      text: existing != null && existing.lowStockThreshold > 0
          ? formatDoseAmount(existing.lowStockThreshold)
          : '5',
    );
    _expiryCtrl = TextEditingController(text: existing?.expiryDateIso ?? '');
    _noteCtrl = TextEditingController(text: existing?.batchNote ?? '');
    _unitOptions = [
      oi.inventoryUnitTablet,
      oi.inventoryUnitCapsule,
      oi.inventoryUnitVial,
      oi.inventoryUnitPatch,
      'mg',
      'mcg',
      'g',
      'mL',
    ];
    _unit = existing?.unit ?? _unitOptions.first;
    if (!_unitOptions.contains(_unit)) _unitOptions.insert(0, _unit);
    _autoDeduct = existing?.autoDeduct ?? true;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _strengthCtrl.dispose();
    _thresholdCtrl.dispose();
    _expiryCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? -1;
    if (qty < 0) return;
    final finalDrugId = _selectedDrugId.isNotEmpty
        ? _selectedDrugId
        : (_visibleDrugs.isNotEmpty ? _visibleDrugs.first.drugId : '');
    final finalDrugName = _selectedDrugName.isNotEmpty
        ? _selectedDrugName
        : (_visibleDrugs.isNotEmpty
              ? _visibleDrugs.first.name
              : _drugQuery.trim());
    if (finalDrugId.isEmpty && finalDrugName.isEmpty) return;
    final strength = double.tryParse(_strengthCtrl.text.trim());
    final threshold = double.tryParse(_thresholdCtrl.text.trim()) ?? 0;
    final exp = _expiryCtrl.text.trim();
    final item = InventoryItem(
      id: widget.existing?.id ?? generateUuid(),
      drugId: finalDrugId,
      drugName: finalDrugName,
      quantity: qty,
      unit: _unit,
      amountPerUnitMg: (strength != null && strength > 0) ? strength : null,
      lowStockThreshold: threshold > 0 ? threshold : 0,
      expiryDateIso: exp.isNotEmpty ? exp : null,
      batchNote: _noteCtrl.text.trim(),
      autoDeduct: _autoDeduct,
      updatedAt: DateTime.now().toIso8601String(),
    );
    unawaited(widget.ctrl.inventory.saveItem(item));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final oi = ctrl.messages.onboardingInventory;
    final loc = ctrl.locale.locale;
    final t = context.vl;
    final scale = context.vlScale;
    final qLower = _drugQuery.trim().toLowerCase();
    final matchedDrugs = _visibleDrugs
        .where((d) => ctrl.engine.matchesDrugQuery(d, qLower))
        .take(8)
        .toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FieldLabel(oi.inventoryPickDrugLabel),
          if (_selectedDrugId.isNotEmpty) ...[
            Container(
              color: t.primary.soft,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      resolveDisplayDrugName(
                        _selectedDrugId,
                        _selectedDrugName,
                        ctrl.engine.allDrugs,
                        loc,
                      ),
                      style: TextStyle(
                        color: t.primary.text,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  VlIconButton(
                    icon: 'close',
                    size: VlIconButtonSize.sm,
                    onPressed: () => setState(() {
                      _selectedDrugId = '';
                      _selectedDrugName = '';
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          VlInput(
            key: const ValueKey('inventory-drug-search-input'),
            placeholder: oi.inventoryPickDrugHint,
            onChanged: (v) => setState(() => _drugQuery = v),
          ),
          if (_drugQuery.trim().isNotEmpty || _selectedDrugId.isEmpty) ...[
            const SizedBox(height: 6),
            Container(
              color: t.bgBase,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < matchedDrugs.length; i++) ...[
                    if (i > 0) Container(height: 1, color: t.dividerHairline),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _selectedDrugId = matchedDrugs[i].drugId;
                        _selectedDrugName = matchedDrugs[i].name;
                        _drugQuery = '';
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Text(
                          getDrugPrimaryName(matchedDrugs[i], loc),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldLabel(oi.inventoryQuantityLabel),
                    VlInput(
                      key: const ValueKey('inventory-qty-input'),
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldLabel(oi.inventoryUnitLabel),
                    VlSelect<String>(
                      value: _unit,
                      options: [
                        for (final u in _unitOptions)
                          VlSelectOption(value: u, label: u),
                      ],
                      onChanged: (next) => setState(() => _unit = next),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FieldLabel(oi.inventoryStrengthLabel),
          VlInput(
            key: const ValueKey('inventory-strength-input'),
            controller: _strengthCtrl,
            placeholder: oi.inventoryStrengthHint,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldLabel(oi.inventoryThresholdLabel),
                    VlInput(
                      key: const ValueKey('inventory-threshold-input'),
                      controller: _thresholdCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldLabel(oi.inventoryExpiryLabel),
                    VlInput(
                      key: const ValueKey('inventory-expiry-input'),
                      controller: _expiryCtrl,
                      placeholder: oi.inventoryExpiryHint,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FieldLabel(oi.inventoryNoteLabel),
          VlInput(
            key: const ValueKey('inventory-note-input'),
            controller: _noteCtrl,
            placeholder: oi.inventoryNoteHint,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  oi.inventoryItemAutoDeductLabel,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              VlSwitch(
                value: _autoDeduct,
                onChanged: (v) => setState(() => _autoDeduct = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 6,
            children: [
              VlButton(
                variant: VlButtonVariant.neutral,
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(ctrl.messages.settings.cancelBtn),
              ),
              VlButton(
                key: const ValueKey('inventory-save-btn'),
                variant: VlButtonVariant.primary,
                icon: 'check',
                onPressed: _save,
                child: Text(oi.inventorySaveBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InventoryRestockDialogBody extends StatefulWidget {
  const _InventoryRestockDialogBody({
    required this.ctrl,
    required this.item,
  });

  final ValenceAppController ctrl;
  final InventoryItem item;

  @override
  State<_InventoryRestockDialogBody> createState() =>
      _InventoryRestockDialogBodyState();
}

class _InventoryRestockDialogBodyState
    extends State<_InventoryRestockDialogBody> {
  final TextEditingController _amountCtrl = TextEditingController(text: '30');

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amt <= 0) return;
    unawaited(widget.ctrl.inventory.restockItem(widget.item.id, amt));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final oi = ctrl.messages.onboardingInventory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FieldLabel('${oi.inventoryRestockAmountLabel} (${widget.item.unit})'),
        VlInput(
          key: const ValueKey('inventory-restock-input'),
          controller: _amountCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _confirm(),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            VlButton(
              variant: VlButtonVariant.neutral,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(ctrl.messages.settings.cancelBtn),
            ),
            VlButton(
              key: const ValueKey('inventory-restock-confirm-btn'),
              variant: VlButtonVariant.primary,
              icon: 'plus',
              onPressed: _confirm,
              child: Text(oi.inventoryRestockBtn),
            ),
          ],
        ),
      ],
    );
  }
}
