import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';

/// Canonical somatic, autonomic, cognitive, and daily context/trigger tag IDs
/// attached to feelings.
///
/// Display labels live exclusively in `lib/i18n/domains/feelings_messages.dart`.
class FeelingTagCatalog {
  const FeelingTagCatalog._();

  static const List<String> quickTags = [
    'palpitations',
    'anxious',
    'focused',
    'drowsy',
    'grounded',
    'brain_fog',
    'irritable',
    'euphoric',
  ];

  /// Physical, autonomic, and affective state tags (16 canonical IDs).
  static const List<String> somaticTags = [
    'palpitations',
    'tremor',
    'dry_mouth',
    'nausea',
    'headache',
    'insomnia',
    'drowsy',
    'body_heavy',
    'warmth',
    'focused',
    'brain_fog',
    'anxious',
    'irritable',
    'dissociation',
    'euphoric',
    'grounded',
  ];

  /// Everyday non-medical context & trigger tags (10 canonical IDs).
  static const List<String> contextTags = [
    'poor_sleep',
    'good_sleep',
    'work_study',
    'social',
    'alone_rest',
    'exercise',
    'caffeine_diet',
    'outdoors',
    'stress_event',
    'cycle_weather',
  ];

  static const List<String> allTags = [...somaticTags, ...contextTags];

  static final Set<String> _somaticSet = somaticTags.toSet();
  static final Set<String> _contextSet = contextTags.toSet();

  static bool isSomaticTag(String id) => _somaticSet.contains(id);
  static bool isContextTag(String id) => _contextSet.contains(id);

  /// True for built-in everyday context tags and user-created custom tags.
  static bool isContextOrCustomTag(String id) =>
      _contextSet.contains(id) || !_somaticSet.contains(id);

  /// Contextually relevant 4-tag subset surfaced after the user touches a
  /// quadrant, avoiding a wall of tags on initial open.
  static List<String> contextualTagsFor(
    VlQuadrantZone zone, {
    bool moodOnly = false,
  }) {
    if (moodOnly) {
      return switch (zone) {
        VlQuadrantZone.highNegative => const [
          'anxious',
          'stress_event',
          'poor_sleep',
          'irritable',
        ],
        VlQuadrantZone.highPositive => const [
          'focused',
          'euphoric',
          'exercise',
          'social',
        ],
        VlQuadrantZone.lowPositive => const [
          'grounded',
          'alone_rest',
          'good_sleep',
          'outdoors',
        ],
        VlQuadrantZone.lowNegative => const [
          'drowsy',
          'poor_sleep',
          'brain_fog',
          'stress_event',
        ],
        VlQuadrantZone.neutral => const [
          'grounded',
          'work_study',
          'alone_rest',
          'good_sleep',
        ],
      };
    }
    return switch (zone) {
      VlQuadrantZone.highNegative => const [
        'anxious',
        'palpitations',
        'irritable',
        'insomnia',
      ],
      VlQuadrantZone.highPositive => const [
        'focused',
        'euphoric',
        'warmth',
        'palpitations',
      ],
      VlQuadrantZone.lowPositive => const [
        'grounded',
        'warmth',
        'focused',
        'drowsy',
      ],
      VlQuadrantZone.lowNegative => const [
        'drowsy',
        'body_heavy',
        'brain_fog',
        'dissociation',
      ],
      VlQuadrantZone.neutral => const [
        'grounded',
        'focused',
        'drowsy',
        'anxious',
      ],
    };
  }
}

/// Compact serializable substance state frozen at the moment a feeling is logged.
class FrozenSubstanceState {
  const FrozenSubstanceState({
    required this.drugId,
    required this.drugName,
    required this.groupId,
    required this.concentration,
    required this.unit,
    this.phase,
    this.intensity = 0.0,
    this.receptorR = 1.0,
    this.toleranceFraction = 0.0,
    this.pdMode,
    this.targetGroup,
    this.therapeuticZone,
    this.aboveCaution = false,
  });

  final String drugId;
  final String drugName;
  final String groupId;
  final double concentration;
  final String unit;
  final EffectPhase? phase;
  final double intensity;
  final double receptorR;
  final double toleranceFraction;
  final PdMode? pdMode;
  final PdTargetGroup? targetGroup;
  final TherapeuticZoneStatus? therapeuticZone;
  final bool aboveCaution;

  bool get isActive {
    if (phase != null) {
      return phase != EffectPhase.over &&
          phase != EffectPhase.upcoming &&
          intensity >= 0.05;
    }
    return concentration > 1e-4;
  }

  Map<String, dynamic> toJson() => {
    'drug_id': drugId,
    'drug_name': drugName,
    'group_id': groupId,
    'concentration': _round4(concentration),
    'unit': unit,
    if (phase != null) 'phase': phase!.name,
    'intensity': _round4(intensity),
    'receptor_r': _round4(receptorR),
    'tolerance': _round4(toleranceFraction),
    if (pdMode != null) 'pd_mode': pdMode!.id,
    if (targetGroup != null) 'target_group': targetGroup!.name,
    if (therapeuticZone != null) 'therapeutic_zone': therapeuticZone!.name,
    if (aboveCaution) 'above_caution': true,
  };

  factory FrozenSubstanceState.fromJson(Map<String, dynamic> json) {
    EffectPhase? parsedPhase;
    final phaseStr = json['phase']?.toString();
    if (phaseStr != null) {
      for (final p in EffectPhase.values) {
        if (p.name == phaseStr) {
          parsedPhase = p;
          break;
        }
      }
    }
    PdTargetGroup? parsedTarget;
    final targetStr = json['target_group']?.toString();
    if (targetStr != null) {
      for (final g in PdTargetGroup.values) {
        if (g.name == targetStr) {
          parsedTarget = g;
          break;
        }
      }
    }
    TherapeuticZoneStatus? parsedZone;
    final zoneStr = json['therapeutic_zone']?.toString();
    if (zoneStr != null) {
      for (final z in TherapeuticZoneStatus.values) {
        if (z.name == zoneStr) {
          parsedZone = z;
          break;
        }
      }
    }
    return FrozenSubstanceState(
      drugId: json['drug_id']?.toString() ?? '',
      drugName: json['drug_name']?.toString() ?? '',
      groupId: json['group_id']?.toString() ?? '',
      concentration: (json['concentration'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit']?.toString() ?? '',
      phase: parsedPhase,
      intensity: (json['intensity'] as num?)?.toDouble() ?? 0.0,
      receptorR: (json['receptor_r'] as num?)?.toDouble() ?? 1.0,
      toleranceFraction: (json['tolerance'] as num?)?.toDouble() ?? 0.0,
      pdMode: PdMode.fromId(json['pd_mode']?.toString()),
      targetGroup: parsedTarget,
      therapeuticZone: parsedZone,
      aboveCaution: json['above_caution'] == true,
    );
  }
}

/// Compact serializable pharmacological snapshot captured at feeling log time.
class FrozenPkSnapshot {
  const FrozenPkSnapshot({
    required this.epochH,
    this.substances = const [],
    this.activeDdiCount = 0,
    this.hasHighRiskDdi = false,
    this.dangerDoseDrugIds = const [],
  });

  final double epochH;
  final List<FrozenSubstanceState> substances;
  final int activeDdiCount;
  final bool hasHighRiskDdi;
  final List<String> dangerDoseDrugIds;

  bool get isEmpty => substances.isEmpty && activeDdiCount == 0;

  factory FrozenPkSnapshot.fromLive(PharmacologicalSnapshot snap) {
    final byGroup = <String, DrugConcentrationPoint>{
      for (final c in snap.concentrations) c.groupId.toLowerCase(): c,
    };
    final byName = <String, DrugConcentrationPoint>{
      for (final c in snap.concentrations) c.drugName.toLowerCase(): c,
    };
    final tolByDrug = <String, DrugTolerancePoint>{
      for (final t in snap.tolerances) t.drugId: t,
    };
    final seenGroupKeys = <String>{};
    final seenNames = <String>{};
    final seenDrugIds = <String>{};
    final list = <FrozenSubstanceState>[];

    for (final eff in snap.effects) {
      final tol = tolByDrug[eff.drugId];
      final conc =
          (tol != null ? byGroup[tol.groupId.toLowerCase()] : null) ??
          byGroup[eff.drugId.toLowerCase()] ??
          byName[eff.name.toLowerCase()];
      final resolvedGroupId = conc?.groupId ?? tol?.groupId ?? eff.drugId;
      final groupKey = resolvedGroupId.toLowerCase();
      final nameKey = eff.name.toLowerCase();
      if (seenDrugIds.contains(eff.drugId) ||
          seenGroupKeys.contains(groupKey) ||
          seenNames.contains(nameKey)) {
        continue;
      }
      seenDrugIds.add(eff.drugId);
      seenGroupKeys.add(groupKey);
      seenNames.add(nameKey);
      if (conc != null) {
        seenGroupKeys.add(conc.groupId.toLowerCase());
        seenNames.add(conc.drugName.toLowerCase());
      }
      if (!eff.isActive && (conc == null || conc.effective <= 1e-4)) continue;
      list.add(
        FrozenSubstanceState(
          drugId: eff.drugId,
          drugName: eff.name,
          groupId: resolvedGroupId,
          concentration: conc?.effective ?? 0.0,
          unit: conc?.unit ?? '',
          phase: eff.phase,
          intensity: eff.intensity,
          receptorR: eff.receptorR,
          toleranceFraction: tol?.toleranceFraction ?? (1.0 - eff.receptorR),
          pdMode: eff.pdMode,
          targetGroup: eff.targetGroup,
          therapeuticZone: eff.therapeuticZone,
          aboveCaution: eff.aboveCaution,
        ),
      );
    }

    for (final conc in snap.concentrations) {
      final gk = conc.groupId.toLowerCase();
      final nk = conc.drugName.toLowerCase();
      if (seenGroupKeys.contains(gk) ||
          seenNames.contains(nk) ||
          seenDrugIds.contains(conc.groupId)) {
        continue;
      }
      if (conc.effective <= 1e-4) continue;
      seenGroupKeys.add(gk);
      seenNames.add(nk);
      list.add(
        FrozenSubstanceState(
          drugId: conc.groupId,
          drugName: conc.drugName,
          groupId: conc.groupId,
          concentration: conc.effective,
          unit: conc.unit,
        ),
      );
    }

    return FrozenPkSnapshot(
      epochH: snap.epochH,
      substances: list,
      activeDdiCount: snap.activeDdiWarnings.length,
      hasHighRiskDdi: snap.hasHighRiskDdi,
      dangerDoseDrugIds: [
        for (final load in snap.dangerDoseLoads) load.drugId,
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'epoch_h': _round4(epochH),
    'substances': [for (final s in substances) s.toJson()],
    if (activeDdiCount > 0) 'active_ddi_count': activeDdiCount,
    if (hasHighRiskDdi) 'has_high_risk_ddi': true,
    if (dangerDoseDrugIds.isNotEmpty) 'danger_dose_drug_ids': dangerDoseDrugIds,
  };

  factory FrozenPkSnapshot.fromJson(Map<String, dynamic> json) {
    final rawSubs = json['substances'];
    final subs = <FrozenSubstanceState>[
      if (rawSubs is List)
        for (final item in rawSubs)
          if (item is Map)
            FrozenSubstanceState.fromJson(Map<String, dynamic>.from(item)),
    ];
    final rawDanger = json['danger_dose_drug_ids'];
    return FrozenPkSnapshot(
      epochH: (json['epoch_h'] as num?)?.toDouble() ?? 0.0,
      substances: subs,
      activeDdiCount: (json['active_ddi_count'] as num?)?.toInt() ?? 0,
      hasHighRiskDdi: json['has_high_risk_ddi'] == true,
      dangerDoseDrugIds: rawDanger is List
          ? [for (final d in rawDanger) d.toString()]
          : const [],
    );
  }
}

/// One logged subjective feeling entry on the 2D Affect Circumplex.
///
/// Stores geometric summary (`valence`, `arousal`, `spread`), raw tap points
/// and freehand strokes, somatic/cognitive tags, optional freeform note,
/// compact frozen `pk_snapshot`, and forward-compatible `memberId` for M3.
class FeelingEntry {
  const FeelingEntry({
    required this.id,
    required this.timeH,
    required this.valence,
    required this.arousal,
    required this.spread,
    this.points = const [],
    this.strokes = const [],
    this.tags = const [],
    this.note = '',
    this.frozenSnapshot,
    this.memberId,
    this.createdAtIso,
  });

  final String id;

  /// Hours since Unix epoch (same coordinate space as [DoseRecord.timestamp]).
  final double timeH;

  /// Valence centroid in `[-1.0, 1.0]`.
  final double valence;

  /// Arousal centroid in `[-1.0, 1.0]`.
  final double arousal;

  /// Dispersion / emotional mixedness in `[0.0, 1.0]`.
  final double spread;

  final List<VlQuadrantPoint> points;
  final List<VlQuadrantStroke> strokes;
  final List<String> tags;
  final String note;
  final FrozenPkSnapshot? frozenSnapshot;

  /// Forward-compatible member attribution reserved for M3 Multiplicity.
  final String? memberId;
  final String? createdAtIso;

  VlQuadrantZone get zone => classifyVlQuadrantZone(valence, arousal);

  DateTime get timestamp =>
      DateTime.fromMillisecondsSinceEpoch((timeH * 3600000.0).round());

  FeelingEntry copyWith({
    String? id,
    double? timeH,
    double? valence,
    double? arousal,
    double? spread,
    List<VlQuadrantPoint>? points,
    List<VlQuadrantStroke>? strokes,
    List<String>? tags,
    String? note,
    FrozenPkSnapshot? frozenSnapshot,
    String? memberId,
    String? createdAtIso,
  }) => FeelingEntry(
    id: id ?? this.id,
    timeH: timeH ?? this.timeH,
    valence: valence ?? this.valence,
    arousal: arousal ?? this.arousal,
    spread: spread ?? this.spread,
    points: points ?? this.points,
    strokes: strokes ?? this.strokes,
    tags: tags ?? this.tags,
    note: note ?? this.note,
    frozenSnapshot: frozenSnapshot ?? this.frozenSnapshot,
    memberId: memberId ?? this.memberId,
    createdAtIso: createdAtIso ?? this.createdAtIso,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'time_h': _round4(timeH),
    'valence': _round4(valence),
    'arousal': _round4(arousal),
    'spread': _round4(spread),
    if (points.isNotEmpty) 'points': [for (final p in points) p.toJson()],
    if (strokes.isNotEmpty) 'strokes': [for (final s in strokes) s.toJson()],
    if (tags.isNotEmpty) 'tags': tags,
    if (note.isNotEmpty) 'note': note,
    if (frozenSnapshot != null && !frozenSnapshot!.isEmpty)
      'pk_snapshot': frozenSnapshot!.toJson(),
    if (memberId != null && memberId!.isNotEmpty) 'member_id': memberId,
    if (createdAtIso != null && createdAtIso!.isNotEmpty)
      'created_at': createdAtIso,
  };

  factory FeelingEntry.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'];
    final points = <VlQuadrantPoint>[
      if (rawPoints is List)
        for (final item in rawPoints)
          if (item is Map)
            VlQuadrantPoint.fromJson(Map<String, dynamic>.from(item)),
    ];
    final rawStrokes = json['strokes'];
    final strokes = <VlQuadrantStroke>[
      if (rawStrokes is List)
        for (final item in rawStrokes)
          if (item is Map)
            VlQuadrantStroke.fromJson(Map<String, dynamic>.from(item)),
    ];
    final rawTags = json['tags'];
    final tags = <String>[
      if (rawTags is List)
        for (final t in rawTags)
          if (t.toString().trim().isNotEmpty) t.toString().trim(),
    ];
    final rawSnap = json['pk_snapshot'];
    final snap = rawSnap is Map
        ? FrozenPkSnapshot.fromJson(Map<String, dynamic>.from(rawSnap))
        : null;
    final rawId = json['id']?.toString().trim() ?? '';
    final rawMember = json['member_id']?.toString().trim();

    return FeelingEntry(
      id: rawId.isNotEmpty ? rawId : generateUuid(),
      timeH: (json['time_h'] as num?)?.toDouble() ?? 0.0,
      valence: ((json['valence'] as num?)?.toDouble() ?? 0.0).clamp(-1.0, 1.0),
      arousal: ((json['arousal'] as num?)?.toDouble() ?? 0.0).clamp(-1.0, 1.0),
      spread: ((json['spread'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      points: points,
      strokes: strokes,
      tags: tags,
      note: json['note']?.toString() ?? '',
      frozenSnapshot: snap,
      memberId: (rawMember != null && rawMember.isNotEmpty) ? rawMember : null,
      createdAtIso: json['created_at']?.toString(),
    );
  }
}

/// Hybrid coupling result joining a [FeelingEntry] with the live
/// [PharmacologicalSnapshot] (preferred) or its stored [FrozenPkSnapshot].
class ResolvedFeelingContext {
  const ResolvedFeelingContext({
    required this.entry,
    required this.liveSnapshot,
    required this.usedLiveEngine,
  });

  final FeelingEntry entry;
  final PharmacologicalSnapshot liveSnapshot;

  /// `true` when [liveSnapshot] reflects active doses/curves in the live engine;
  /// `false` when falling back to [FeelingEntry.frozenSnapshot].
  final bool usedLiveEngine;

  List<FrozenSubstanceState> get effectiveSubstances {
    final fromLive = FrozenPkSnapshot.fromLive(liveSnapshot).substances;
    if (fromLive.isNotEmpty || usedLiveEngine) return fromLive;
    return entry.frozenSnapshot?.substances ?? const [];
  }

  bool get hasHighRiskDdi =>
      liveSnapshot.hasHighRiskDdi ||
      (!usedLiveEngine && (entry.frozenSnapshot?.hasHighRiskDdi ?? false));

  bool get hasDangerDoseLoad =>
      liveSnapshot.dangerDoseLoads.isNotEmpty ||
      (!usedLiveEngine &&
          (entry.frozenSnapshot?.dangerDoseDrugIds.isNotEmpty ?? false));
}

double _round4(double v) => (v * 10000).roundToDouble() / 10000;
