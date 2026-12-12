import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/index.dart';
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import 'engine_store.dart' show DisplayDose;
import 'legacy_prefs_migration.dart';

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.drugId,
    required this.drugName,
    required this.quantity,
    required this.unit,
    this.amountPerUnitMg,
    this.lowStockThreshold = 0.0,
    this.expiryDateIso,
    this.batchNote = '',
    this.autoDeduct = true,
    required this.updatedAt,
  });

  final String id;
  final String drugId;
  final String drugName;
  final double quantity;
  final String unit;
  final double? amountPerUnitMg;
  final double lowStockThreshold;
  final String? expiryDateIso;
  final String batchNote;
  final bool autoDeduct;
  final String updatedAt;

  bool get isLowStock =>
      lowStockThreshold > 0 && quantity <= lowStockThreshold + 1e-9;

  double? get totalMgEquivalent {
    final u = unit.trim().toLowerCase();
    if (u == 'mg') return quantity;
    if (u == 'mcg' || u == 'µg' || u == 'ug') return quantity / 1000.0;
    if (u == 'g') return quantity * 1000.0;
    if (amountPerUnitMg != null && amountPerUnitMg! > 0) {
      return quantity * amountPerUnitMg!;
    }
    return null;
  }

  DateTime? get parsedExpiryDate {
    final raw = expiryDateIso?.trim();
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  int? expiryDaysRemaining(DateTime now) {
    final exp = parsedExpiryDate;
    if (exp == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return exp.difference(today).inDays;
  }

  bool isExpired(DateTime now) {
    final days = expiryDaysRemaining(now);
    return days != null && days < 0;
  }

  bool isExpiringSoon(DateTime now, {int withinDays = 30}) {
    final days = expiryDaysRemaining(now);
    return days != null && days >= 0 && days <= withinDays;
  }

  InventoryItem copyWith({
    String? id,
    String? drugId,
    String? drugName,
    double? quantity,
    String? unit,
    double? amountPerUnitMg,
    bool clearAmountPerUnitMg = false,
    double? lowStockThreshold,
    String? expiryDateIso,
    bool clearExpiryDateIso = false,
    String? batchNote,
    bool? autoDeduct,
    String? updatedAt,
  }) => InventoryItem(
    id: id ?? this.id,
    drugId: drugId ?? this.drugId,
    drugName: drugName ?? this.drugName,
    quantity: quantity ?? this.quantity,
    unit: unit ?? this.unit,
    amountPerUnitMg: clearAmountPerUnitMg
        ? null
        : (amountPerUnitMg ?? this.amountPerUnitMg),
    lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
    expiryDateIso: clearExpiryDateIso
        ? null
        : (expiryDateIso ?? this.expiryDateIso),
    batchNote: batchNote ?? this.batchNote,
    autoDeduct: autoDeduct ?? this.autoDeduct,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    final rawStrength = (json['amount_per_unit_mg'] as num?)?.toDouble();
    final rawExpiry = json['expiry_date']?.toString().trim();
    return InventoryItem(
      id: json['id']?.toString() ?? generateUuid(),
      drugId: json['drug_id']?.toString() ?? '',
      drugName: json['drug_name']?.toString() ?? '',
      quantity: math.max(0.0, (json['quantity'] as num?)?.toDouble() ?? 0.0),
      unit: (json['unit']?.toString().trim().isNotEmpty == true)
          ? json['unit'].toString().trim()
          : 'mg',
      amountPerUnitMg:
          (rawStrength != null && rawStrength.isFinite && rawStrength > 0)
          ? rawStrength
          : null,
      lowStockThreshold: math.max(
        0.0,
        (json['low_stock_threshold'] as num?)?.toDouble() ?? 0.0,
      ),
      expiryDateIso: (rawExpiry != null && rawExpiry.isNotEmpty)
          ? rawExpiry
          : null,
      batchNote: json['batch_note']?.toString() ?? '',
      autoDeduct: json['auto_deduct'] != false,
      updatedAt:
          json['updated_at']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'drug_id': drugId,
    'drug_name': drugName,
    'quantity': quantity,
    'unit': unit,
    if (amountPerUnitMg != null) 'amount_per_unit_mg': amountPerUnitMg,
    'low_stock_threshold': lowStockThreshold,
    if (expiryDateIso != null && expiryDateIso!.isNotEmpty)
      'expiry_date': expiryDateIso,
    if (batchNote.isNotEmpty) 'batch_note': batchNote,
    'auto_deduct': autoDeduct,
    'updated_at': updatedAt,
  };
}

class InventoryDeductionResult {
  const InventoryDeductionResult({
    required this.item,
    required this.deductedAmount,
    required this.remainingQuantity,
    required this.triggeredLowStock,
  });

  final InventoryItem item;
  final double deductedAmount;
  final double remainingQuantity;
  final bool triggeredLowStock;
}

class InventoryStore extends ChangeNotifier {
  static const String storageKey = 'valence-inventory-v1';

  ValenceDatabase? _db;
  bool _ownsDb = false;
  List<InventoryItem> _items = const [];

  List<InventoryItem> get items => _items;
  bool get isEmpty => _items.isEmpty;

  List<InventoryItem> get lowStockItems =>
      _items.where((i) => i.isLowStock).toList(growable: false);

  List<InventoryItem> expiringItems(DateTime now) => _items
      .where((i) => i.isExpired(now) || i.isExpiringSoon(now))
      .toList(growable: false);

  InventoryItem? itemForDrug(String drugId) {
    for (final item in _items) {
      if (item.drugId == drugId) return item;
    }
    return null;
  }

  void resetForLock() {
    _items = const [];
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    notifyListeners();
  }

  Future<void> init([
    SharedPreferences? prefs,
    ValenceDatabase? database,
  ]) async {
    if (database != null) {
      _db = database;
      _ownsDb = false;
    } else if (_db == null) {
      _db = ValenceDatabase.inMemory();
      _ownsDb = true;
    }
    if (prefs != null) {
      await LegacyPrefsMigration.migrateIfNeeded(_db!, prefs);
    } else if (_ownsDb) {
      final sp = await SharedPreferences.getInstance();
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sp);
    }
    try {
      final rows = await _db!.loadInventoryItems();
      _items = _sortItems([
        for (final row in rows)
          InventoryItem.fromJson(
            Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
          ),
      ]);
      notifyListeners();
    } on Object catch (e) {
      appLog('InventoryStore.init failed: $e');
    }
  }

  List<InventoryItem> _sortItems(List<InventoryItem> list) {
    final now = DateTime.now();
    final copy = [...list];
    copy.sort((a, b) {
      final aUrgent = a.isExpired(now) || a.isLowStock ? 0 : 1;
      final bUrgent = b.isExpired(now) || b.isLowStock ? 0 : 1;
      if (aUrgent != bUrgent) return aUrgent.compareTo(bUrgent);
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return List<InventoryItem>.unmodifiable(copy);
  }

  Future<void> _persist() async {
    try {
      final db = _db;
      if (db == null || db.isClosed) return;
      await db.replaceAllInventoryItems([
        for (final item in _items)
          DbInventoryItemsCompanion.insert(
            id: item.id,
            drugId: item.drugId,
            drugName: item.drugName,
            quantity: item.quantity,
            unit: item.unit,
            updatedAt: item.updatedAt,
            payloadJson: jsonEncode(item.toJson()),
          ),
      ]);
    } on Object catch (e) {
      if (_db == null || _db!.isClosed) return;
      appLog('InventoryStore._persist failed: $e');
    }
  }

  @override
  void dispose() {
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }

  List<Map<String, dynamic>> exportJsonList() => [
    for (final item in _items) item.toJson(),
  ];

  Future<void> importJsonList(List<dynamic> raw) async {
    final byId = <String, InventoryItem>{
      for (final item in _items) item.id: item,
    };
    for (final entry in raw) {
      if (entry is! Map) continue;
      final item = InventoryItem.fromJson(Map<String, dynamic>.from(entry));
      if (item.drugId.isEmpty && item.drugName.isEmpty) continue;
      byId[item.id] = item;
    }
    _items = _sortItems(byId.values.toList());
    notifyListeners();
    await _persist();
  }

  Future<void> saveItem(InventoryItem item) async {
    final stamped = item.copyWith(
      quantity: math.max(0.0, item.quantity),
      lowStockThreshold: math.max(0.0, item.lowStockThreshold),
      updatedAt: DateTime.now().toIso8601String(),
    );
    final next = [..._items];
    final idx = next.indexWhere((e) => e.id == stamped.id);
    if (idx >= 0) {
      next[idx] = stamped;
    } else {
      next.add(stamped);
    }
    _items = _sortItems(next);
    notifyListeners();
    await _persist();
  }

  Future<void> deleteItem(String id) async {
    final next = _items.where((e) => e.id != id).toList();
    if (next.length == _items.length) return;
    _items = _sortItems(next);
    notifyListeners();
    await _persist();
  }

  Future<void> adjustQuantity(String id, double delta) async {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx < 0 || !delta.isFinite || delta == 0) return;
    final cur = _items[idx];
    final nextQty = math.max(0.0, cur.quantity + delta);
    final rounded = (nextQty * 10000).round() / 10000.0;
    final next = [..._items];
    next[idx] = cur.copyWith(
      quantity: rounded,
      updatedAt: DateTime.now().toIso8601String(),
    );
    _items = _sortItems(next);
    notifyListeners();
    await _persist();
  }

  Future<void> restockItem(String id, double addedAmount) async {
    if (!addedAmount.isFinite || addedAmount <= 0) return;
    await adjustQuantity(id, addedAmount);
  }

  /// Converts a logged dose (in mg + optional display unit) into [item]'s unit.
  static double convertDoseToItemUnit(
    InventoryItem item, {
    required double doseAmountMg,
    double? displayAmount,
    String? displayUnit,
  }) {
    final itemUnit = item.unit.trim().toLowerCase();
    if (itemUnit == 'mg') return doseAmountMg;
    if (itemUnit == 'mcg' || itemUnit == 'µg' || itemUnit == 'ug') {
      return doseAmountMg * 1000.0;
    }
    if (itemUnit == 'g') return doseAmountMg / 1000.0;
    if (item.amountPerUnitMg != null && item.amountPerUnitMg! > 0) {
      return doseAmountMg / item.amountPerUnitMg!;
    }
    if (displayUnit != null &&
        displayUnit.trim().toLowerCase() == itemUnit &&
        displayAmount != null &&
        displayAmount.isFinite &&
        displayAmount > 0) {
      return displayAmount;
    }
    return 1.0;
  }

  /// Automatically deducts stock for a newly logged [DoseRecord] when a matching
  /// item with `autoDeduct == true` exists.
  InventoryDeductionResult? deductForDose({
    required String drugId,
    required double doseAmountMg,
    double? displayAmount,
    String? displayUnit,
  }) {
    if (drugId.isEmpty || doseAmountMg <= 0) return null;
    final idx = _items.indexWhere(
      (i) => i.drugId == drugId && i.autoDeduct && i.quantity > 0,
    );
    if (idx < 0) return null;
    final cur = _items[idx];
    final deduct = convertDoseToItemUnit(
      cur,
      doseAmountMg: doseAmountMg,
      displayAmount: displayAmount,
      displayUnit: displayUnit,
    );
    if (!deduct.isFinite || deduct <= 0) return null;
    final wasLow = cur.isLowStock;
    final remaining = math.max(0.0, ((cur.quantity - deduct) * 10000).round() / 10000.0);
    final updated = cur.copyWith(
      quantity: remaining,
      updatedAt: DateTime.now().toIso8601String(),
    );
    final next = [..._items];
    next[idx] = updated;
    _items = _sortItems(next);
    notifyListeners();
    unawaited(_persist());
    return InventoryDeductionResult(
      item: updated,
      deductedAmount: deduct,
      remainingQuantity: remaining,
      triggeredLowStock: updated.isLowStock && (!wasLow || remaining <= 0),
    );
  }

  /// Estimates how many days [item]'s remaining stock will last based on active
  /// scheduled [plans] first, falling back to recent 30-day [doses].
  int? estimatedDaysRemaining(
    InventoryItem item,
    List<Plan> plans,
    List<DisplayDose> doses, {
    double weightKg = 60.0,
    DateTime? now,
  }) {
    if (item.quantity <= 0) return 0;

    // 1. Scheduled plans weekly rate
    var weeklyUnits = 0.0;
    for (final plan in plans) {
      if (plan.drugId != item.drugId || !plan.isConfigured) continue;
      for (final slot in plan.slots) {
        final route = plan.routeForSlot(slot).toLowerCase();
        if (route == 'patchremove' || slot.doseAmount <= 0) continue;
        final slotUnit = plan.doseUnitForSlot(slot);
        final mg = doseToMg(
          slot.doseAmount,
          slotUnit.isNotEmpty ? slotUnit : 'mg',
          weightKg: weightKg,
        );
        weeklyUnits += convertDoseToItemUnit(
          item,
          doseAmountMg: mg,
          displayAmount: slot.doseAmount,
          displayUnit: slotUnit,
        );
      }
    }
    if (weeklyUnits > 1e-6) {
      final dailyRate = weeklyUnits / 7.0;
      return (item.quantity / dailyRate).floor().clamp(0, 9999);
    }

    // 2. Fallback: last 30 days actual dose history
    final ref = now ?? DateTime.now();
    final endS = ref.millisecondsSinceEpoch / 1000.0;
    final startS = endS - 30.0 * 86400.0;
    var recentUnits = 0.0;
    var earliestS = endS;
    var count = 0;
    for (final d in doses) {
      if (d.drugId != item.drugId) continue;
      if (d.timestamp >= startS && d.timestamp <= endS && d.doseAmount > 0) {
        recentUnits += convertDoseToItemUnit(
          item,
          doseAmountMg: d.doseAmount,
          displayAmount: d.displayAmount,
          displayUnit: d.displayUnit,
        );
        if (d.timestamp < earliestS) earliestS = d.timestamp;
        count++;
      }
    }
    if (count < 2 || recentUnits <= 1e-6) return null;
    final spanDays = math.max(3.0, (endS - earliestS) / 86400.0).clamp(3.0, 30.0);
    final dailyRate = recentUnits / spanDays;
    return (item.quantity / dailyRate).floor().clamp(0, 9999);
  }
}
