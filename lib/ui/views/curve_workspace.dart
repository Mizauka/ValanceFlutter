import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
import '../../state/substance_colors_store.dart';
import '../../state/workbench_store.dart';
import '../charts/valence_effect_chart.dart';
import '../charts/valence_pk_chart.dart';
import '../widgets/dose_day_timeline_block.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import '../widgets/home_stats_cards.dart';

class CurveWorkspace extends StatelessWidget {
  const CurveWorkspace({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final scale = context.vlScale;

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
        final showEffects =
            ctrl.prefs.showEffectCurve && ctrl.engine.hasEffectDoses;
        final showPk = !showEffects || ctrl.engine.rawResults.isNotEmpty;
        final allDrugs = ctrl.engine.allDrugs;

        final pkTiles = [
          for (final s in ctrl.engine.summaries)
            () {
              DrugRecord? matched;
              for (final d in allDrugs) {
                if (d.name == s.name ||
                    (s.zhName != null && d.zhName == s.zhName) ||
                    d.groupId == s.name) {
                  matched = d;
                  break;
                }
              }
              final colorKey = resolveSubstanceColorKey(
                groupId: s.groupId,
                name: s.name,
              );
              return (
                key: s.name,
                color: ctrl.colors.getSubstanceFlutterColor(colorKey),
                name: matched != null
                    ? getDrugPrimaryName(matched, loc)
                    : getDrugPrimaryNameFromParts(
                        name: s.name,
                        zhName: s.zhName,
                        locale: loc,
                      ),
                hasCalibration: s.hasCalibration,
                currentText: formatConcentration(
                  s.calibratedCurrent ?? s.current,
                  s.unit,
                ),
                peakText: formatConcentration(
                  s.calibratedPeak ?? s.peak,
                  s.unit,
                ),
                peakTime: formatCompactDateTimeFromHours(s.peakTimeH),
                severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
              );
            }(),
        ];

        final effTiles = [
          for (final s in ctrl.engine.effectSummaries)
            () {
              final matched = ctrl.engine.getDrug(s.drugId);
              final colorKey = resolveSubstanceColorKey(
                groupId: matched?.groupId,
                drugId: s.drugId,
                name: s.name,
              );
              return (
                drugId: s.drugId,
                color: ctrl.colors.getSubstanceFlutterColor(colorKey),
                name: getDrugPrimaryNameFromParts(
                  drugId: s.drugId,
                  name: s.name,
                  zhName: s.zhName,
                  locale: loc,
                ),
                phase: s.phase,
                phaseLabel: getLocalizedEffectPhaseLabel(s.phase, loc),
                currentPct:
                    ((applyTolerance
                                ? s.currentIntensity
                                : (s.rawCurrentIntensity ?? s.currentIntensity)) *
                            100)
                        .round(),
                peakPct:
                    ((applyTolerance
                                ? s.peakIntensity
                                : (s.rawPeakIntensity ?? s.peakIntensity)) *
                            100)
                        .round(),
                peakTime: formatCompactDateTimeFromHours(s.peakTimeH),
                overTime: formatCompactDateTimeFromHours(s.overTimeH),
                severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
              );
            }(),
        ];

        final now = DateTime.now();
        final todayDoses = ctrl.engine.doses.where((d) {
          final dt = DateTime.fromMillisecondsSinceEpoch(
            (d.timestamp * 1000.0).round(),
          );
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        final topRecent = todayDoses;
        final activeDdi = ctrl.engine.activeDdiWarnings;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (activeDdi.isNotEmpty) ...[
              ActiveDdiAlertPanel(
                warnings: activeDdi,
                allDrugs: allDrugs,
                loc: loc,
                msg: msg,
              ),
              const SizedBox(height: 10),
            ],
            if (showPk) ...[
              const RepaintBoundary(child: ValencePkChart()),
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
                            : null,
                        badgePrimaryTone: false,
                        valueText: tile.currentText,
                        subText: msg.curve.peakText(
                          tile.peakText,
                          tile.peakTime,
                        ),
                        severity: tile.severity,
                      ),
                  ],
                ),
              ],
            ],
            if (showEffects) ...[
              if (showPk) const SizedBox(height: 10),
              const RepaintBoundary(child: ValenceEffectChart()),
              if (effTiles.isNotEmpty) ...[
                const SizedBox(height: 10),
                CurveKpiGrid(
                  children: [
                    for (final tile in effTiles)
                      CurveKpiTileCard(
                        stripeColor: tile.color,
                        title: tile.name,
                        badgeLabel: tile.phaseLabel,
                        badgePrimaryTone: tile.phase == EffectPhase.peak,
                        valueText: '${tile.currentPct}%',
                        subText: msg.curve.effectPeakText(
                          tile.peakPct,
                          tile.peakTime,
                          tile.overTime,
                        ),
                        severity: tile.severity,
                      ),
                  ],
                ),
              ],
            ],
            if (scale.isPhone && topRecent.isNotEmpty) ...[
              const SizedBox(height: 16),
              FlatSectionHeader(
                title: msg.curve.recentTitle,
                meta: msg.curve.recentCount(topRecent.length),
              ),
              const SizedBox(height: 6),
              ...() {
                final map = <String, List<DisplayDose>>{};
                for (final d in topRecent) {
                  final date = formatDateGroup(d.timestamp);
                  map.putIfAbsent(date, () => []).add(d);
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
                return <Widget>[
                  for (var gi = 0; gi < groups.length; gi++)
                    DoseDayTimelineBlock(
                      dateLabel: groups[gi].dateLabel,
                      isFirstGroup: gi == 0,
                      isLastGroup: gi == groups.length - 1,
                      editTooltip: msg.tabs.editDose,
                      onOpenDayDetail: () =>
                          ctrl.workbench.openDayDetail(groups[gi].dayDate, loc),
                      onEditDose: (d) =>
                          ctrl.workbench.openDoseInspector(d.doseId, loc),
                      entries: [
                        for (final d in groups[gi].doses)
                          () {
                            final matched = ctrl.engine.getDrug(d.drugId);
                            final colorKey = resolveSubstanceColorKey(
                              groupId: matched?.groupId,
                              drugId: d.drugId,
                              name: d.drugName,
                            );
                            return DoseDayTimelineEntry(
                              dose: d,
                              timeText: formatTimeHM(d.timestamp),
                              dotColor: ctrl.colors.getSubstanceFlutterColor(
                                colorKey,
                              ),
                              title: resolveDisplayDrugName(
                                d.drugId,
                                d.drugName,
                                allDrugs,
                                loc,
                              ),
                              subtitle:
                                  '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · ${getLocalizedRouteLabel(d.routeOfAdministration, loc)}',
                              isEditing:
                                  ctrl.workbench.mobileSheet?.kind ==
                                      MobileSheetKind.editDose &&
                                  editingDoseId == d.doseId,
                            );
                          }(),
                      ],
                    ),
                ];
              }(),
            ],
            const SizedBox(height: 14),
            const RepaintBoundary(child: HomeStatsCards()),
          ],
        );
      },
    );
  }
}

class CurveKpiGrid extends StatelessWidget {
  const CurveKpiGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
        final cols = w >= 440 ? (w / 220).floor().clamp(1, 4) : 1;
        final rows = <Widget>[];
        for (var r = 0; r < children.length; r += cols) {
          if (r > 0 && cols > 1) rows.add(const SizedBox(height: 8));
          final rowChildren = <Widget>[];
          for (var c = 0; c < cols; c++) {
            if (c > 0) rowChildren.add(const SizedBox(width: 8));
            final idx = r + c;
            rowChildren.add(
              Expanded(
                child: idx < children.length
                    ? children[idx]
                    : const SizedBox.shrink(),
              ),
            );
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rowChildren,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class CurveKpiTileCard extends StatelessWidget {
  const CurveKpiTileCard({
    super.key,
    required this.stripeColor,
    required this.title,
    this.badgeLabel,
    required this.badgePrimaryTone,
    required this.valueText,
    required this.subText,
    this.severity,
  });

  final Color stripeColor;
  final String title;
  final String? badgeLabel;
  final bool badgePrimaryTone;
  final String valueText;
  final String subText;
  final DoseSeverityInfo? severity;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      color: t.bgSurface,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: stripeColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: scale.fontMd,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (badgeLabel != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgePrimaryTone
                                        ? t.primary.soft
                                        : t.secondary.soft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    badgeLabel!,
                                    style: TextStyle(
                                      color: badgePrimaryTone
                                          ? t.primary.text
                                          : t.secondary.text,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subText,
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
                    Expanded(
                      flex: 9,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            valueText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontLg,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (severity != null) DoseDotsRow(info: severity!),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActiveDdiAlertPanel extends StatelessWidget {
  const ActiveDdiAlertPanel({
    super.key,
    required this.warnings,
    required this.allDrugs,
    required this.loc,
    required this.msg,
  });

  final List<ActiveDdiWarning> warnings;
  final List<DrugRecord> allDrugs;
  final VlLocale loc;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hasHighRisk = warnings.any((w) => isHighRiskDdi(w.severity));
    final topColor = ddiSeverityColor(warnings.first.severity);

    return Container(
      decoration: BoxDecoration(
        color: topColor.withValues(alpha: 0.08),
        border: Border(left: BorderSide(color: topColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 6),
            child: Row(
              children: [
                VlIcon('warning', size: 13, color: topColor),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    msg.curve.activeDdiTitle(warnings.length),
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < warnings.length; i++)
            _ActiveDdiHomeRow(
              warning: warnings[i],
              allDrugs: allDrugs,
              loc: loc,
              msg: msg,
            ),
          if (hasHighRisk) ...[
            Container(height: 1, color: topColor.withValues(alpha: 0.16)),
            const HighRiskMedicalPromptBar(compact: true),
          ],
        ],
      ),
    );
  }
}

class _ActiveDdiHomeRow extends StatelessWidget {
  const _ActiveDdiHomeRow({
    required this.warning,
    required this.allDrugs,
    required this.loc,
    required this.msg,
  });

  final ActiveDdiWarning warning;
  final List<DrugRecord> allDrugs;
  final VlLocale loc;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final sevColor = ddiSeverityColor(warning.severity);
    final sevLabel = ddiSeverityLabel(warning.severity, msg);
    final nameA = resolveDisplayDrugName(
      warning.drugAId,
      warning.drugAName,
      allDrugs,
      loc,
    );
    final nameB = resolveDisplayDrugName(
      warning.drugBId,
      warning.drugBName,
      allDrugs,
      loc,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 4, 11, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$nameA + $nameB',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: sevColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sevLabel,
                  style: TextStyle(
                    color: sevColor,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            warning.summaryForCode(loc.name),
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontSm,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            msg.curve.ddiActiveUntil(
              formatCompactDateTimeFromHours(warning.activeUntilH),
            ),
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
