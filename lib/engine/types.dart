enum ModelType {
  oneCompartment('one_compartment'),
  twoCompartment('two_compartment'),
  multiCompartment('multi_compartment'),
  biExponential('bi_exponential'),
  zeroOrderPatch('zero_order_patch'),
  widmarkBac('widmark_bac'),
  trackedOnly('tracked_only');

  const ModelType(this.id);
  final String id;

  static ModelType fromId(String? raw) {
    for (final v in ModelType.values) {
      if (v.id == raw) return v;
    }
    return ModelType.oneCompartment;
  }
}

enum DrugSource { hrt, journal, custom }

enum CalibrationModelType {
  ratio('ratio'),
  ouKalman('ou-kalman');

  const CalibrationModelType(this.id);
  final String id;

  static CalibrationModelType fromId(String? raw) =>
      raw == 'ou-kalman' ? CalibrationModelType.ouKalman : CalibrationModelType.ratio;
}

enum SublingualTier {
  quick('quick'),
  casual('casual'),
  standard('standard'),
  strict('strict');

  const SublingualTier(this.id);
  final String id;

  static SublingualTier? fromId(String? raw) {
    for (final v in SublingualTier.values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

enum GelSite {
  arm('arm'),
  thigh('thigh'),
  scrotal('scrotal');

  const GelSite(this.id);
  final String id;

  static GelSite? fromId(String? raw) {
    for (final v in GelSite.values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

class DoseExtras {
  const DoseExtras({
    this.sublingualTier,
    this.sublingualHoldMin,
    this.sublingualTheta,
    this.gelSite,
    this.releaseRateUgDay,
    this.patchWearH,
  });

  final SublingualTier? sublingualTier;
  final double? sublingualHoldMin;
  final double? sublingualTheta;
  final GelSite? gelSite;
  final double? releaseRateUgDay;
  final double? patchWearH;

  DoseExtras copyWith({
    SublingualTier? sublingualTier,
    double? sublingualHoldMin,
    double? sublingualTheta,
    GelSite? gelSite,
    double? releaseRateUgDay,
    double? patchWearH,
  }) =>
      DoseExtras(
        sublingualTier: sublingualTier ?? this.sublingualTier,
        sublingualHoldMin: sublingualHoldMin ?? this.sublingualHoldMin,
        sublingualTheta: sublingualTheta ?? this.sublingualTheta,
        gelSite: gelSite ?? this.gelSite,
        releaseRateUgDay: releaseRateUgDay ?? this.releaseRateUgDay,
        patchWearH: patchWearH ?? this.patchWearH,
      );

  factory DoseExtras.fromJson(Map<String, dynamic> json) => DoseExtras(
        sublingualTier: SublingualTier.fromId(json['sublingual_tier']?.toString()),
        sublingualHoldMin: (json['sublingual_hold_min'] as num?)?.toDouble(),
        sublingualTheta: (json['sublingual_theta'] as num?)?.toDouble(),
        gelSite: GelSite.fromId(json['gel_site']?.toString()),
        releaseRateUgDay: (json['release_rate_ug_day'] as num?)?.toDouble(),
        patchWearH: (json['patch_wear_h'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        if (sublingualTier != null) 'sublingual_tier': sublingualTier!.id,
        if (sublingualHoldMin != null) 'sublingual_hold_min': sublingualHoldMin,
        if (sublingualTheta != null) 'sublingual_theta': sublingualTheta,
        if (gelSite != null) 'gel_site': gelSite!.id,
        if (releaseRateUgDay != null) 'release_rate_ug_day': releaseRateUgDay,
        if (patchWearH != null) 'patch_wear_h': patchWearH,
      };
}

class DurationPhase {
  const DurationPhase({
    this.onsetH,
    this.comeupH,
    this.peakH,
    this.offsetH,
    this.afterH,
    this.totalH,
  });

  final double? onsetH;
  final double? comeupH;
  final double? peakH;
  final double? offsetH;
  final double? afterH;
  final double? totalH;

  factory DurationPhase.fromJson(Map<String, dynamic> json) => DurationPhase(
        onsetH: (json['onset_h'] as num?)?.toDouble(),
        comeupH: (json['comeup_h'] as num?)?.toDouble(),
        peakH: (json['peak_h'] as num?)?.toDouble(),
        offsetH: (json['offset_h'] as num?)?.toDouble(),
        afterH: (json['after_h'] as num?)?.toDouble(),
        totalH: (json['total_h'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        if (onsetH != null) 'onset_h': onsetH,
        if (comeupH != null) 'comeup_h': comeupH,
        if (peakH != null) 'peak_h': peakH,
        if (offsetH != null) 'offset_h': offsetH,
        if (afterH != null) 'after_h': afterH,
        if (totalH != null) 'total_h': totalH,
      };
}

class RouteInfo {
  const RouteInfo({required this.route, required this.unit});

  final String route;
  final String unit;

  factory RouteInfo.fromJson(Map<String, dynamic> json) => RouteInfo(
        route: json['route']?.toString() ?? 'oral',
        unit: json['unit']?.toString() ?? 'mg',
      );

  Map<String, dynamic> toJson() => {'route': route, 'unit': unit};
}

class DrugRecord {
  const DrugRecord({
    required this.drugId,
    required this.name,
    this.zhName,
    this.aliases = const [],
    this.tags = const [],
    this.category,
    this.ddiClass,
    required this.modelType,
    required this.groupId,
    required this.doseUnit,
    required this.routes,
    required this.displayUnit,
    required this.molecularWeight,
    required this.depotModel,
    this.allometricWeight = false,
    this.trackedOnly = false,
    this.estimatedPk = false,
    required this.parameters,
    this.routeParams,
    this.durationPhases,
    required this.source,
  });

  final String drugId;
  final String name;
  final String? zhName;
  final List<String> aliases;
  final List<String> tags;
  final String? category;
  final String? ddiClass;
  final ModelType modelType;
  final String groupId;
  final String doseUnit;
  final List<RouteInfo> routes;
  final String displayUnit;
  final double molecularWeight;
  final bool depotModel;
  final bool allometricWeight;
  final bool trackedOnly;
  final bool estimatedPk;
  final Map<String, double> parameters;
  final Map<String, Map<String, double>>? routeParams;
  final Map<String, DurationPhase>? durationPhases;
  final DrugSource source;

  static DrugSource inferSource(String id) {
    if (id.startsWith('hrt_')) return DrugSource.hrt;
    if (id.startsWith('journal_')) return DrugSource.journal;
    return DrugSource.custom;
  }

  factory DrugRecord.fromRawJson(Map<String, dynamic> raw) {
    final drugId = raw['drug_id']?.toString() ?? '';
    final doseUnit = raw['dose_unit']?.toString() ?? 'mg';
    final rawRoutes = raw['routes'] as List<dynamic>?;
    final routes = (rawRoutes != null && rawRoutes.isNotEmpty)
        ? rawRoutes
            .map((r) => RouteInfo.fromJson(Map<String, dynamic>.from(r as Map)))
            .toList()
        : [RouteInfo(route: 'oral', unit: doseUnit)];
    final modelType = ModelType.fromId(raw['model_type']?.toString());

    final rawParams = raw['parameters'] as Map?;
    final params = <String, double>{};
    rawParams?.forEach((k, v) {
      if (v is num) params[k.toString()] = v.toDouble();
    });

    Map<String, Map<String, double>>? routeParams;
    if (raw['route_params'] is Map) {
      routeParams = {};
      (raw['route_params'] as Map).forEach((k, v) {
        if (v is Map) {
          final inner = <String, double>{};
          v.forEach((ik, iv) {
            if (iv is num) inner[ik.toString()] = iv.toDouble();
          });
          routeParams![k.toString().toLowerCase()] = inner;
        }
      });
    }

    Map<String, DurationPhase>? durationPhases;
    if (raw['duration_phases'] is Map) {
      durationPhases = {};
      (raw['duration_phases'] as Map).forEach((k, v) {
        if (v is Map) {
          durationPhases![k.toString()] =
              DurationPhase.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }

    return DrugRecord(
      drugId: drugId,
      name: raw['name']?.toString() ?? '',
      zhName: raw['zh_name']?.toString(),
      aliases: (raw['aliases'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      tags: (raw['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      category: raw['category']?.toString(),
      ddiClass: raw['ddi_class']?.toString(),
      modelType: modelType,
      groupId: raw['group_id']?.toString() ?? '',
      doseUnit: doseUnit,
      routes: routes,
      displayUnit: raw['display_unit']?.toString() ?? '',
      molecularWeight: (raw['molecular_weight'] as num?)?.toDouble() ?? 0.0,
      depotModel: raw['depot_model'] == true,
      allometricWeight: raw['allometric_weight'] == true,
      trackedOnly: raw['tracked_only'] == true || modelType == ModelType.trackedOnly,
      estimatedPk: raw['estimated_pk'] == true,
      parameters: params,
      routeParams: routeParams,
      durationPhases: durationPhases,
      source: inferSource(drugId),
    );
  }

  Map<String, dynamic> toRawJson() => {
        'drug_id': drugId,
        'name': name,
        if (zhName != null && zhName!.isNotEmpty) 'zh_name': zhName,
        if (aliases.isNotEmpty) 'aliases': aliases,
        if (tags.isNotEmpty) 'tags': tags,
        if (category != null) 'category': category,
        if (ddiClass != null && ddiClass!.isNotEmpty) 'ddi_class': ddiClass,
        'model_type': modelType.id,
        'group_id': groupId,
        'dose_unit': doseUnit,
        'routes': routes.map((r) => r.toJson()).toList(),
        'display_unit': displayUnit,
        'molecular_weight': molecularWeight,
        'depot_model': depotModel,
        if (allometricWeight) 'allometric_weight': true,
        if (trackedOnly) 'tracked_only': true,
        if (estimatedPk) 'estimated_pk': true,
        'parameters': parameters,
        if (routeParams != null) 'route_params': routeParams,
        if (durationPhases != null)
          'duration_phases':
              durationPhases!.map((k, v) => MapEntry(k, v.toJson())),
      };
}

class DoseRecord {
  const DoseRecord({
    required this.doseId,
    required this.drugId,
    required this.doseAmount,
    required this.timestamp,
    required this.route,
    this.inputUnit,
    this.extras,
  });

  final String doseId;
  final String drugId;
  final double doseAmount;
  final double timestamp;
  final String route;
  final String? inputUnit;
  final DoseExtras? extras;

  factory DoseRecord.fromJson(Map<String, dynamic> json) => DoseRecord(
        doseId: json['dose_id']?.toString() ?? '',
        drugId: json['drug_id']?.toString() ?? '',
        doseAmount: (json['dose_amount'] as num?)?.toDouble() ?? 0.0,
        timestamp: (json['timestamp'] as num?)?.toDouble() ?? 0.0,
        route: json['route']?.toString() ?? 'oral',
        inputUnit: json['input_unit']?.toString(),
        extras: json['extras'] is Map
            ? DoseExtras.fromJson(Map<String, dynamic>.from(json['extras'] as Map))
            : null,
      );

  Map<String, dynamic> toJson() => {
        'dose_id': doseId,
        'drug_id': drugId,
        'dose_amount': doseAmount,
        'timestamp': timestamp,
        'route': route,
        if (inputUnit != null) 'input_unit': inputUnit,
        if (extras != null) 'extras': extras!.toJson(),
      };
}

class SimulationOutput {
  const SimulationOutput({
    required this.timeH,
    required this.concentrations,
    required this.drugName,
    this.zhName,
    required this.groupId,
    required this.displayUnit,
    required this.molecularWeight,
  });

  final List<double> timeH;
  final List<double> concentrations;
  final String drugName;
  final String? zhName;
  final String groupId;
  final String displayUnit;
  final double molecularWeight;
}

class CalibrationBand {
  const CalibrationBand({
    required this.calibrated,
    required this.ci95Low,
    required this.ci95High,
    required this.ci68Low,
    required this.ci68High,
  });

  final List<double> calibrated;
  final List<double> ci95Low;
  final List<double> ci95High;
  final List<double> ci68Low;
  final List<double> ci68High;
}

class LabResult {
  const LabResult({
    required this.id,
    required this.timeH,
    required this.concValue,
    required this.unit,
    required this.groupId,
  });

  final String id;
  final double timeH;
  final double concValue;
  final String unit;
  final String groupId;

  factory LabResult.fromJson(Map<String, dynamic> json) => LabResult(
        id: json['id']?.toString() ?? '',
        timeH: (json['time_h'] as num?)?.toDouble() ?? 0.0,
        concValue: (json['conc_value'] as num?)?.toDouble() ?? 0.0,
        unit: json['unit']?.toString() ?? 'pg/mL',
        groupId: json['group_id']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'time_h': timeH,
        'conc_value': concValue,
        'unit': unit,
        'group_id': groupId,
      };
}

class PlanDose {
  const PlanDose({
    required this.drugId,
    required this.drugName,
    required this.doseAmount,
    required this.doseUnit,
    required this.route,
    required this.intervalH,
    required this.durationD,
  });

  final String drugId;
  final String drugName;
  final double doseAmount;
  final String doseUnit;
  final String route;
  final double intervalH;
  final double durationD;

  factory PlanDose.fromJson(Map<String, dynamic> json) => PlanDose(
        drugId: json['drug_id']?.toString() ?? '',
        drugName: json['drugName']?.toString() ?? '',
        doseAmount: (json['dose_amount'] as num?)?.toDouble() ?? 0.0,
        doseUnit: json['dose_unit']?.toString() ?? 'mg',
        route: json['route']?.toString() ?? 'oral',
        intervalH: (json['interval_h'] as num?)?.toDouble() ?? 24.0,
        durationD: (json['duration_d'] as num?)?.toDouble() ?? 7.0,
      );

  Map<String, dynamic> toJson() => {
        'drug_id': drugId,
        'drugName': drugName,
        'dose_amount': doseAmount,
        'dose_unit': doseUnit,
        'route': route,
        'interval_h': intervalH,
        'duration_d': durationD,
      };
}

class PlanReminder {
  const PlanReminder({
    required this.enabled,
    required this.time,
    this.intervalDays,
  });

  final bool enabled;
  final String time;
  final int? intervalDays;

  factory PlanReminder.fromJson(Map<String, dynamic> json) => PlanReminder(
        enabled: json['enabled'] == true,
        time: json['time']?.toString() ?? '09:00',
        intervalDays: (json['intervalDays'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'time': time,
        if (intervalDays != null) 'intervalDays': intervalDays,
      };
}

class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.doses,
    this.reminder,
  });

  final String id;
  final String name;
  final String description;
  final String createdAt;
  final String updatedAt;
  final List<PlanDose> doses;
  final PlanReminder? reminder;

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        createdAt: json['createdAt']?.toString() ?? '',
        updatedAt: json['updatedAt']?.toString() ?? '',
        doses: (json['doses'] as List<dynamic>?)
                ?.map((d) => PlanDose.fromJson(Map<String, dynamic>.from(d as Map)))
                .toList() ??
            const [],
        reminder: json['reminder'] is Map
            ? PlanReminder.fromJson(
                Map<String, dynamic>.from(json['reminder'] as Map),
              )
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'doses': doses.map((d) => d.toJson()).toList(),
        if (reminder != null) 'reminder': reminder!.toJson(),
      };
}
