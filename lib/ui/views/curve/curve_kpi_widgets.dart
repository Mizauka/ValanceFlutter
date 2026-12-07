import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/date_time_utils.dart';
import '../../widgets/emergency_help_sheet.dart';
import '../../widgets/flat_ui.dart';
import '../dose_form_widgets.dart' show formatDdiParticipantsLabel;

typedef CurveKpiGrid = VlMetricGrid;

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
    return VlStripeMetricTile(
      stripeColor: stripeColor,
      title: title,
      badgeLabel: badgeLabel,
      badgeTone: badgePrimaryTone ? VlTone.primary : VlTone.secondary,
      secondaryBadgeLabel: secondaryBadgeLabel,
      valueText: valueText,
      subText: subText,
      trailingBottom: severity != null ? DoseDotsRow(info: severity!) : null,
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
    final hasHighRisk = warnings.any((w) => isHighRiskDdi(w.severity));
    final topColor = ddiSeverityColor(warnings.first.severity);

    return VlCalloutBanner(
      accentColor: topColor,
      icon: 'warning',
      title: msg.curve.activeDdiTitle(warnings.length),
      footer: hasHighRisk ? const HighRiskMedicalPromptBar(compact: true) : null,
      children: [
        for (final warning in warnings)
          _ActiveDdiHomeRow(
            warning: warning,
            allDrugs: allDrugs,
            loc: loc,
            msg: msg,
          ),
      ],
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
    final headerLabel = formatDdiParticipantsLabel(warning, allDrugs, loc);

    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 4, 11, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headerLabel,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (warning.isAggregated) ...[
                VlPillBadge(
                  label: msg.curve.ddiMultiDrugBadge(
                    warning.participants.length,
                  ),
                  backgroundColor: t.bgChip,
                  textColor: t.textSecondary,
                  fontSize: scale.fontXs,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              VlPillBadge(
                label: sevLabel,
                backgroundColor: sevColor.withValues(alpha: 0.14),
                textColor: sevColor,
                fontSize: scale.fontXs,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
