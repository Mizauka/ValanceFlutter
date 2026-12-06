import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:valence_drug_data_list/valence_drug_data_list.dart';

import '../engine/index.dart';

/// Lazy, shard-cached loader for official package inserts and harm-reduction
/// monographs bundled in `valence_drug_data_list/assets/data/inserts/`.
///
/// Shards are only loaded from disk on demand when a user opens `DrugDetailView`,
/// keeping app cold-start time and memory overhead at zero.
class PackageInsertRepository {
  PackageInsertRepository._();

  static final PackageInsertRepository instance = PackageInsertRepository._();

  final Map<String, Map<String, DrugPackageInsert>> _shardCache = {};
  final Map<String, Future<Map<String, DrugPackageInsert>>> _inflight = {};

  /// Resolves the insert shard key for [drug], or `null` for custom substances.
  static String? shardKeyForDrug(DrugRecord drug) {
    if (drug.source == DrugSource.custom) return null;
    if (drug.source == DrugSource.journal) {
      return drug.journalGroup?.id;
    }
    final gg = drug.generalGroup;
    if (gg == 'otc') return 'general_otc';
    if (gg == 'prescription') return 'general_prescription';
    return 'hrt';
  }

  /// Synchronously returns a cached insert if its shard has already been loaded.
  DrugPackageInsert? getCached(DrugRecord drug) {
    final shardKey = shardKeyForDrug(drug);
    if (shardKey == null) return null;
    return _shardCache[shardKey]?[drug.drugId];
  }

  /// Loads and caches the shard containing [drug], returning its package insert
  /// or `null` if unavailable.
  Future<DrugPackageInsert?> loadForDrug(DrugRecord drug) async {
    final shardKey = shardKeyForDrug(drug);
    if (shardKey == null) return null;
    final cached = _shardCache[shardKey];
    if (cached != null) return cached[drug.drugId];

    final existingFuture = _inflight[shardKey];
    if (existingFuture != null) {
      final loaded = await existingFuture;
      return loaded[drug.drugId];
    }

    final assetPath = ValenceDrugAssets.insertAssetsByShard[shardKey];
    if (assetPath == null) return null;

    final future = _loadShard(shardKey, assetPath);
    _inflight[shardKey] = future;
    try {
      final loaded = await future;
      _shardCache[shardKey] = loaded;
      return loaded[drug.drugId];
    } finally {
      unawaited(_inflight.remove(shardKey));
    }
  }

  Future<Map<String, DrugPackageInsert>> _loadShard(
    String shardKey,
    String assetPath,
  ) async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final out = <String, DrugPackageInsert>{};
      decoded.forEach((k, v) {
        if (v is Map) {
          final id = k.toString();
          final insert = DrugPackageInsert.fromJson(
            id,
            Map<String, dynamic>.from(v),
          );
          if (insert.hasContent) {
            out[id] = insert;
          }
        }
      });
      return out;
    } on Object catch (e) {
      debugPrint('PackageInsertRepository: failed loading $shardKey ($e)');
      return const {};
    }
  }

  /// Clears in-memory shard cache (useful in tests).
  void clearCache() {
    _shardCache.clear();
  }
}
