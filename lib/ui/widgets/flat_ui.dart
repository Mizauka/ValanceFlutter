import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

typedef PanelHeader = VlPanelHeader;
typedef FlatSectionHeader = VlSectionHeader;
typedef FlatSubHeader = VlSubHeader;
typedef FlatSectionDivider = VlSectionDivider;

/// Shared vertical timeline date header row.
typedef FlatTimelineDateRow = VlTimelineDateRow;
typedef FlatTimelineEntryRow = VlTimelineEntryRow;
typedef WorkspaceViewHeader = VlWorkspaceHeader;
typedef GroupSectionBar = VlGroupSectionBar;
typedef ContextBar = VlContextBar;

class DoseSeverityInfo {
  const DoseSeverityInfo({
    required this.dots,
    required this.overflowDots,
    required this.color,
    required this.tierLabel,
    required this.amountText,
    required this.dangerMultiple,
  });

  final int dots;
  final int overflowDots;
  final Color color;
  final String tierLabel;
  final String amountText;
  final String dangerMultiple;
}

DoseSeverityInfo? buildDoseSeverityBadge({
  required DrugRecord? drug,
  required ValenceAppController ctrl,
}) {
  if (drug == null || !isEffectJournalDrug(drug)) return null;
  final matching =
      ctrl.engine.doses.where((d) => d.drugId == drug.drugId).toList()
        ..sort((a, b) => b.timeH.compareTo(a.timeH));
  if (matching.isEmpty) return null;

  final latest = matching.first;
  final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
  final recent24h = matching
      .where((d) => nowH - d.timeH <= 24.0 && d.timeH <= nowH + 1.0)
      .toList();
  final relevant = recent24h.isNotEmpty ? recent24h : [latest];

  final tiers = getDosageTiers(drug, latest.routeOfAdministration);
  if (tiers == null) return null;

  final density = drug.parameters['density_g_per_ml'] ?? 1.0;
  final weightKg = ctrl.engine.weight;
  var totalInTierUnit = 0.0;
  for (final d in relevant) {
    totalInTierUnit += mgToDoseUnit(
      d.doseAmount,
      tiers.unit,
      densityGPerMl: density,
      weightKg: weightKg,
    );
  }
  final evalRes = evaluateDoseSeverity(totalInTierUnit, tiers);
  final visibleDots = evalRes.dots > 16 ? 16 : evalRes.dots;
  final overflow = evalRes.dots > visibleDots ? evalRes.dots - visibleDots : 0;
  final msg = ctrl.messages.curve;
  final tierLabel = switch (evalRes.tier) {
    DoseSeverityTier.light => msg.tierLight,
    DoseSeverityTier.common => msg.tierCommon,
    DoseSeverityTier.strong => msg.tierStrong,
    DoseSeverityTier.danger => msg.tierDanger,
  };

  return DoseSeverityInfo(
    dots: visibleDots,
    overflowDots: overflow,
    color: hexToColor(evalRes.color),
    tierLabel: tierLabel,
    amountText: '${formatDoseAmount(totalInTierUnit)} ${tiers.unit}',
    dangerMultiple: evalRes.dangerRatio >= 1.5
        ? '${evalRes.dangerRatio.toStringAsFixed(1)}×'
        : '',
  );
}

class DoseDotsRow extends StatelessWidget {
  const DoseDotsRow({super.key, required this.info});

  final DoseSeverityInfo info;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < info.dots; i++)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: info.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                if (info.overflowDots > 0)
                  Text(
                    '+${info.overflowDots}',
                    style: TextStyle(
                      color: info.color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                const SizedBox(width: 2),
                Text(
                  info.dangerMultiple.isNotEmpty
                      ? '${info.tierLabel} ${info.dangerMultiple}'
                      : info.tierLabel,
                  style: TextStyle(
                    color: info.color,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            info.amountText,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

Color ddiSeverityColor(DdiSeverity sev) => switch (sev) {
  DdiSeverity.danger => const Color(0xFFDC2626),
  DdiSeverity.unsafe => const Color(0xFFEA580C),
  DdiSeverity.caution => const Color(0xFFD97706),
  DdiSeverity.synergy => const Color(0xFF0284C7),
  DdiSeverity.lowRisk => const Color(0xFF16A34A),
};

String ddiSeverityLabel(DdiSeverity sev, TvpMessages msg) => switch (sev) {
  DdiSeverity.danger => msg.help.sevDanger,
  DdiSeverity.unsafe => msg.help.sevUnsafe,
  DdiSeverity.caution => msg.help.sevCaution,
  DdiSeverity.synergy => msg.help.sevSynergy,
  DdiSeverity.lowRisk => msg.help.sevLowRisk,
};
