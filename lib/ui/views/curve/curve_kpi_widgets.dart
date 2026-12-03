import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/date_time_utils.dart';
import '../../widgets/emergency_help_sheet.dart';
import '../../widgets/flat_ui.dart';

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
    this.secondaryBadgeLabel,
    required this.valueText,
    required this.subText,
    this.severity,
  });

  final Color stripeColor;
  final String title;
  final String? badgeLabel;
  final bool badgePrimaryTone;
  final String? secondaryBadgeLabel;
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
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (badgeLabel != null)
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
                              if (secondaryBadgeLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0284C7,
                                    ).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    secondaryBadgeLabel!,
                                    style: TextStyle(
                                      color: const Color(0xFF0284C7),
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          _KpiSubText(
                            text: subText,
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

class _KpiSubText extends StatelessWidget {
  const _KpiSubText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final parts = text.split(' · ');
    if (parts.length <= 1) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 1,
      children: [
        for (final part in parts)
          Text(
            part,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
      ],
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
