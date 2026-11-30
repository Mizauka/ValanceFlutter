import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    required this.title,
    this.badge,
    this.meta,
    this.action,
    this.padding,
  });

  final String title;
  final String? badge;
  final String? meta;
  final Widget? action;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: padding ?? EdgeInsets.all(scale.panePad),
        child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontBase,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
          if (meta != null) ...[
            Text(
              meta!,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (badge != null || action != null) const SizedBox(width: 8),
          ],
          if (badge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: t.secondary.soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: TextStyle(
                  color: t.secondary.text,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (action != null) const SizedBox(width: 8),
          ],
          ?action,
        ],
      ),
      ),
    );
  }
}

/// Flush-aligned major section header for flat pages (zero outer horizontal pad;
/// aligns directly to the parent page's `scale.panePad` rail).
class FlatSectionHeader extends StatelessWidget {
  const FlatSectionHeader({
    super.key,
    required this.title,
    this.meta,
    this.action,
  });

  final String title;
  final String? meta;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontBase,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
          if (meta != null) ...[
            Text(
              meta!,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (action != null) const SizedBox(width: 8),
          ],
          ?action,
        ],
      ),
    );
  }
}

/// Flush-aligned subsection header (L2 typography: `scale.fontMd`, w700).
class FlatSubHeader extends StatelessWidget {
  const FlatSubHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontMd,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Flat 1px hairline separator between major sections on a combined page.
class FlatSectionDivider extends StatelessWidget {
  const FlatSectionDivider({super.key, this.top = 18, this.bottom = 16});

  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: bottom),
      child: Container(height: 1, color: context.vl.dividerHairline),
    );
  }
}

/// Shared vertical timeline date header row.
class FlatTimelineDateRow extends StatelessWidget {
  const FlatTimelineDateRow({
    super.key,
    required this.date,
    required this.count,
    required this.isFirst,
    required this.isLast,
    this.accentColor,
  });

  final String date;
  final int count;
  final bool isFirst;
  final bool isLast;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: 2,
                    color: isFirst
                        ? t.dividerStrong.withValues(alpha: 0)
                        : t.dividerStrong,
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  color: accentColor ?? t.primary.base,
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast
                        ? t.dividerStrong.withValues(alpha: 0)
                        : t.dividerStrong,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: isFirst ? 2 : 12,
                bottom: 6,
                right: 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      date,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared vertical timeline entry row (borderless, flat, zero dark hover flash).
class FlatTimelineEntryRow extends StatefulWidget {
  const FlatTimelineEntryRow({
    super.key,
    required this.timeText,
    required this.dotColor,
    required this.title,
    this.subtitle,
    this.badge,
    this.trailing,
    this.active = false,
    required this.isLast,
    required this.onTap,
  });

  final String timeText;
  final Color dotColor;
  final String title;
  final String? subtitle;
  final Widget? badge;
  final Widget? trailing;
  final bool active;
  final bool isLast;
  final VoidCallback onTap;

  @override
  State<FlatTimelineEntryRow> createState() => _FlatTimelineEntryRowState();
}

class _FlatTimelineEntryRowState extends State<FlatTimelineEntryRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 16,
              child: Column(
                children: [
                  Expanded(
                    child: Container(width: 2, color: t.dividerStrong),
                  ),
                  Container(
                    width: widget.active ? 10 : 8,
                    height: widget.active ? 10 : 8,
                    decoration: BoxDecoration(
                      color: widget.dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 2,
                      color: widget.isLast
                          ? t.dividerStrong.withValues(alpha: 0)
                          : t.dividerStrong,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: VlMotion.fast,
                curve: VlMotion.standard,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: widget.active
                      ? t.primary.soft
                      : _hover
                      ? t.bgHover.withValues(alpha: 0.42)
                      : t.bgHover.withValues(alpha: 0),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    splashFactory: InkRipple.splashFactory,
                    splashColor: t.primary.base.withValues(alpha: 0.18),
                    highlightColor: t.primary.base.withValues(alpha: 0.08),
                    hoverColor: Colors.transparent,
                    focusColor: Colors.transparent,
                    onTap: widget.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(
                              widget.timeText,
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
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        widget.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: scale.fontMd,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (widget.badge != null) ...[
                                      const SizedBox(width: 8),
                                      widget.badge!,
                                    ],
                                  ],
                                ),
                                if (widget.subtitle != null &&
                                    widget.subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.subtitle!,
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
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          widget.trailing ??
                              VlIcon(
                                'chevron-right',
                                size: 12,
                                color: t.textMuted,
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WorkspaceViewHeader extends StatelessWidget {
  const WorkspaceViewHeader({
    super.key,
    required this.title,
    this.badge,
    this.secondaryAccent = false,
    this.trailing,
  });

  final String title;
  final String? badge;
  final bool secondaryAccent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final barColor = secondaryAccent ? t.secondary.base : t.primary.base;

    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 18,
            color: barColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontLg,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: t.secondary.soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: TextStyle(
                  color: t.secondary.text,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ?trailing,
        ],
      ),
    );
  }
}

class GroupSectionBar extends StatelessWidget {
  const GroupSectionBar({super.key, required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: t.bgActivity,
      child: Row(
        children: [
          Container(
            width: 3,
            height: 12,
            color: t.primary.base,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (count != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: t.primary.soft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: t.primary.text,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ContextBar extends StatelessWidget {
  const ContextBar({super.key, required this.label, required this.meta});

  final String label;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      height: 30,
      padding: EdgeInsets.symmetric(horizontal: scale.panePad),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            meta,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontSm,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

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
