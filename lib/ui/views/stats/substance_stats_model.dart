import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';

enum StatsMetricMode { count, commonDoses }

enum StatsTimeWindow { d14, d30, w8, w26, m12 }

class StatsBarSlice {
  const StatsBarSlice({
    required this.colorKey,
    required this.color,
    required this.name,
    required this.value,
  });

  final String colorKey;
  final Color color;
  final String name;
  final double value;
}

class StatsTimeBucket {
  const StatsTimeBucket({
    required this.start,
    required this.end,
    required this.label,
    required this.slices,
  });

  final DateTime start;
  final DateTime end;
  final String label;
  final List<StatsBarSlice> slices;

  double get total {
    var s = 0.0;
    for (final sl in slices) {
      s += sl.value;
    }
    return s;
  }
}

class StatsSubstanceSummary {
  const StatsSubstanceSummary({
    required this.colorKey,
    required this.drugId,
    required this.name,
    required this.color,
    required this.count,
    required this.commonDoses,
    required this.totalDisplayAmount,
    required this.displayUnit,
    required this.hasUniformUnit,
  });

  final String colorKey;
  final String drugId;
  final String name;
  final Color color;
  final int count;
  final double commonDoses;
  final double totalDisplayAmount;
  final String displayUnit;
  final bool hasUniformUnit;
}

/// Computes normalized common-dose equivalents (`cd`) for a recorded dose.
double computeCommonDoseEquivalent(DisplayDose dose, DrugRecord? drug) {
  if (dose.routeOfAdministration.toLowerCase() == 'patchremove') return 0.0;
  final tiers = getDosageTiers(drug, dose.routeOfAdministration);
  if (tiers != null && tiers.common > 0) {
    final density = drug?.parameters['density_g_per_ml'] ?? 1.0;
    final inTierUnit = mgToDoseUnit(
      dose.doseAmount,
      tiers.unit,
      densityGPerMl: density,
    );
    if (inTierUnit > 0) {
      return (inTierUnit / tiers.common).clamp(0.05, 50.0);
    }
  }
  return 1.0;
}

/// Aggregates recorded doses into stacked time buckets and per-substance totals
/// over [window]. Shared between the home 30-day preview card and the full
/// statistics secondary page.
({
  DateTime rangeStart,
  DateTime rangeEnd,
  List<StatsTimeBucket> buckets,
  List<StatsSubstanceSummary> substances,
})
computeSubstanceUsageStats({
  required ValenceAppController ctrl,
  required VlLocale loc,
  required StatsTimeWindow window,
  required StatsMetricMode metric,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final allDrugs = ctrl.engine.allDrugs;

  final List<({DateTime start, DateTime end, String label})> slots = [];
  late final DateTime rangeStart;
  final rangeEnd = DateTime(today.year, today.month, today.day + 1);

  switch (window) {
    case StatsTimeWindow.d14:
    case StatsTimeWindow.d30:
      final days = window == StatsTimeWindow.d14 ? 14 : 30;
      rangeStart = DateTime(today.year, today.month, today.day - (days - 1));
      for (var i = 0; i < days; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month, rangeStart.day + i);
        final e = DateTime(s.year, s.month, s.day + 1);
        slots.add((start: s, end: e, label: '${s.month}/${s.day}'));
      }
    case StatsTimeWindow.w8:
    case StatsTimeWindow.w26:
      final weeks = window == StatsTimeWindow.w8 ? 8 : 26;
      final endMon = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - DateTime.monday),
      );
      rangeStart = DateTime(endMon.year, endMon.month, endMon.day - (weeks - 1) * 7);
      for (var i = 0; i < weeks; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month, rangeStart.day + i * 7);
        final e = DateTime(s.year, s.month, s.day + 7);
        slots.add((start: s, end: e, label: '${s.month}/${s.day}'));
      }
    case StatsTimeWindow.m12:
      rangeStart = DateTime(today.year, today.month - 11, 1);
      for (var i = 0; i < 12; i++) {
        final s = DateTime(rangeStart.year, rangeStart.month + i, 1);
        final e = DateTime(s.year, s.month + 1, 1);
        final lbl = getTvpMessages(loc).toleranceStats.monthLabel(s.month);
        slots.add((start: s, end: e, label: lbl));
      }
  }

  final totalsByKey =
      <
        String,
        ({
          String drugId,
          String name,
          Color color,
          int count,
          double cd,
          double amount,
          String unit,
          bool uniformUnit,
        })
      >{};

  final bucketMaps = List.generate(slots.length, (_) => <String, double>{});

  for (final d in ctrl.engine.doses) {
    final dt = DateTime.fromMillisecondsSinceEpoch(
      (d.timestamp * 1000.0).round(),
    );
    if (dt.isBefore(rangeStart) || !dt.isBefore(rangeEnd)) continue;

    final matched = ctrl.engine.getDrug(d.drugId);
    final colorKey = resolveSubstanceColorKey(
      groupId: matched?.groupId,
      drugId: d.drugId,
      name: d.drugName,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = resolveDisplayDrugName(d.drugId, d.drugName, allDrugs, loc);
    final cd = computeCommonDoseEquivalent(d, matched);
    final val = metric == StatsMetricMode.count ? 1.0 : cd;

    final prev = totalsByKey[colorKey];
    if (prev == null) {
      totalsByKey[colorKey] = (
        drugId: d.drugId,
        name: name,
        color: color,
        count: 1,
        cd: cd,
        amount: d.displayAmount,
        unit: d.displayUnit,
        uniformUnit: true,
      );
    } else {
      final sameUnit = prev.uniformUnit && prev.unit == d.displayUnit;
      totalsByKey[colorKey] = (
        drugId: prev.drugId,
        name: prev.name,
        color: prev.color,
        count: prev.count + 1,
        cd: prev.cd + cd,
        amount: sameUnit ? prev.amount + d.displayAmount : prev.amount,
        unit: prev.unit,
        uniformUnit: sameUnit,
      );
    }

    for (var i = 0; i < slots.length; i++) {
      if (!dt.isBefore(slots[i].start) && dt.isBefore(slots[i].end)) {
        bucketMaps[i][colorKey] = (bucketMaps[i][colorKey] ?? 0.0) + val;
        break;
      }
    }
  }

  final substances = [
    for (final e in totalsByKey.entries)
      StatsSubstanceSummary(
        colorKey: e.key,
        drugId: e.value.drugId,
        name: e.value.name,
        color: e.value.color,
        count: e.value.count,
        commonDoses: e.value.cd,
        totalDisplayAmount: e.value.amount,
        displayUnit: e.value.unit,
        hasUniformUnit: e.value.uniformUnit,
      ),
  ]..sort((a, b) {
      final va = metric == StatsMetricMode.count ? a.count.toDouble() : a.commonDoses;
      final vb = metric == StatsMetricMode.count ? b.count.toDouble() : b.commonDoses;
      return vb.compareTo(va);
    });

  final rank = <String, int>{
    for (var i = 0; i < substances.length; i++) substances[i].colorKey: i,
  };
  final byKey = <String, StatsSubstanceSummary>{
    for (final s in substances) s.colorKey: s,
  };

  final buckets = <StatsTimeBucket>[];
  for (var i = 0; i < slots.length; i++) {
    final m = bucketMaps[i];
    final keys = m.keys.toList()
      ..sort((a, b) => (rank[a] ?? 999).compareTo(rank[b] ?? 999));
    buckets.add(
      StatsTimeBucket(
        start: slots[i].start,
        end: slots[i].end,
        label: slots[i].label,
        slices: [
          for (final k in keys)
            StatsBarSlice(
              colorKey: k,
              color: byKey[k]!.color,
              name: byKey[k]!.name,
              value: m[k]!,
            ),
        ],
      ),
    );
  }

  return (
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
    buckets: buckets,
    substances: substances,
  );
}
