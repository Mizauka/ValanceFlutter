import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';

/// Formats all participating drug names in [warning] joined by `' + '`.
///
/// Pass [excludeDrugId] in candidate dose-entry forms so the header lists the
/// colliding active drugs ("与 A + B + C 联用") without repeating the drug
/// currently being edited.
String formatDdiParticipantsLabel(
  ActiveDdiWarning warning,
  List<DrugRecord> allDrugs,
  VlLocale loc, {
  String? excludeDrugId,
}) {
  if (warning.participants.isNotEmpty) {
    final names = <String>[
      for (final p in warning.participants)
        if (excludeDrugId == null || p.drugId != excludeDrugId)
          resolveDisplayDrugName(p.drugId, p.drugName, allDrugs, loc),
    ];
    if (names.isNotEmpty) return names.join(' + ');
  }
  if (excludeDrugId != null) {
    if (warning.drugAId == excludeDrugId) {
      return resolveDisplayDrugName(
        warning.drugBId,
        warning.drugBName,
        allDrugs,
        loc,
      );
    }
    if (warning.drugBId == excludeDrugId) {
      return resolveDisplayDrugName(
        warning.drugAId,
        warning.drugAName,
        allDrugs,
        loc,
      );
    }
  }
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
  return '$nameA + $nameB';
}

/// Evaluates visible candidate DDI warnings for a single proposed or edited
/// dose against all other logged doses in [ctrl.engine].
///
/// Pass [excludeDoseId] when editing an existing dose so it does not collide
/// with its own previous record.
List<ActiveDdiWarning> evaluateCandidateDdiAlerts({
  required ValenceAppController ctrl,
  required DrugRecord candidateDrug,
  required double candidateTimeH,
  required String candidateRoute,
  required double candidateDoseMg,
  DoseExtras? candidateExtras,
  String? excludeDoseId,
}) {
  return ctrl.filterVisibleDdiWarnings(
    evaluateCandidateInteractions(
      candidateDrug: candidateDrug,
      candidateTimeH: candidateTimeH,
      candidateRoute: candidateRoute,
      candidateDoseMg: candidateDoseMg > 0 ? candidateDoseMg : 0.0,
      candidateExtras: candidateExtras,
      existingDoses: [
        for (final d in ctrl.engine.doses)
          if (excludeDoseId == null || d.doseId != excludeDoseId)
            DoseRecord(
              doseId: d.doseId,
              drugId: d.drugId,
              doseAmount: d.doseAmount,
              timestamp: d.timeH,
              route: d.routeOfAdministration,
              inputUnit: d.displayUnit,
              extras: d.extras,
              memberId: d.memberId,
            ),
      ],
      getDrug: ctrl.engine.getDrug,
      config: ctrl.engine.ddiConfig,
      weightKg: ctrl.engine.weight,
    ),
  );
}

/// Shows a danger confirmation dialog whenever [alerts] contains at least one
/// high-risk (`danger` or `unsafe`) interaction. Returns `true` when safe to
/// proceed or explicitly confirmed by the user.
Future<bool> confirmHighRiskDdiIfNeeded({
  required BuildContext context,
  required ValenceAppController ctrl,
  required List<ActiveDdiWarning> alerts,
}) async {
  final highRisk = alerts.where((a) => isHighRiskDdi(a.severity)).toList();
  if (highRisk.isEmpty) return true;
  final msg = ctrl.messages;
  final df = msg.doseForm;
  final loc = ctrl.locale.locale;
  final confirmed = await showVlDialog<bool>(
    context: context,
    title: df.highRiskDialogTitle,
    description: df.highRiskDialogDesc,
    tone: VlDialogTone.danger,
    maxWidth: 480,
    builder: (dlgCtx) => SingleChildScrollView(
      child: DdiAlertsBlock(
        alerts: highRisk,
        localeName: loc.name,
        headerForAlert: (w) =>
            formatDdiParticipantsLabel(w, ctrl.engine.allDrugs, loc),
        msg: msg,
      ),
    ),
    footerBuilder: (dlgCtx) => Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        VlButton(
          variant: VlButtonVariant.neutral,
          shape: VlButtonShape.morph,
          onPressed: () => Navigator.of(dlgCtx).pop(false),
          child: Text(df.highRiskCancelBtn),
        ),
        VlButton(
          variant: VlButtonVariant.danger,
          shape: VlButtonShape.morph,
          icon: 'warning',
          onPressed: () => Navigator.of(dlgCtx).pop(true),
          child: Text(df.highRiskConfirmBtn),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class RecentDoseRow extends StatefulWidget {
  const RecentDoseRow({
    super.key,
    required this.name,
    required this.doseStr,
    required this.onTap,
  });

  final String name;
  final String doseStr;
  final VoidCallback? onTap;

  @override
  State<RecentDoseRow> createState() => RecentDoseRowState();
}

class RecentDoseRowState extends State<RecentDoseRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final enabled = widget.onTap != null;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        if (enabled) setState(() => _hover = true);
      },
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: VlMotion.decel,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _hover ? t.bgHover : t.bgElevated,
            border: Border.all(
              color: _hover ? t.dividerStrong : t.dividerHairline,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.doseStr,
                style: TextStyle(
                  color: t.primary.text,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DosageTiersBox extends StatelessWidget {
  const DosageTiersBox({
    super.key,
    required this.tiers,
    this.liveEval,
    required this.msg,
  });

  final DosageTiers tiers;
  final DoseSeverityEvaluation? liveEval;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    String tierLabel(DoseSeverityTier tier) => switch (tier) {
      DoseSeverityTier.light => msg.curve.tierLight,
      DoseSeverityTier.common => msg.curve.tierCommon,
      DoseSeverityTier.strong => msg.curve.tierStrong,
      DoseSeverityTier.danger => msg.curve.tierDanger,
    };

    return Container(
      padding: const EdgeInsets.all(10),
      color: t.bgActivity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                msg.doseForm.dosageTiersTitle,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (liveEval != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: hexToColor(liveEval!.color).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < math.min(12, liveEval!.dots); i++)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            color: hexToColor(liveEval!.color),
                            shape: BoxShape.circle,
                          ),
                        ),
                      Text(
                        liveEval!.dangerRatio >= 1.5
                            ? '${tierLabel(liveEval!.tier)} ${liveEval!.dangerRatio.toStringAsFixed(1)}×'
                            : tierLabel(liveEval!.tier),
                        style: TextStyle(
                          color: hexToColor(liveEval!.color),
                          fontSize: scale.fontXs,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierLight,
                  range: '< ${formatDoseAmount(tiers.common)}',
                  accent: const Color(0xFF16A34A),
                  active: liveEval?.tier == DoseSeverityTier.light,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierCommon,
                  range:
                      '${formatDoseAmount(tiers.common)}–${formatDoseAmount(tiers.strong)}',
                  accent: const Color(0xFF0284C7),
                  active: liveEval?.tier == DoseSeverityTier.common,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierStrong,
                  range:
                      '${formatDoseAmount(tiers.strong)}–${formatDoseAmount(tiers.danger)}',
                  accent: const Color(0xFFD97706),
                  active: liveEval?.tier == DoseSeverityTier.strong,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TierCell(
                  name: msg.curve.tierDanger,
                  range: '≥ ${formatDoseAmount(tiers.danger)} ${tiers.unit}',
                  accent: const Color(0xFFDC2626),
                  active: liveEval?.tier == DoseSeverityTier.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TierCell extends StatelessWidget {
  const _TierCell({
    required this.name,
    required this.range,
    required this.accent,
    required this.active,
  });

  final String name;
  final String range;
  final Color accent;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: active ? accent.withValues(alpha: 0.14) : t.bgSurface,
        border: Border(top: BorderSide(color: accent, width: 2.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              color: accent,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            range,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class QuickTimeChips extends StatelessWidget {
  const QuickTimeChips({
    super.key,
    required this.df,
    required this.onOffsetMinutes,
  });

  final DoseFormMessages df;
  final ValueChanged<int> onOffsetMinutes;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    Widget chip(String label, int mins) => GestureDetector(
      onTap: () => onOffsetMinutes(mins),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: t.bgChip,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontXs,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        chip(df.quickNow, 0),
        chip(df.quick30m, 30),
        chip(df.quick1h, 60),
        chip(df.quick12h, 720),
      ],
    );
  }
}

class DdiAlertsBlock extends StatelessWidget {
  const DdiAlertsBlock({
    super.key,
    required this.alerts,
    required this.localeName,
    required this.headerForAlert,
    required this.msg,
  });

  final List<ActiveDdiWarning> alerts;
  final String localeName;
  final String Function(ActiveDdiWarning w) headerForAlert;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hasHighRisk = alerts.any((a) => isHighRiskDdi(a.severity));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < alerts.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          VlCalloutBanner(
            accentColor: ddiSeverityColor(alerts[i].severity),
            backgroundAlpha: 0.10,
            icon: 'warning',
            title: headerForAlert(alerts[i]),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (alerts[i].isAggregated) ...[
                  VlPillBadge(
                    label: msg.curve.ddiMultiDrugBadge(
                      alerts[i].participants.length,
                    ),
                    backgroundColor: t.bgChip,
                    textColor: t.textSecondary,
                    fontSize: scale.fontXs,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
                VlPillBadge(
                  label: ddiSeverityLabel(alerts[i].severity, msg),
                  backgroundColor: ddiSeverityColor(
                    alerts[i].severity,
                  ).withValues(alpha: 0.16),
                  textColor: ddiSeverityColor(alerts[i].severity),
                  fontSize: scale.fontXs,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1.5,
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 0, 11, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alerts[i].summaryForCode(localeName),
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontXs,
                        height: 1.45,
                      ),
                    ),
                    if (alerts[i].reviewedAt != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        msg.clinical.ddiReviewedAtLabel(alerts[i].reviewedAt!),
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
        if (hasHighRisk) ...[
          const SizedBox(height: 6),
          const HighRiskMedicalPromptBar(compact: true),
        ],
      ],
    );
  }
}
