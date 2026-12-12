part of 'engine_store.dart';

mixin _EngineStoreMutationsMixin on _EngineStoreBase {
  /// Snapshot written to a user-selected sync folder, matching the original
  /// browser build's `data/` layout.
  /// Flushes pending state, including an attached external sync folder.
  Future<void> flush() => _persistAll();

  Map<String, String> exportFolderFiles() =>
      EnginePersistence.exportFolderFiles(
        engine: _engine,
        plans: _plans,
        feelingsJson: feelingsJsonProvider?.call(),
      );

  /// Synchronizes attached external sync folder (including plans & feelings)
  /// through the same serialized write queue as core slice persistence.
  Future<void> syncFolderOnly() => _persistSlices(syncFolder: true);

  Future<void> _persistUser() => _persistSlices(user: true);

  @override
  Future<({DdiConfig? config, String? error})> _loadDdiConfigResult() async {
    try {
      final raw = await Future.wait(
        EngineStore.ddiAssetPaths.map(loadBundledAssetString),
      );
      final journalOnly = <String>{};
      final classes = <dynamic>[];
      final interactions = <dynamic>[];
      for (final text in raw) {
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw const FormatException('DDI asset root must be a JSON object');
        }
        journalOnly.addAll(
          (decoded['journal_only_classes'] as List? ?? const []).map(
            (value) => value.toString(),
          ),
        );
        classes.addAll(decoded['classes'] as List? ?? const []);
        interactions.addAll(decoded['interactions'] as List? ?? const []);
      }
      final config = DdiConfig.fromJson({
        'journal_only_classes': journalOnly.toList(),
        'classes': classes,
        'interactions': interactions,
      }, strict: true);
      return (config: config, error: null);
    } on Object catch (e) {
      return (config: null, error: e.toString());
    }
  }

  @override
  Future<List<String>> _loadJournalAssets(Set<JournalGroup> groups) async {
    final selected = [
      for (final entry in EngineStore.journalAssetPaths.entries)
        if (groups.contains(entry.key)) entry,
    ];
    if (selected.isEmpty) return const [];
    final raw = await Future.wait(
      selected.map((entry) => loadBundledAssetString(entry.value)),
    );
    for (final entry in selected) {
      _loadedJournalGroups.add(entry.key);
    }
    return raw;
  }

  /// Loads one Journal category on demand. The default startup only loads the
  /// enabled categories, so enabling a new category keeps the initial frame
  /// fast without reloading the already-loaded ones.
  Future<bool> ensureJournalGroupLoaded(JournalGroup group) {
    if (_loadedJournalGroups.contains(group)) return Future.value(true);
    final existing = _journalLoads[group];
    if (existing != null) return existing;
    final future = _loadJournalGroup(group);
    _journalLoads[group] = future;
    return future.whenComplete(() => _journalLoads.remove(group));
  }

  Future<bool> _loadJournalGroup(JournalGroup group) async {
    if (!_bundledAssetsEnabled) return true;
    final path = EngineStore.journalAssetPaths[group];
    if (path == null) return false;
    try {
      final raw = await loadBundledAssetString(path);
      final records = await _parseDrugTextsOffMain([raw]);
      _engine.registerDrugRecords(records);
      _loadedJournalGroups.add(group);
      _allDrugs = _engine.getAllDrugs();
      refreshActiveDdiWarnings(notify: false);
      _notify();
      return true;
    } on Object catch (e) {
      appLog('EngineStore._loadJournalGroup($group) failed: $e');
      return false;
    }
  }

  /// Rebuilds derived PK/effect data after the background Journal preload
  /// finishes. Individual category loads only need to refresh the drug list.
  void finishDeferredJournalPreload() {
    _recompute();
    _notify();
  }

  Future<int> importCustomDrugSet(String name, String text) async {
    final decoded = jsonDecode(text);
    final rawList = decoded is Map && decoded['drugs'] is List
        ? decoded['drugs'] as List
        : decoded is List
        ? decoded
        : null;
    if (rawList == null) {
      throw const FormatException('Expected a JSON array of drugs');
    }
    final drugs = rawList
        .whereType<Map>()
        .map((raw) => Map<String, dynamic>.from(raw))
        .where((raw) => raw['drug_id'] != null && raw['name'] != null)
        .toList();
    if (drugs.isEmpty) {
      throw const FormatException('No valid drugs found');
    }
    final setKey = name.trim().isEmpty ? 'Custom set' : name.trim();
    await deleteCustomDrugSet(setKey, notify: false);
    final slug = setKey
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final prepared = <Map<String, dynamic>>[];
    for (final raw in drugs) {
      final copy = Map<String, dynamic>.from(raw);
      final rawId = copy['drug_id'].toString();
      copy['drug_id'] =
          'custom_set_${slug.isEmpty ? 'import' : slug}_${rawId.replaceFirst(RegExp(r'^(journal|custom)_'), '')}';
      prepared.add(copy);
    }
    final registered = <Map<String, dynamic>>[];
    for (final raw in prepared) {
      final res = EnginePersistence.parseUserDrugSafely(raw);
      if (res.record != null) {
        _engine.registerDrugRecord(res.record!);
        registered.add(res.record!.toRawJson());
      }
    }
    if (registered.isEmpty) {
      throw const FormatException('No valid drugs found');
    }
    _customDrugSets[setKey] = registered;
    _recompute();
    _notify();
    await _persistAll();
    return registered.length;
  }

  Future<void> deleteCustomDrugSet(String name, {bool notify = true}) async {
    final drugs = _customDrugSets.remove(name);
    if (drugs != null) {
      for (final raw in drugs) {
        _engine.removeDrug(raw['drug_id'].toString());
      }
    }
    if (notify) {
      _recompute();
      _notify();
      await _persistAll();
    }
  }

  Future<void> _persistSlices({
    bool user = false,
    bool doses = false,
    bool customDrugs = false,
    bool customDrugSets = false,
    bool plans = false,
    bool syncFolder = false,
  }) async {
    await EnginePersistence.persistSlices(
      database: _db,
      engine: _engine,
      customDrugSets: _customDrugSets,
      plans: _plans,
      writeQueue: _writeQueue,
      feelingsJsonProvider: feelingsJsonProvider,
      user: user,
      doses: doses,
      customDrugs: customDrugs,
      customDrugSetsFlag: customDrugSets,
      plansFlag: plans,
      syncFolder: syncFolder,
      onError: onPersistenceError,
    );
  }

  Future<void> _persistAll() => _persistSlices(
    user: true,
    doses: true,
    customDrugs: true,
    customDrugSets: true,
    plans: true,
    syncFolder: true,
  );

  Future<void> setWeight(double kg, {bool debounce = false}) async {
    _engine.setWeight(kg);
    if (debounce) {
      scheduleRecompute();
    } else {
      _recompute();
      _notify();
    }
    await _persistUser();
  }

  Future<DrugRecord> addDrug(Map<String, dynamic> rawDrug) async {
    final rec = _engine.registerDrug(rawDrug);
    _recompute(dirtyGroups: {resolveDrugGroupId(rec)});
    _notify();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
    return rec;
  }

  Future<void> deleteDrug(String drugId) async {
    final prevGroup = _dirtyGroupSetForDrug(drugId);
    _engine.removeDrug(drugId);
    _recompute(dirtyGroups: prevGroup);
    _notify();
    unawaited(_persistSlices(customDrugs: true, syncFolder: true));
  }

  Future<void> addDose(DoseRecord dose) async {
    _engine.addDose(dose);
    _recompute(dirtyGroups: _dirtyGroupSetForDrug(dose.drugId));
    _notify();
    onDoseAdded?.call(dose);
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> addDosesBatch(List<DoseRecord> list) async {
    if (list.isEmpty) return;
    final dirty = <String>{};
    var unknownDrug = false;
    for (final d in list) {
      _engine.addDose(d);
      final g = _dirtyGroupSetForDrug(d.drugId);
      if (g == null) {
        unknownDrug = true;
      } else {
        dirty.addAll(g);
      }
    }
    _recompute(dirtyGroups: unknownDrug ? null : dirty);
    _notify();
    for (final d in list) {
      onDoseAdded?.call(d);
    }
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> updateDose(DoseRecord dose) async {
    final dirty = <String>{};
    for (final prev in _doses) {
      if (prev.doseId == dose.doseId) {
        final pg = _dirtyGroupSetForDrug(prev.drugId);
        if (pg != null) dirty.addAll(pg);
        break;
      }
    }
    final ng = _dirtyGroupSetForDrug(dose.drugId);
    if (ng != null) dirty.addAll(ng);
    _engine.updateDose(dose);
    _recompute(dirtyGroups: dirty.isEmpty ? null : dirty);
    _notify();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<void> removeDose(String doseId) async {
    Set<String>? dirty;
    DoseRecord? removedRaw;
    for (final raw in _engine.getAllDoses()) {
      if (raw.doseId == doseId) {
        removedRaw = raw;
        break;
      }
    }
    String removedLabel = doseId;
    for (final prev in _doses) {
      if (prev.doseId == doseId) {
        dirty = _dirtyGroupSetForDrug(prev.drugId);
        removedLabel = prev.drugName;
        break;
      }
    }
    if (removedRaw != null) {
      _recordPendingUndo(
        EngineUndoEntry(
          kind: EngineUndoKind.dose,
          label: removedLabel,
          deletedAt: DateTime.now(),
          dose: removedRaw,
        ),
      );
    }
    _engine.removeDose(doseId);
    _recompute(dirtyGroups: dirty);
    _notify();
    unawaited(_persistSlices(doses: true, syncFolder: true));
  }

  Future<int> clearAllDoses() async {
    final count = _doses.length;
    _engine.clearDoses();
    _recompute();
    _notify();
    await _persistSlices(doses: true, syncFolder: true);
    return count;
  }

  Future<void> setCalibrationModel(CalibrationModelType model) async {
    if (_calibModel == model) return;
    _engine.setCalibrationModel(model);
    _recompute();
    _notify();
    unawaited(_persistUser());
  }

  Future<void> addLabResult(LabResult lab) async {
    _engine.addLabResult(lab);
    final dirty = lab.groupId.trim().isNotEmpty ? {lab.groupId.trim()} : null;
    _recompute(dirtyGroups: dirty);
    _notify();
    unawaited(_persistUser());
  }

  Future<void> removeLabResult(String id) async {
    Set<String>? dirty;
    LabResult? removed;
    for (final l in _labResults) {
      if (l.id == id) {
        removed = l;
        if (l.groupId.trim().isNotEmpty) {
          dirty = {l.groupId.trim()};
        }
        break;
      }
    }
    if (removed != null) {
      _recordPendingUndo(
        EngineUndoEntry(
          kind: EngineUndoKind.labResult,
          label: '${removed.concValue} ${removed.unit}',
          deletedAt: DateTime.now(),
          labResult: removed,
        ),
      );
    }
    _engine.removeLabResult(id);
    _recompute(dirtyGroups: dirty);
    _notify();
    unawaited(_persistSlices(user: true, syncFolder: true));
  }

  Future<void> clearLabResults() async {
    _engine.clearLabResults();
    _recompute();
    _notify();
    unawaited(_persistUser());
  }

  Future<void> savePlan(Plan plan) async {
    final idx = _plans.indexWhere((p) => p.id == plan.id);
    if (idx >= 0) {
      final next = [..._plans];
      next[idx] = plan;
      _plans = next;
    } else {
      _plans = [plan, ..._plans];
    }
    _bumpPlansRevision();
    _notify();
    await _persistSlices(plans: true, syncFolder: true);
  }

  Future<void> deletePlan(String planId) async {
    final idx = _plans.indexWhere((p) => p.id == planId);
    if (idx < 0) return;
    final removed = _plans[idx];
    _recordPendingUndo(
      EngineUndoEntry(
        kind: EngineUndoKind.plan,
        label: removed.name.isNotEmpty ? removed.name : removed.drugName,
        deletedAt: DateTime.now(),
        plan: removed,
        planIndex: idx,
      ),
    );
    _plans = [..._plans]..removeAt(idx);
    _bumpPlansRevision();
    _notify();
    await _persistSlices(plans: true, syncFolder: true);
  }

  /// Restores the most recently deleted dose, lab result, or medication plan
  /// if still inside the undo window.
  Future<EngineUndoEntry?> undoLastDelete() async {
    final entry = pendingUndo;
    if (entry == null) return null;
    clearPendingUndo();
    switch (entry.kind) {
      case EngineUndoKind.dose:
        final dose = entry.dose;
        if (dose == null) return null;
        _engine.addDose(dose);
        _recompute(dirtyGroups: _dirtyGroupSetForDrug(dose.drugId));
        _notify();
        unawaited(_persistSlices(doses: true, syncFolder: true));
        return entry;
      case EngineUndoKind.labResult:
        final lab = entry.labResult;
        if (lab == null) return null;
        _engine.addLabResult(lab);
        final dirty = lab.groupId.trim().isNotEmpty
            ? {lab.groupId.trim()}
            : null;
        _recompute(dirtyGroups: dirty);
        _notify();
        unawaited(_persistSlices(user: true, syncFolder: true));
        return entry;
      case EngineUndoKind.plan:
        final plan = entry.plan;
        if (plan == null) return null;
        final next = [..._plans];
        final insertAt = (entry.planIndex ?? 0).clamp(0, next.length);
        next.insert(insertAt, plan);
        _plans = next;
        _bumpPlansRevision();
        _notify();
        await _persistSlices(plans: true, syncFolder: true);
        return entry;
    }
  }

  Future<int> applyPlan(
    String planId, {
    PlanScheduleSlot? slot,
    double? startTimeMs,
  }) async {
    Plan? plan;
    for (final p in _plans) {
      if (p.id == planId) {
        plan = p;
        break;
      }
    }
    if (plan == null || !plan.isConfigured) return 0;

    final now = startTimeMs != null
        ? DateTime.fromMillisecondsSinceEpoch(startTimeMs.round())
        : DateTime.now();
    final targetSlot = slot ?? plan.nearestSlotForTime(now);
    if (targetSlot == null) return 0;
    final slotRoute = plan.routeForSlot(targetSlot);
    final isPatchRemove = slotRoute.toLowerCase() == 'patchremove';
    if (!isPatchRemove && targetSlot.doseAmount <= 0) return 0;

    final startH =
        (startTimeMs ?? DateTime.now().millisecondsSinceEpoch.toDouble()) /
        3600000.0;
    final weightKg = _engine.getWeight();
    final drug = _engine.getDrug(plan.drugId);
    final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
    final slotUnit = plan.doseUnitForSlot(targetSlot);
    final unit = slotUnit.isNotEmpty ? slotUnit : 'mg';
    final amountMg = isPatchRemove
        ? 0.0
        : doseToMg(
            targetSlot.doseAmount,
            unit,
            densityGPerMl: density,
            weightKg: weightKg,
          );

    await addDose(
      DoseRecord(
        doseId: generateUuid(),
        drugId: plan.drugId,
        doseAmount: amountMg,
        timestamp: startH,
        route: slotRoute,
        inputUnit: unit,
      ),
    );
    return 1;
  }

  String exportAllDataJson({Map<String, dynamic>? extraSections}) =>
      const JsonEncoder.withIndent('  ').convert(
        EnginePersistence.buildExportPayload(
          engine: _engine,
          plans: _plans,
          includeExtras: true,
          extraSections: extraSections,
        ),
      );

  /// Offloads pretty-printed JSON serialization to a background isolate on
  /// native platforms to avoid jank on large backup exports.
  Future<String> exportAllDataJsonAsync({
    Map<String, dynamic>? extraSections,
  }) => encodePrettyJsonOffMain(
    EnginePersistence.buildExportPayload(
      engine: _engine,
      plans: _plans,
      includeExtras: true,
      extraSections: extraSections,
    ),
  );

  Future<BackupImportReport> importAllDataJson(String jsonStr) async {
    final decoded = await decodeJsonOffMain(jsonStr);
    if (decoded is! Map) {
      throw const FormatException('Invalid JSON backup format');
    }
    return importDecodedBackupMap(Map<String, dynamic>.from(decoded));
  }

  Future<BackupImportReport> importDecodedBackupMap(
    Map<String, dynamic> rawMap,
  ) async {
    final validated = EnginePersistence.validateAndMigrateBackup(rawMap);
    final data = validated.data;
    final warnings = <String>[];

    // Trust boundary: user/historical custom drugs are parsed leniently with
    // per-entry isolation so a malformed drug NEVER aborts dose history import.
    var drugsImported = 0;
    var repairedDrugs = 0;
    var skippedDrugs = 0;
    if (data['customDrugs'] is List) {
      for (final raw in data['customDrugs'] as List) {
        final res = EnginePersistence.parseUserDrugSafely(raw);
        if (res.record != null) {
          _engine.registerDrugRecord(res.record!);
          drugsImported++;
          if (res.repaired) repairedDrugs++;
        } else {
          skippedDrugs++;
        }
        if (res.warning != null) warnings.add(res.warning!);
      }
    }

    var dosesImported = 0;
    var skippedDoses = 0;
    if (data['events'] is List) {
      final doseRes = EnginePersistence.ingestDoseEventsSafely(
        data['events'] as List,
        _engine,
      );
      dosesImported = doseRes.imported;
      skippedDoses = doseRes.skipped;
      warnings.addAll(doseRes.warnings);
    }

    final userSlice = ValenceUserData.fromJson(
      {
        if (data['weight'] != null) 'weight_kg': data['weight'],
        if (data['calibration'] != null) 'calibration': data['calibration'],
      },
      fallbackWeightKg: _engine.getWeight(),
      fallbackModel: _engine.getCalibrationModel(),
    );
    if (data['weight'] != null && userSlice.weightKg > 0) {
      _engine.setWeight(userSlice.weightKg);
    }
    var labsImported = 0;
    if (data['calibration'] is Map || data['calibration'] is String) {
      _engine.setCalibrationModel(userSlice.calibrationModel);
      for (final lab in userSlice.labResults) {
        _engine.addLabResult(lab);
        labsImported++;
      }
    }

    if (data['plans'] is List && (data['plans'] as List).isNotEmpty) {
      final merged = <String, Plan>{for (final p in _plans) p.id: p};
      for (final rawPlan in data['plans'] as List) {
        if (rawPlan is! Map) continue;
        try {
          final p = Plan.fromJson(Map<String, dynamic>.from(rawPlan));
          if (p.id.isNotEmpty) merged[p.id] = p;
        } on Object catch (e) {
          warnings.add('Skipped invalid plan entry: $e');
        }
      }
      _plans = merged.values.toList();
      _bumpPlansRevision();
    }

    _recompute();
    _notify();
    await _persistAll();
    return BackupImportReport(
      doses: dosesImported,
      drugs: drugsImported,
      labs: labsImported,
      repairedDrugs: repairedDrugs,
      skippedDrugs: skippedDrugs,
      skippedDoses: skippedDoses,
      sourceVersion: validated.sourceVersion,
      warnings: List.unmodifiable(warnings),
    );
  }
}
