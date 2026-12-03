import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../../state/workbench_store.dart';
import '../charts/valence_effect_chart.dart';
import '../charts/valence_pk_chart.dart';
import '../widgets/flat_ui.dart';
import '../widgets/tolerance_timeline_chart.dart';
import 'curve_workspace.dart';

/// Secondary page displaying a single calendar day's 00:00–24:00 PK curve,
/// pharmacodynamic effect curve, substance summary cards, and recorded doses.
class DayDetailView extends StatelessWidget {
  const DayDetailView({
    super.key,
    required this.dayKey,
    this.inSheet = false,
  });

  final String dayKey;
  final bool inSheet;

  String _pkTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Blood Concentration',
    VlLocale.zhTW => '當日血藥濃度曲線',
    VlLocale.ja => '当日の血中濃度曲線',
    VlLocale.zhCN => '当日血药浓度曲线',
  };

  String _effectTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Subjective Effect Curve',
    VlLocale.zhTW => '當日主觀藥效曲線',
    VlLocale.ja => '当日の主観薬効曲線',
    VlLocale.zhCN => '当日主观药效曲线',
  };

  String _occupancyTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Target Occupancy',
    VlLocale.zhTW => '當日靶點佔有率',
    VlLocale.ja => '当日の標的占有率',
    VlLocale.zhCN => '当日靶点占有率',
  };

  String _dosesTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Recorded Doses',
    VlLocale.zhTW => '當日用藥記錄',
    VlLocale.ja => '当日の服用記録',
    VlLocale.zhCN => '当日用药记录',
  };

  String _dayPeakSub(VlLocale loc, String peakTime, String avgText) =>
      switch (loc) {
        VlLocale.en => 'Peak $peakTime · Avg $avgText',
        VlLocale.zhTW => '峰值 $peakTime · 均濃 $avgText',
        VlLocale.ja => 'ピーク $peakTime · 平均 $avgText',
        VlLocale.zhCN => '峰值 $peakTime · 均浓 $avgText',
      };

  String _dayEffectSub(VlLocale loc, String peakTime, int doseCount) =>
      switch (loc) {
        VlLocale.en => 'Peak $peakTime · $doseCount dose(s)',
        VlLocale.zhTW => '峰值 $peakTime · $doseCount 次用藥',
        VlLocale.ja => 'ピーク $peakTime · $doseCount 回',
        VlLocale.zhCN => '峰值 $peakTime · $doseCount 次用药',
      };

  String _peakBadge(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Peak',
    VlLocale.zhTW => '當日峰值',
    VlLocale.ja => '当日ピーク',
    VlLocale.zhCN => '当日峰值',
  };

  String _accumToleranceTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Accumulated Tolerance',
    VlLocale.zhTW => '截至此處累積的耐受性',
    VlLocale.ja => 'この時点までの累積耐性',
    VlLocale.zhCN => '截至此处累积的耐受性',
  };

  String _pastMonthMeta(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Past 1 month',
    VlLocale.zhTW => '過去 1 個月',
    VlLocale.ja => '過去 1 ヶ月',
    VlLocale.zhCN => '过去 1 个月',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final dayDate = parseDayKey(dayKey);
    final dayStartH = dateTimeToEpochHours(
      DateTime(dayDate.year, dayDate.month, dayDate.day),
    );
    final dayEndH = dateTimeToEpochHours(
      DateTime(dayDate.year, dayDate.month, dayDate.day + 1),
    );

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.prefs,
        ctrl.locale,
        ctrl.workbench,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
        final allDrugs = ctrl.engine.allDrugs;
        final editingDoseId = ctrl.workbench.editingDoseId;

        final dayDoses = ctrl.engine.doses.where((d) {
          final dt = DateTime.fromMillisecondsSinceEpoch(
            (d.timestamp * 1000.0).round(),
          );
          return dt.year == dayDate.year &&
              dt.month == dayDate.month &&
              dt.day == dayDate.day;
        }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));

        final dayDrugIds = {for (final d in dayDoses) d.drugId};
        final dayGroupIds = <String>{};
        for (final d in dayDoses) {
          final rec = ctrl.engine.getDrug(d.drugId);
          if (rec != null && rec.groupId.isNotEmpty) {
            dayGroupIds.add(rec.groupId);
          }
        }

        // Build per-day PK substance cards
        final pkTiles = <({
          String key,
          Color color,
          String name,
          bool hasCalibration,
          String valueText,
          String subText,
          DoseSeverityInfo? severity,
        })>[];

        for (final r in ctrl.engine.rawResults) {
          final band = ctrl.engine.calibrationBands[r.drugName];
          final values =
              band != null && band.calibrated.length == r.timeH.length
              ? band.calibrated
              : r.concentrations;

          var peak = 0.0;
          var peakH = dayStartH;
          var sum = 0.0;
          const steps = 48;
          for (var i = 0; i <= steps; i++) {
            final probeH = dayStartH + (dayEndH - dayStartH) * (i / steps);
            final v = interpolateConcentration(r.timeH, values, probeH) ?? 0.0;
            sum += v;
            if (v > peak) {
              peak = v;
              peakH = probeH;
            }
          }
          // Also check native sample points inside [dayStartH, dayEndH] so sharp spikes aren't missed.
          for (var i = 0; i < r.timeH.length && i < values.length; i++) {
            final th = r.timeH[i];
            if (th >= dayStartH && th <= dayEndH && values[i] > peak) {
              peak = values[i];
              peakH = th;
            }
          }
          final avg = sum / (steps + 1);
          final dosedToday =
              dayGroupIds.contains(r.groupId) || dayDrugIds.contains(r.drugName);
          if (peak <= 1e-6 && !dosedToday) continue;

          DrugRecord? matched;
          for (final d in allDrugs) {
            if (d.name == r.drugName ||
                (r.zhName != null && d.zhName == r.zhName) ||
                (r.groupId.isNotEmpty && d.groupId == r.groupId)) {
              matched = d;
              break;
            }
          }
          final colorKey = resolveSubstanceColorKey(
            groupId: r.groupId,
            drugId: matched?.drugId,
            name: r.drugName,
          );
          final unit = r.displayUnit.isNotEmpty ? r.displayUnit : 'mg/L';
          final peakTimeStr = formatTimeHM(peakH * 3600.0);
          pkTiles.add((
            key: r.drugName,
            color: ctrl.colors.getSubstanceFlutterColor(colorKey),
            name: matched != null
                ? getDrugPrimaryName(matched, loc)
                : getDrugPrimaryNameFromParts(
                    name: r.drugName,
                    zhName: r.zhName,
                    locale: loc,
                  ),
            hasCalibration: band != null,
            valueText: formatConcentration(peak, unit),
            subText: _dayPeakSub(
              loc,
              peakTimeStr,
              formatConcentration(avg, unit),
            ),
            severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
          ));
        }

        // Build per-day Subjective Effect & Target Occupancy cards separately
        final acuteEffTiles = <({
          String drugId,
          Color color,
          String name,
          int peakPct,
          String subText,
          DoseSeverityInfo? severity,
        })>[];
        final occEffTiles = <({
          String drugId,
          Color color,
          String name,
          int peakPct,
          String badgeLabel,
          bool badgePrimaryTone,
          String subText,
          DoseSeverityInfo? severity,
        })>[];

        for (final s in ctrl.engine.effectSeries) {
          var peak = 0.0;
          var peakH = dayStartH;
          const steps = 48;
          for (var i = 0; i <= steps; i++) {
            final probeH = dayStartH + (dayEndH - dayStartH) * (i / steps);
            final intensity = s.interpolateIntensity(
              probeH,
              applyTolerance: applyTolerance,
            );
            if (intensity > peak) {
              peak = intensity;
              peakH = probeH;
            }
          }
          final effArr = applyTolerance
              ? s.intensity
              : (s.rawIntensity.isNotEmpty ? s.rawIntensity : s.intensity);
          for (var i = 0; i < s.timeH.length && i < effArr.length; i++) {
            final th = s.timeH[i];
            if (th >= dayStartH && th <= dayEndH && effArr[i] > peak) {
              peak = effArr[i];
              peakH = th;
            }
          }
          final dayCount = s.doses
              .where((d) => d.timeH >= dayStartH && d.timeH < dayEndH)
              .length;
          if (peak <= 1e-4 && dayCount == 0) continue;

          final matched = ctrl.engine.getDrug(s.drugId);
          final colorKey = resolveSubstanceColorKey(
            groupId: matched?.groupId,
            drugId: s.drugId,
            name: s.name,
          );
          final displayName = getDrugPrimaryNameFromParts(
            drugId: s.drugId,
            name: s.name,
            zhName: s.zhName,
            locale: loc,
          );
          final subText = _dayEffectSub(
            loc,
            formatTimeHM(peakH * 3600.0),
            dayCount > 0 ? dayCount : s.doses.length,
          );
          final sev = buildDoseSeverityBadge(drug: matched, ctrl: ctrl);

          if (s.pdMode == PdMode.occupancy) {
            final zone = evaluateMaintenanceEffectZone(
              peak,
              low: s.therapeuticLow ?? kSertTherapeuticLow,
              high: s.therapeuticHigh ?? kSertTherapeuticHigh,
            );
            final zLabel = switch ((zone, loc)) {
              (TherapeuticZoneStatus.inRange, VlLocale.en) => 'In Window',
              (TherapeuticZoneStatus.inRange, VlLocale.zhTW) => '治療窗內',
              (TherapeuticZoneStatus.inRange, VlLocale.ja) => '治療域内',
              (TherapeuticZoneStatus.inRange, VlLocale.zhCN) => '治疗窗内',
              (TherapeuticZoneStatus.below, VlLocale.en) => 'Below Window',
              (TherapeuticZoneStatus.below, VlLocale.zhTW) => '低於治療窗',
              (TherapeuticZoneStatus.below, VlLocale.ja) => '治療域未満',
              (TherapeuticZoneStatus.below, VlLocale.zhCN) => '低于治疗窗',
              (TherapeuticZoneStatus.above, VlLocale.en) => 'Above Window',
              (TherapeuticZoneStatus.above, VlLocale.zhTW) => '高於治療窗',
              (TherapeuticZoneStatus.above, VlLocale.ja) => '治療域超過',
              (TherapeuticZoneStatus.above, VlLocale.zhCN) => '高于治疗窗',
            };
            occEffTiles.add((
              drugId: s.drugId,
              color: ctrl.colors.getSubstanceFlutterColor(colorKey),
              name: displayName,
              peakPct: (peak * 100).round(),
              badgeLabel: zLabel,
              badgePrimaryTone: zone == TherapeuticZoneStatus.above,
              subText: subText,
              severity: sev,
            ));
          } else {
            acuteEffTiles.add((
              drugId: s.drugId,
              color: ctrl.colors.getSubstanceFlutterColor(colorKey),
              name: displayName,
              peakPct: (peak * 100).round(),
              subText: subText,
              severity: sev,
            ));
          }
        }

        final showAcuteEffects =
            ctrl.prefs.showEffectCurve && acuteEffTiles.isNotEmpty;
        final showOccupancyEffects =
            ctrl.prefs.showEffectCurve && occEffTiles.isNotEmpty;
        final showPk =
            pkTiles.isNotEmpty || (!showAcuteEffects && !showOccupancyEffects);

        // Accumulated tolerance timeline up to the end of this day (like Journal screenshot 4)
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final hereH = dayDoses.isNotEmpty
            ? dayDoses.first.timeH
            : (dayStartH + 12.0);
        final tolWindowEndH = math.max(dayEndH, nowH) + 5.0 * 24.0;
        final tolWindowStartH = tolWindowEndH - 35.0 * 24.0;
        final doseRecords = [
          for (final d in ctrl.engine.doses)
            DoseRecord(
              doseId: d.doseId,
              drugId: d.drugId,
              doseAmount: d.doseAmount,
              timestamp: d.timeH,
              route: d.routeOfAdministration,
              inputUnit: d.displayUnit,
              extras: d.extras,
            ),
        ];
        final tolStates = computeToleranceStates(
          doses: doseRecords,
          resolveDrug: ctrl.engine.getDrug,
          referenceTimeH: hereH,
          pkResults: ctrl.engine.rawResults,
          effectSeries: ctrl.engine.effectSeries,
          weightKg: ctrl.engine.weight,
          upToTimeH: dayEndH,
          windowStartH: tolWindowStartH,
          windowEndH: tolWindowEndH,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!inSheet) ...[
              WorkspaceViewHeader(
                title: formatDayDisplay(dayDate),
                badge: msg.curve.recentCount(dayDoses.length),
              ),
              const SizedBox(height: 12),
            ],
            if (showPk) ...[
              FlatSectionHeader(title: _pkTitle(loc)),
              const SizedBox(height: 6),
              RepaintBoundary(
                child: ValencePkChart(
                  key: ValueKey('day-pk-$dayKey'),
                  anchorDayStartH: dayStartH,
                  windowOptions: const [PkTimeWindow.day, PkTimeWindow.h48],
                  initialWindow: PkTimeWindow.day,
                  showToolbar: true,
                  showScrubber: true,
                  borderless: true,
                ),
              ),
              if (pkTiles.isNotEmpty) ...[
                const SizedBox(height: 10),
                CurveKpiGrid(
                  children: [
                    for (final tile in pkTiles)
                      CurveKpiTileCard(
                        stripeColor: tile.color,
                        title: tile.name,
                        badgeLabel: tile.hasCalibration
                            ? msg.curve.calibratedBadge
                            : _peakBadge(loc),
                        badgePrimaryTone: !tile.hasCalibration,
                        valueText: tile.valueText,
                        subText: tile.subText,
                        severity: tile.severity,
                      ),
                  ],
                ),
              ],
            ],
            if (showAcuteEffects) ...[
              if (showPk) const SizedBox(height: 14),
              FlatSectionHeader(title: _effectTitle(loc)),
              const SizedBox(height: 6),
              RepaintBoundary(
                child: ValenceEffectChart(
                  key: ValueKey('day-eff-$dayKey'),
                  kind: EffectChartKind.subjective,
                  anchorDayStartH: dayStartH,
                  windowOptions: const [EffectWindow.day, EffectWindow.h48],
                  initialWindow: EffectWindow.day,
                  showToolbar: true,
                  showScrubber: true,
                  borderless: true,
                ),
              ),
              const SizedBox(height: 10),
              CurveKpiGrid(
                children: [
                  for (final tile in acuteEffTiles)
                    CurveKpiTileCard(
                      stripeColor: tile.color,
                      title: tile.name,
                      badgeLabel: _peakBadge(loc),
                      badgePrimaryTone: tile.peakPct >= 50,
                      valueText: '${tile.peakPct}%',
                      subText: tile.subText,
                      severity: tile.severity,
                    ),
                ],
              ),
            ],
            if (showOccupancyEffects) ...[
              if (showPk || showAcuteEffects) const SizedBox(height: 14),
              FlatSectionHeader(title: _occupancyTitle(loc)),
              const SizedBox(height: 6),
              RepaintBoundary(
                child: ValenceEffectChart(
                  key: ValueKey('day-occ-$dayKey'),
                  kind: EffectChartKind.occupancy,
                  anchorDayStartH: dayStartH,
                  windowOptions: const [EffectWindow.day, EffectWindow.week],
                  initialWindow: EffectWindow.day,
                  showToolbar: true,
                  showScrubber: true,
                  borderless: true,
                ),
              ),
              const SizedBox(height: 10),
              CurveKpiGrid(
                children: [
                  for (final tile in occEffTiles)
                    CurveKpiTileCard(
                      stripeColor: tile.color,
                      title: tile.name,
                      badgeLabel: tile.badgeLabel,
                      badgePrimaryTone: tile.badgePrimaryTone,
                      valueText: '${tile.peakPct}%',
                      subText: tile.subText,
                      severity: tile.severity,
                    ),
                ],
              ),
            ],
            if (tolStates.isNotEmpty) ...[
              const SizedBox(height: 16),
              FlatSectionHeader(
                title: _accumToleranceTitle(loc),
                meta: _pastMonthMeta(loc),
              ),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: EdgeInsets.all(scale.panePad),
                child: ToleranceTimelineChart(
                  states: tolStates,
                  windowStartH: tolWindowStartH,
                  windowEndH: tolWindowEndH,
                  nowH: nowH,
                  hereTimeH: hereH,
                ),
              ),
            ],
            if (dayDoses.isNotEmpty) ...[
              const SizedBox(height: 16),
              FlatSectionHeader(
                title: _dosesTitle(loc),
                meta: msg.curve.recentCount(dayDoses.length),
              ),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < dayDoses.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: t.dividerHairline,
                        ),
                      () {
                        final d = dayDoses[i];
                        final matched = ctrl.engine.getDrug(d.drugId);
                        final colorKey = resolveSubstanceColorKey(
                          groupId: matched?.groupId,
                          drugId: d.drugId,
                          name: d.drugName,
                        );
                        final dotColor = ctrl.colors.getSubstanceFlutterColor(
                          colorKey,
                        );
                        final isEditing =
                            (!ctrl.workbench.isMobile ||
                                ctrl.workbench.mobileSheet?.kind ==
                                    MobileSheetKind.editDose) &&
                            editingDoseId == d.doseId;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: scale.isPhone ? 56 : 48,
                                child: Text(
                                  formatTimeHM(d.timestamp),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: t.secondary.text,
                                    fontSize: scale.fontSm,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      resolveDisplayDrugName(
                                        d.drugId,
                                        d.drugName,
                                        allDrugs,
                                        loc,
                                      ),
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
                                      '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · ${getLocalizedRouteLabel(d.routeOfAdministration, loc)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: scale.fontXs,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              VlIconButton(
                                size: VlIconButtonSize.md,
                                icon: 'edit',
                                tone: isEditing
                                    ? VlIconButtonTone.primary
                                    : VlIconButtonTone.neutral,
                                morphOnHover: true,
                                tooltip: msg.tabs.editDose,
                                onPressed: () => ctrl.workbench
                                    .openDoseInspector(d.doseId, loc),
                              ),
                            ],
                          ),
                        );
                      }(),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
