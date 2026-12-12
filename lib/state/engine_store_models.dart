part of 'engine_store.dart';

List<DrugRecord> _parseDrugTexts(List<String> texts) {
  final records = <DrugRecord>[];
  for (final text in texts) {
    final decoded = jsonDecode(text);
    if (decoded is! List) continue;
    for (final raw in decoded) {
      if (raw is Map) {
        records.add(DrugRecord.fromRawJson(Map<String, dynamic>.from(raw)));
      }
    }
  }
  return records;
}

const int _isolateParseThresholdChars = 32768;

Future<List<DrugRecord>> _parseDrugTextsOffMain(List<String> texts) {
  var totalChars = 0;
  for (final text in texts) {
    totalChars += text.length;
  }
  // Avoid spawning background isolates in debug mode: IDE/DAP debuggers launch
  // with --pause-isolates-on-start, which pauses each spawned compute() worker
  // during startup while main awaits it (freezing on a blank first frame).
  if (kIsWeb || kDebugMode || totalChars < _isolateParseThresholdChars) {
    return Future<List<DrugRecord>>.value(_parseDrugTexts(texts));
  }
  return compute(_parseDrugTexts, texts);
}

enum EngineUndoKind { dose, labResult, plan }

class EngineUndoEntry {
  const EngineUndoEntry({
    required this.kind,
    required this.label,
    required this.deletedAt,
    this.dose,
    this.labResult,
    this.plan,
    this.planIndex,
  });

  final EngineUndoKind kind;
  final String label;
  final DateTime deletedAt;
  final DoseRecord? dose;
  final LabResult? labResult;
  final Plan? plan;
  final int? planIndex;
}

class DisplayDose {
  const DisplayDose({
    required this.doseId,
    required this.drugId,
    required this.doseAmount,
    required this.displayAmount,
    required this.displayUnit,
    required this.timestamp,
    required this.timeH,
    required this.routeOfAdministration,
    required this.drugName,
    this.extras,
    this.memberId,
  });

  final String doseId;
  final String drugId;
  final double doseAmount;
  final double displayAmount;
  final String displayUnit;
  final double timestamp; // epoch seconds
  final double timeH; // epoch hours
  final String routeOfAdministration;
  final String drugName;
  final DoseExtras? extras;
  final String? memberId;
}

class SubstanceSummary {
  const SubstanceSummary({
    required this.name,
    this.zhName,
    required this.groupId,
    required this.unit,
    required this.peak,
    required this.peakTimeH,
    required this.current,
    required this.hasCalibration,
    this.calibratedCurrent,
    this.calibratedPeak,
  });

  final String name;
  final String? zhName;
  final String groupId;
  final String unit;
  final double peak;
  final double peakTimeH;
  final double current;
  final bool hasCalibration;
  final double? calibratedCurrent;
  final double? calibratedPeak;
}

class EffectSummary {
  const EffectSummary({
    required this.drugId,
    required this.name,
    this.zhName,
    required this.hasExactDuration,
    required this.doseCount,
    required this.currentIntensity,
    required this.peakIntensity,
    required this.peakTimeH,
    required this.overTimeH,
    required this.phase,
    required this.latestRoute,
    this.currentReceptorR = 1.0,
    this.rawCurrentIntensity,
    this.rawPeakIntensity,
    this.pdMode = PdMode.acuteTolerance,
    this.targetGroup = PdTargetGroup.individual,
    this.therapeuticLow,
    this.therapeuticHigh,
    this.cautionLevel,
    this.currentSecondaryOccupancy,
    this.currentClinicalOnset,
  });

  final String drugId;
  final String name;
  final String? zhName;
  final bool hasExactDuration;
  final int doseCount;
  final double currentIntensity;
  final double peakIntensity;
  final double peakTimeH;
  final double overTimeH;
  final EffectPhase phase;
  final String latestRoute;
  final double currentReceptorR;
  final double? rawCurrentIntensity;
  final double? rawPeakIntensity;
  final PdMode pdMode;
  final PdTargetGroup targetGroup;
  final double? therapeuticLow;
  final double? therapeuticHigh;
  final double? cautionLevel;
  final double? currentSecondaryOccupancy;
  final double? currentClinicalOnset;

  bool get isMaintenance => pdMode == PdMode.occupancy;
}

