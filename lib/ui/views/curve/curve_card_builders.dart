import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/engine_store.dart';
import '../../../state/substance_colors_store.dart';
import '../../../state/workbench_store.dart';
import '../../widgets/dose_day_timeline_block.dart';
import '../../widgets/flat_ui.dart';
import 'curve_kpi_widgets.dart';

class PkTileData {
  const PkTileData({
    required this.key,
    required this.color,
    required this.name,
    required this.badgeLabel,
    required this.badgePrimaryTone,
    required this.currentText,
    required this.peakText,
    required this.peakTime,
    required this.severity,
  });

  final String key;
  final Color color;
  final String name;
  final String? badgeLabel;
  final bool badgePrimaryTone;
  final String currentText;
  final String peakText;
  final String peakTime;
  final DoseSeverityInfo? severity;
}

class EffectTileData {
  const EffectTileData({
    required this.drugId,
    required this.color,
    required this.name,
    required this.phase,
    required this.badgeLabel,
    required this.badgePrimaryTone,
    required this.secondaryBadgeLabel,
    required this.currentPct,
    required this.subText,
    required this.severity,
  });

  final String drugId;
  final Color color;
  final String name;
  final EffectPhase phase;
  final String badgeLabel;
  final bool badgePrimaryTone;
  final String? secondaryBadgeLabel;
  final int currentPct;
  final String subText;
  final DoseSeverityInfo? severity;
}

/// Returns true when an effect summary is still active (or upcoming) on Home.
/// Once `phase == EffectPhase.over` and intensity <= 1%, the card hides from
/// Home and remains available in History / DayDetailView.
bool isEffectSummaryActiveForHome(
  EffectSummary summary, {
  required bool applyTolerance,
}) {
  final intensity = applyTolerance
      ? summary.currentIntensity
      : (summary.rawCurrentIntensity ?? summary.currentIntensity);
  return summary.phase != EffectPhase.over || intensity > 0.01;
}

/// Returns true when a PK summary is active enough for the Home dashboard:
/// current concentration is at least 0.5% of peak (and > 0.01 pg/mL), OR a
/// dose for this substance group occurred within the past 48 hours (or future).
bool isPkSummaryActiveForHome(
  SubstanceSummary summary, {
  required List<DisplayDose> doses,
  required List<DrugRecord> allDrugs,
  required double nowH,
}) {
  final cur = summary.calibratedCurrent ?? summary.current;
  final peak = summary.calibratedPeak ?? summary.peak;
  final curInPgMl = convertConcentration(cur, summary.unit, 'pg/mL');
  if (cur.isFinite &&
      cur > 0 &&
      curInPgMl > 0.01 &&
      peak > 0 &&
      cur >= peak * 0.005) {
    return true;
  }

  final groupKey = summary.groupId.isNotEmpty
      ? summary.groupId.toLowerCase()
      : summary.name.toLowerCase();
  final nameKey = summary.name.toLowerCase();
  final drugGroupById = <String, String>{
    for (final d in allDrugs)
      d.drugId: (d.groupId.isNotEmpty ? d.groupId : d.drugId).toLowerCase(),
  };
  for (final dose in doses) {
    final doseGroup = drugGroupById[dose.drugId] ?? dose.drugId.toLowerCase();
    if (doseGroup == groupKey || dose.drugName.toLowerCase() == nameKey) {
      if (dose.timeH >= nowH - 48.0) {
        return true;
      }
    }
  }
  return false;
}

List<PkTileData> buildPkTileList(
  ValenceAppController ctrl,
  List<DrugRecord> allDrugs,
  TvpMessages msg,
  VlLocale loc, {
  bool includeInactive = false,
  double? nowH,
}) {
  final effectiveNowH =
      nowH ?? DateTime.now().millisecondsSinceEpoch / 3600000.0;
  final doses = ctrl.engine.doses;
  return [
    for (final s in ctrl.engine.summaries)
      if (includeInactive ||
          isPkSummaryActiveForHome(
            s,
            doses: doses,
            allDrugs: allDrugs,
            nowH: effectiveNowH,
          ))
        _buildSinglePkTile(ctrl, s, allDrugs, msg, loc),
  ];
}

PkTileData _buildSinglePkTile(
  ValenceAppController ctrl,
  SubstanceSummary s,
  List<DrugRecord> allDrugs,
  TvpMessages msg,
  VlLocale loc,
) {
  DrugRecord? matched;
  for (final d in allDrugs) {
    if ((s.groupId.isNotEmpty &&
            (d.groupId == s.groupId || d.drugId == s.groupId)) ||
        d.name == s.name ||
        (s.zhName != null && d.zhName == s.zhName) ||
        d.groupId == s.name) {
      matched = d;
      break;
    }
  }
  final colorKey = resolveSubstanceColorKey(groupId: s.groupId, name: s.name);
  return PkTileData(
    key: s.name,
    color: ctrl.colors.getSubstanceFlutterColor(colorKey),
    name: matched != null
        ? getDrugPrimaryName(matched, loc)
        : getDrugPrimaryNameFromParts(
            name: s.name,
            zhName: s.zhName,
            locale: loc,
          ),
    badgeLabel: s.hasCalibration ? msg.curve.calibratedBadge : null,
    badgePrimaryTone: false,
    currentText: formatConcentration(s.calibratedCurrent ?? s.current, s.unit),
    peakText: formatConcentration(s.calibratedPeak ?? s.peak, s.unit),
    peakTime: formatCompactDateTimeFromHours(s.peakTimeH),
    severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
  );
}

List<EffectTileData> buildEffectTileList(
  ValenceAppController ctrl,
  List<EffectSummary> summaries, {
  required bool applyTolerance,
  required TvpMessages msg,
  required VlLocale loc,
}) {
  return [
    for (final s in summaries)
      _buildSingleEffectTile(
        ctrl,
        s,
        applyTolerance: applyTolerance,
        msg: msg,
        loc: loc,
      ),
  ];
}

EffectTileData _buildSingleEffectTile(
  ValenceAppController ctrl,
  EffectSummary s, {
  required bool applyTolerance,
  required TvpMessages msg,
  required VlLocale loc,
}) {
  final matched = ctrl.engine.getDrug(s.drugId);
  final colorKey = resolveSubstanceColorKey(
    groupId: matched?.groupId,
    drugId: s.drugId,
    name: s.name,
  );
  final curIntensity = applyTolerance
      ? s.currentIntensity
      : (s.rawCurrentIntensity ?? s.currentIntensity);

  String badgeLabel;
  bool badgePrimaryTone;
  String? secondaryBadgeLabel;
  if (s.pdMode == PdMode.occupancy &&
      s.phase != EffectPhase.over &&
      s.phase != EffectPhase.upcoming) {
    final zone = evaluateMaintenanceEffectZone(
      curIntensity,
      low: s.therapeuticLow ?? kSertTherapeuticLow,
      high: s.therapeuticHigh ?? kSertTherapeuticHigh,
    );
    badgePrimaryTone = zone == TherapeuticZoneStatus.above;
    badgeLabel = msg.clinical.therapeuticZoneLabel(zone);
    if (s.currentSecondaryOccupancy != null &&
        s.currentSecondaryOccupancy! >= kNetActivationThreshold) {
      secondaryBadgeLabel = 'NE ${(s.currentSecondaryOccupancy! * 100).round()}%';
    }
  } else if (s.cautionLevel != null && curIntensity >= s.cautionLevel!) {
    badgePrimaryTone = true;
    badgeLabel = msg.clinical.highRiskBadgeLabel;
  } else {
    badgeLabel = getLocalizedEffectPhaseLabel(s.phase, loc);
    badgePrimaryTone = s.phase == EffectPhase.peak;
  }

  final peakPct =
      ((applyTolerance
                  ? s.peakIntensity
                  : (s.rawPeakIntensity ?? s.peakIntensity)) *
              100)
          .round();
  final peakTime = formatCompactDateTimeFromHours(s.peakTimeH);
  final overTime = formatCompactDateTimeFromHours(s.overTimeH);
  final showOnsetProgress =
      s.pdMode == PdMode.occupancy &&
      s.currentClinicalOnset != null &&
      curIntensity > 0.05 &&
      (curIntensity - s.currentClinicalOnset!) >= 0.06;
  final subText = showOnsetProgress
      ? msg.clinical.steadyOnsetPeakSub(
          peakPct,
          peakTime,
          (s.currentClinicalOnset! * 100).round(),
        )
      : msg.curve.effectPeakText(peakPct, peakTime, overTime);

  return EffectTileData(
    drugId: s.drugId,
    color: ctrl.colors.getSubstanceFlutterColor(colorKey),
    name: getDrugPrimaryNameFromParts(
      drugId: s.drugId,
      name: s.name,
      zhName: s.zhName,
      locale: loc,
    ),
    phase: s.phase,
    badgeLabel: badgeLabel,
    badgePrimaryTone: badgePrimaryTone,
    secondaryBadgeLabel: secondaryBadgeLabel,
    currentPct: (curIntensity * 100).round(),
    subText: subText,
    severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
  );
}

String buildOccupancyHeaderMeta(List<EffectSummary> occupancySummaries) {
  final targets = <String>[
    if (occupancySummaries.any((s) => s.targetGroup == PdTargetGroup.sert))
      'SERT',
    if (occupancySummaries.any(
      (s) =>
          s.currentSecondaryOccupancy != null &&
          s.currentSecondaryOccupancy! >= 0.15,
    ))
      'NET',
    if (occupancySummaries.any((s) => s.targetGroup == PdTargetGroup.d2)) 'D2',
  ];
  final firstOcc = occupancySummaries.isNotEmpty
      ? occupancySummaries.first
      : null;
  final windowMeta =
      (firstOcc?.therapeuticLow != null && firstOcc?.therapeuticHigh != null)
      ? '${(firstOcc!.therapeuticLow! * 100).round()}%–${(firstOcc.therapeuticHigh! * 100).round()}%'
      : '';
  return [
    if (targets.isNotEmpty) targets.join(' / '),
    if (windowMeta.isNotEmpty) windowMeta,
  ].join(' · ');
}

List<DisplayDose> filterTodayDoses(List<DisplayDose> doses, DateTime now) {
  final filtered = doses.where((d) {
    final dt = DateTime.fromMillisecondsSinceEpoch(
      (d.timestamp * 1000.0).round(),
    );
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return filtered;
}

/// Unified chart + KPI grid stack shared by PK, subjective effect, and
/// target occupancy dashboard cards.
class ChartWithKpiSection extends StatelessWidget {
  const ChartWithKpiSection({
    super.key,
    required this.chart,
    required this.kpiTiles,
  });

  final Widget chart;
  final List<Widget> kpiTiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(child: chart),
        if (kpiTiles.isNotEmpty) ...[
          const SizedBox(height: 10),
          CurveKpiGrid(children: kpiTiles),
        ],
      ],
    );
  }
}

/// Today's dose timeline card content extracted from `CurveWorkspace`.
class TodayDosesTimelineCard extends StatelessWidget {
  const TodayDosesTimelineCard({
    super.key,
    required this.ctrl,
    required this.doses,
    required this.allDrugs,
    required this.msg,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final List<DisplayDose> doses;
  final List<DrugRecord> allDrugs;
  final TvpMessages msg;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final map = <String, List<DisplayDose>>{};
    for (final d in doses) {
      map.putIfAbsent(formatDateGroup(d.timestamp), () => []).add(d);
    }
    final groups = map.entries.map((e) {
      final firstDt = DateTime.fromMillisecondsSinceEpoch(
        (e.value.first.timestamp * 1000.0).round(),
      );
      return (
        dateLabel: e.key,
        dayDate: DateTime(firstDt.year, firstDt.month, firstDt.day),
        doses: e.value,
      );
    }).toList();
    final editingDoseId = ctrl.workbench.editingDoseId;
    final editingInSheet =
        ctrl.workbench.mobileSheet?.kind == MobileSheetKind.editDose;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var gi = 0; gi < groups.length; gi++)
          DoseDayTimelineBlock(
            dateLabel: groups[gi].dateLabel,
            isFirstGroup: gi == 0,
            isLastGroup: gi == groups.length - 1,
            editTooltip: msg.tabs.editDose,
            onOpenDayDetail: () =>
                ctrl.workbench.openDayDetail(groups[gi].dayDate, loc),
            onEditDose: (d) => ctrl.workbench.openDoseInspector(d.doseId, loc),
            entries: [
              for (final d in groups[gi].doses)
                _buildEntry(d, editingInSheet && editingDoseId == d.doseId),
            ],
          ),
      ],
    );
  }

  DoseDayTimelineEntry _buildEntry(DisplayDose d, bool isEditing) {
    final matched = ctrl.engine.getDrug(d.drugId);
    final colorKey = resolveSubstanceColorKey(
      groupId: matched?.groupId,
      drugId: d.drugId,
      name: d.drugName,
    );
    return DoseDayTimelineEntry(
      dose: d,
      timeText: formatTimeHM(d.timestamp),
      dotColor: ctrl.colors.getSubstanceFlutterColor(colorKey),
      title: resolveDisplayDrugName(d.drugId, d.drugName, allDrugs, loc),
      subtitle:
          '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · ${getLocalizedRouteLabel(d.routeOfAdministration, loc)}',
      isEditing: isEditing,
    );
  }
}
