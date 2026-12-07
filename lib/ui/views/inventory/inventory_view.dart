import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/inventory_store.dart';
import '../../../state/substance_colors_store.dart';
import '../../widgets/flat_ui.dart';

enum _InventoryFilter { all, low, expiring }

/// Sharp-corner Medication Inventory management view (`药物库存`).
/// Supports tracking stock counts/masses, per-unit strength, low-stock alerts,
/// expiry dates, estimated remaining days, quick restock, and auto-deduction.
class InventoryView extends StatefulWidget {
  const InventoryView({
    super.key,
    this.inSheet = false,
    this.inSidebar = false,
  });

  final bool inSheet;
  final bool inSidebar;

  @override
  State<InventoryView> createState() => _InventoryViewState();
}

class _InventoryViewState extends State<InventoryView> {
  _InventoryFilter _filter = _InventoryFilter.all;
  String _search = '';

  Future<void> _openEditor(
    BuildContext context,
    ValenceAppController ctrl, {
    InventoryItem? existing,
  }) async {
    final oi = ctrl.messages.onboardingInventory;
    final loc = ctrl.locale.locale;
    final visibleDrugs = [
      for (final d in ctrl.engine.allDrugs)
        if (ctrl.isDrugVisible(d)) d,
    ];
    String selectedDrugId = existing?.drugId ?? '';
    String selectedDrugName = existing?.drugName ?? '';
    String drugQuery = '';
    final qtyCtrl = TextEditingController(
      text: existing != null ? formatDoseAmount(existing.quantity) : '30',
    );
    final strengthCtrl = TextEditingController(
      text: existing?.amountPerUnitMg != null
          ? formatDoseAmount(existing!.amountPerUnitMg!)
          : '',
    );
    final thresholdCtrl = TextEditingController(
      text: existing != null && existing.lowStockThreshold > 0
          ? formatDoseAmount(existing.lowStockThreshold)
          : '5',
    );
    final expiryCtrl = TextEditingController(text: existing?.expiryDateIso ?? '');
    final noteCtrl = TextEditingController(text: existing?.batchNote ?? '');
    final unitOptions = [
      oi.inventoryUnitTablet,
      oi.inventoryUnitCapsule,
      oi.inventoryUnitVial,
      oi.inventoryUnitPatch,
      'mg',
      'mcg',
      'g',
      'mL',
    ];
    String unit = existing?.unit ?? unitOptions.first;
    if (!unitOptions.contains(unit)) unitOptions.insert(0, unit);
    bool autoDeduct = existing?.autoDeduct ?? true;

    final saved = await showVlDialog<bool>(
      context: context,
      title: existing != null ? oi.inventoryEditTitle : oi.inventoryAddTitle,
      maxWidth: 520,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (dlgCtx, setDlgState) {
            final t = dlgCtx.vl;
            final scale = dlgCtx.vlScale;
            final qLower = drugQuery.trim().toLowerCase();
            final matchedDrugs = visibleDrugs
                .where((d) => ctrl.engine.matchesDrugQuery(d, qLower))
                .take(8)
                .toList();

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _FieldLabel(oi.inventoryPickDrugLabel),
                  if (selectedDrugId.isNotEmpty) ...[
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
                                selectedDrugId,
                                selectedDrugName,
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
                            onPressed: () => setDlgState(() {
                              selectedDrugId = '';
                              selectedDrugName = '';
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
                    onChanged: (v) => setDlgState(() => drugQuery = v),
                  ),
                  if (drugQuery.trim().isNotEmpty ||
                      selectedDrugId.isEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      color: t.bgBase,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < matchedDrugs.length; i++) ...[
                            if (i > 0)
                              Container(height: 1, color: t.dividerHairline),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setDlgState(() {
                                selectedDrugId = matchedDrugs[i].drugId;
                                selectedDrugName = matchedDrugs[i].name;
                                drugQuery = '';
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
                              controller: qtyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                              value: unit,
                              options: [
                                for (final u in unitOptions)
                                  VlSelectOption(value: u, label: u),
                              ],
                              onChanged: (next) =>
                                  setDlgState(() => unit = next),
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
                    controller: strengthCtrl,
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
                              controller: thresholdCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                              controller: expiryCtrl,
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
                    controller: noteCtrl,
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
                        value: autoDeduct,
                        onChanged: (v) => setDlgState(() => autoDeduct = v),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
      footerBuilder: (dlgCtx) => Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 6,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(ctrl.messages.settings.cancelBtn),
          ),
          VlButton(
            key: const ValueKey('inventory-save-btn'),
            variant: VlButtonVariant.primary,
            icon: 'check',
            onPressed: () {
              final qty = double.tryParse(qtyCtrl.text.trim()) ?? -1;
              if (qty < 0) return;
              final finalDrugId = selectedDrugId.isNotEmpty
                  ? selectedDrugId
                  : (visibleDrugs.isNotEmpty ? visibleDrugs.first.drugId : '');
              final finalDrugName = selectedDrugName.isNotEmpty
                  ? selectedDrugName
                  : (visibleDrugs.isNotEmpty ? visibleDrugs.first.name : drugQuery.trim());
              if (finalDrugId.isEmpty && finalDrugName.isEmpty) return;
              final strength = double.tryParse(strengthCtrl.text.trim());
              final threshold = double.tryParse(thresholdCtrl.text.trim()) ?? 0;
              final exp = expiryCtrl.text.trim();
              final item = InventoryItem(
                id: existing?.id ?? generateUuid(),
                drugId: finalDrugId,
                drugName: finalDrugName,
                quantity: qty,
                unit: unit,
                amountPerUnitMg: (strength != null && strength > 0)
                    ? strength
                    : null,
                lowStockThreshold: threshold > 0 ? threshold : 0,
                expiryDateIso: exp.isNotEmpty ? exp : null,
                batchNote: noteCtrl.text.trim(),
                autoDeduct: autoDeduct,
                updatedAt: DateTime.now().toIso8601String(),
              );
              unawaited(ctrl.inventory.saveItem(item));
              Navigator.of(dlgCtx).pop(true);
            },
            child: Text(oi.inventorySaveBtn),
          ),
        ],
      ),
    );

    qtyCtrl.dispose();
    strengthCtrl.dispose();
    thresholdCtrl.dispose();
    expiryCtrl.dispose();
    noteCtrl.dispose();

    if (saved == true && mounted) {
      ctrl.toast.show(oi.inventorySavedToast, tone: VlToastTone.success);
    }
  }

  Future<void> _openRestockDialog(
    BuildContext context,
    ValenceAppController ctrl,
    InventoryItem item,
  ) async {
    final oi = ctrl.messages.onboardingInventory;
    final amountCtrl = TextEditingController(text: '30');
    final ok = await showVlDialog<bool>(
      context: context,
      title: oi.inventoryRestockTitle,
      maxWidth: 380,
      builder: (dlgCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FieldLabel('${oi.inventoryRestockAmountLabel} (${item.unit})'),
          VlInput(
            key: const ValueKey('inventory-restock-input'),
            controller: amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      ),
      footerBuilder: (dlgCtx) => Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(ctrl.messages.settings.cancelBtn),
          ),
          VlButton(
            key: const ValueKey('inventory-restock-confirm-btn'),
            variant: VlButtonVariant.primary,
            icon: 'plus',
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              unawaited(ctrl.inventory.restockItem(item.id, amt));
              Navigator.of(dlgCtx).pop(true);
            },
            child: Text(oi.inventoryRestockBtn),
          ),
        ],
      ),
    );
    amountCtrl.dispose();
    if (ok == true && mounted) {
      ctrl.toast.show(oi.inventoryRestockedToast, tone: VlToastTone.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.inventory,
        ctrl.engine,
        ctrl.prefs,
        ctrl.colors,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final oi = ctrl.messages.onboardingInventory;
        final loc = ctrl.locale.locale;
        final now = DateTime.now();
        final allItems = ctrl.inventory.items;
        final lowCount = ctrl.inventory.lowStockItems.length;
        final expCount = ctrl.inventory.expiringItems(now).length;

        final q = _search.trim().toLowerCase();
        final filtered = [
          for (final item in allItems)
            if ((_filter == _InventoryFilter.all ||
                    (_filter == _InventoryFilter.low && item.isLowStock) ||
                    (_filter == _InventoryFilter.expiring &&
                        (item.isExpired(now) || item.isExpiringSoon(now)))) &&
                (q.isEmpty ||
                    resolveDisplayDrugName(
                      item.drugId,
                      item.drugName,
                      ctrl.engine.allDrugs,
                      loc,
                    ).toLowerCase().contains(q) ||
                    item.drugName.toLowerCase().contains(q) ||
                    item.batchNote.toLowerCase().contains(q)))
              item,
        ];

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet && !widget.inSidebar) ...[
              Row(
                children: [
                  Expanded(child: WorkspaceViewHeader(title: oi.inventoryTitle)),
                  VlButton(
                    key: const ValueKey('inventory-add-btn'),
                    variant: VlButtonVariant.primary,
                    size: VlButtonSize.sm,
                    icon: 'plus',
                    onPressed: () => unawaited(_openEditor(context, ctrl)),
                    child: Text(oi.inventoryAddBtn),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Text(
              oi.inventorySubtitle,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontSm,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),

            // 3 sharp KPI tiles
            Row(
              children: [
                Expanded(
                  child: _SharpKpiTile(
                    label: oi.inventoryTotalItems,
                    value: '${allItems.length}',
                    accent: t.primary.base,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SharpKpiTile(
                    label: oi.inventoryLowStockCount,
                    value: '$lowCount',
                    accent: lowCount > 0 ? t.warning.base : t.dividerStrong,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SharpKpiTile(
                    label: oi.inventoryExpiringCount,
                    value: '$expCount',
                    accent: expCount > 0 ? t.danger.base : t.dividerStrong,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Global auto-deduct toggle + Add button row
            Container(
              color: t.bgSurface,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      oi.autoDeductTitle,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  VlSwitch(
                    key: const ValueKey('inventory-global-auto-deduct-switch'),
                    value: ctrl.prefs.inventoryAutoDeduct,
                    onChanged: ctrl.prefs.setInventoryAutoDeduct,
                  ),
                ],
              ),
            ),
            if (widget.inSheet || widget.inSidebar) ...[
              const SizedBox(height: 10),
              VlButton(
                key: const ValueKey('inventory-add-btn'),
                variant: VlButtonVariant.primary,
                size: VlButtonSize.md,
                block: true,
                icon: 'plus',
                onPressed: () => unawaited(_openEditor(context, ctrl)),
                child: Text(oi.inventoryAddBtn),
              ),
            ],
            const SizedBox(height: 12),

            // Filter + search
            VlSegmentedControl<_InventoryFilter>(
              value: _filter,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(
                  value: _InventoryFilter.all,
                  label: oi.inventoryFilterAll,
                ),
                VlSegmentOption(
                  value: _InventoryFilter.low,
                  label: oi.inventoryFilterLow,
                ),
                VlSegmentOption(
                  value: _InventoryFilter.expiring,
                  label: oi.inventoryFilterExpiring,
                ),
              ],
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 8),
            VlInput(
              shape: VlInputShape.pill,
              prefixIcon: 'search',
              clearable: true,
              placeholder: oi.inventorySearchHint,
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 12),

            if (filtered.isEmpty)
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: VlEmptyState(
                  compact: true,
                  icon: 'archive',
                  title: oi.inventoryEmptyTitle,
                  description: oi.inventoryEmptyDesc,
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < filtered.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _InventoryItemCard(
                      key: ValueKey('inventory-item-${filtered[i].id}'),
                      ctrl: ctrl,
                      item: filtered[i],
                      now: now,
                      onAdjust: (delta) => unawaited(
                        ctrl.inventory.adjustQuantity(filtered[i].id, delta),
                      ),
                      onRestock: () =>
                          unawaited(_openRestockDialog(context, ctrl, filtered[i])),
                      onEdit: () => unawaited(
                        _openEditor(context, ctrl, existing: filtered[i]),
                      ),
                      onDelete: () {
                        unawaited(ctrl.inventory.deleteItem(filtered[i].id));
                        ctrl.toast.show(
                          oi.inventoryDeletedToast,
                          tone: VlToastTone.info,
                        );
                      },
                    ),
                  ],
                ],
              ),
          ],
        );

        if (!widget.inSidebar) return content;

        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: oi.inventoryTitle),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    10,
                    scale.panePad,
                    20,
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SharpKpiTile extends StatelessWidget {
  const _SharpKpiTile({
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
      color: t.bgSurface,
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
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
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _InventoryItemCard extends StatelessWidget {
  const _InventoryItemCard({
    super.key,
    required this.ctrl,
    required this.item,
    required this.now,
    required this.onAdjust,
    required this.onRestock,
    required this.onEdit,
    required this.onDelete,
  });

  final ValenceAppController ctrl;
  final InventoryItem item;
  final DateTime now;
  final ValueChanged<double> onAdjust;
  final VoidCallback onRestock;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final oi = ctrl.messages.onboardingInventory;
    final loc = ctrl.locale.locale;
    final drug = ctrl.engine.getDrug(item.drugId);
    final name = resolveDisplayDrugName(
      item.drugId,
      item.drugName,
      ctrl.engine.allDrugs,
      loc,
    );
    final colorKey = resolveSubstanceColorKey(
      groupId: drug?.groupId,
      drugId: item.drugId,
      name: item.drugName,
    );
    final accent = item.isExpired(now)
        ? t.danger.base
        : (item.isLowStock
              ? t.warning.base
              : ctrl.colors.getSubstanceFlutterColor(colorKey));

    final daysLeft = ctrl.inventory.estimatedDaysRemaining(
      item,
      ctrl.engine.plans,
      ctrl.engine.doses,
      weightKg: ctrl.engine.weight,
      now: now,
    );
    final totalMg = item.totalMgEquivalent;
    final ratio = item.lowStockThreshold > 0
        ? (item.quantity / (item.lowStockThreshold * 3.0)).clamp(0.0, 1.0)
        : (item.quantity > 0 ? 1.0 : 0.0);

    return Container(
      color: t.bgSurface,
      padding: const EdgeInsets.fromLTRB(13, 11, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${formatDoseAmount(item.quantity)} ${item.unit}',
                style: TextStyle(
                  color: item.isLowStock ? t.warning.text : t.textPrimary,
                  fontSize: scale.fontMd,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 4,
            child: ColoredBox(
              color: t.bgChip,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: ratio,
                  heightFactor: 1.0,
                  child: ColoredBox(color: accent),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (item.isLowStock)
                _SharpTag(
                  oi.inventoryLowStockBadge,
                  bg: t.warning.soft,
                  fg: t.warning.text,
                ),
              if (item.isExpired(now))
                _SharpTag(
                  oi.inventoryExpiredBadge,
                  bg: t.danger.soft,
                  fg: t.danger.text,
                )
              else if (item.isExpiringSoon(now))
                _SharpTag(
                  '${oi.inventoryExpiringSoonBadge} · ${item.expiryDateIso}',
                  bg: t.warning.soft,
                  fg: t.warning.text,
                )
              else if (item.expiryDateIso != null)
                _SharpTag(
                  item.expiryDateIso!,
                  bg: t.bgChip,
                  fg: t.textSecondary,
                ),
              if (daysLeft != null)
                _SharpTag(
                  oi.inventoryDaysLeft(daysLeft),
                  bg: t.secondary.soft,
                  fg: t.secondary.text,
                ),
              if (totalMg != null && item.unit.toLowerCase() != 'mg')
                _SharpTag(
                  oi.inventoryTotalMass('${formatDoseAmount(totalMg)} mg'),
                  bg: t.bgChip,
                  fg: t.textSecondary,
                ),
            ],
          ),
          if (item.batchNote.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              item.batchNote,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VlIconButton(
                key: ValueKey('inventory-dec-${item.id}'),
                icon: 'minus',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.neutral,
                onPressed: () => onAdjust(-1),
              ),
              VlIconButton(
                key: ValueKey('inventory-inc-${item.id}'),
                icon: 'plus',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.neutral,
                onPressed: () => onAdjust(1),
              ),
              VlButton(
                key: ValueKey('inventory-restock-${item.id}'),
                size: VlButtonSize.sm,
                variant: VlButtonVariant.secondary,
                onPressed: onRestock,
                child: Text(oi.inventoryRestockBtn),
              ),
              VlIconButton(
                icon: 'edit',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.neutral,
                onPressed: onEdit,
              ),
              VlIconButton(
                key: ValueKey('inventory-del-${item.id}'),
                icon: 'trash',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.danger,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SharpTag extends StatelessWidget {
  const _SharpTag(this.label, {required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: bg,
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: context.vlScale.fontXs,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Flat borderless sharp-corner Medication Inventory shortcut card placed at the
/// top of Medication Planning (mobile & desktop) to open [InventoryView] as a
/// pushed page or workspace tab.
class InventoryShortcutCard extends StatelessWidget {
  const InventoryShortcutCard({super.key, required this.bg});

  final Color bg;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.locale, ctrl.inventory]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final oi = ctrl.messages.onboardingInventory;
        final invTotal = ctrl.inventory.items.length;
        final invLow = ctrl.inventory.lowStockItems.length;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ctrl.workbench.openInventoryPage(ctrl.locale.locale),
          child: Container(
            color: bg,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  color: (invLow > 0 ? t.warning.base : t.primary.base)
                      .withValues(alpha: 0.14),
                  child: Center(
                    child: VlIcon(
                      'archive',
                      size: 16,
                      color: invLow > 0 ? t.warning.text : t.primary.text,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        oi.inventoryTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.fontMd,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        it.inventoryShortcutDesc(invTotal, invLow),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: invLow > 0 ? t.warning.text : t.textSecondary,
                          fontSize: scale.fontXs,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                VlIcon('chevron-right', size: 13, color: t.textMuted),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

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
