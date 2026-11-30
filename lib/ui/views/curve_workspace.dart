import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../charts/valence_effect_chart.dart';
import '../charts/valence_pk_chart.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';

class CurveWorkspace extends StatelessWidget {
  const CurveWorkspace({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final hasEffects = ctrl.engine.hasEffectDoses;
        final showPk = !hasEffects || ctrl.engine.rawResults.isNotEmpty;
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
                currentPct: (s.currentIntensity * 100).round(),
                peakPct: (s.peakIntensity * 100).round(),
                peakTime: formatCompactDateTimeFromHours(s.peakTimeH),
                overTime: formatCompactDateTimeFromHours(s.overTimeH),
                severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
              );
            }(),
        ];

        final recentDoses = [...ctrl.engine.doses]
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        final topRecent = recentDoses.length > 6
            ? recentDoses.sublist(0, 6)
            : recentDoses;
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
                _ResponsiveKpiGrid(
                  children: [
                    for (final tile in pkTiles)
                      _KpiTileCard(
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
            if (hasEffects) ...[
              if (showPk) const SizedBox(height: 10),
              const RepaintBoundary(child: ValenceEffectChart()),
              if (effTiles.isNotEmpty) ...[
                const SizedBox(height: 10),
                _ResponsiveKpiGrid(
                  children: [
                    for (final tile in effTiles)
                      _KpiTileCard(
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
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      color: t.bgActivity,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            msg.curve.recentTitle,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            msg.curve.recentCount(topRecent.length),
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final d in topRecent)
                      GestureDetector(
                        onTap: () =>
                            ctrl.workbench.openDoseInspector(d.doseId, loc),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: t.dividerHairline),
                            ),
                          ),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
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
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · ${getLocalizedRouteLabel(d.routeOfAdministration, loc)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: scale.fontSm,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatCompactDateTimeFromMs(
                                  (d.timestamp * 1000).round(),
                                ),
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
                      ),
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

class _ResponsiveKpiGrid extends StatelessWidget {
  const _ResponsiveKpiGrid({required this.children});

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

class _KpiTileCard extends StatelessWidget {
  const _KpiTileCard({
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
                                    fontWeight: FontWeight.w800,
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
                                      fontWeight: FontWeight.w700,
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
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
      color: t.bgSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            color: topColor.withValues(alpha: 0.12),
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
                      fontWeight: FontWeight.w800,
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
          if (hasHighRisk) const HighRiskMedicalPromptBar(),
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

    return Container(
      color: sevColor.withValues(alpha: 0.06),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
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
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: sevColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sevLabel,
                  style: TextStyle(
                    color: sevColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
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
              fontSize: scale.fontXs,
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
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
