import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../features/feelings/ui/feelings_insights_view.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../widgets/flat_ui.dart';
import 'curve_workspace.dart';
import 'insights/insights_models.dart';
import 'insights_tolerance_section.dart';

export 'ddi_lookup_view.dart'
    show
        DdiLookupSidebarPanel,
        InteractionsLookupSheet,
        InteractionsLookupSheetState,
        InteractionsLookupView;

/// Insights page (`洞察`):
/// 1. Top active DDI warnings whenever active doses interact
/// 2. Piru-inspired 7-module sharp-corner Insights Hub
///    (`使用`, `依从性`, `体内`, `模型推算耐受`, `受体负荷`, `规律`, `报告`)
/// 3. Inline Feelings × Pharmacology analysis (ABOVE Tolerance)
/// 4. Inline Receptor Tolerance ODE analysis
class HelpView extends StatefulWidget {
  const HelpView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  InsightTolRange _tolRange = InsightTolRange.days30;

  double get _tolWindowDays => switch (_tolRange) {
    InsightTolRange.days7 => 7.0,
    InsightTolRange.days30 => 30.0,
    InsightTolRange.days60 => 60.0,
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.prefs,
        ctrl.colors,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final hMsg = msg.help;
        final it = msg.insightsTools;
        final loc = ctrl.locale.locale;
        final wb = ctrl.workbench;
        final cardBg = widget.inSidebar ? t.bgActivity : t.bgSurface;
        final activeWarnings = ctrl.filterVisibleDdiWarnings(
          ctrl.engine.activeDdiWarnings,
        );

        final now = DateTime.now();
        final nowH = dateTimeToEpochHours(now);
        final min30S =
            now.subtract(const Duration(days: 30)).millisecondsSinceEpoch /
            1000.0;
        final recent30Doses = [
          for (final d in ctrl.engine.doses)
            if (d.timestamp >= min30S) d,
        ];
        final recentSubstances = <String>{
          for (final d in recent30Doses) d.drugId,
        };
        final usageSub = recent30Doses.isEmpty
            ? it.usageEmptySub
            : it.usageSummarySub(recent30Doses.length, recentSubstances.length);

        final adherence = computeAdherenceReport(
          plans: ctrl.engine.plans,
          doses: ctrl.engine.doses,
          now: now,
          windowDays: 14,
        );
        final adherenceSub = !adherence.hasPlans
            ? it.adherenceEmptySub
            : it.adherenceSummarySub(adherence.overallPct, adherence.streakDays);

        final inBody = computeInBodySnapshot(ctrl: ctrl, nowH: nowH, loc: loc);
        final String inBodySub;
        if (inBody.isEmpty) {
          inBodySub = it.inBodyEmptySub;
        } else if (inBody.pdItems.isNotEmpty) {
          final top = inBody.pdItems.first;
          inBodySub = it.inBodySummarySub(
            inBody.totalActive,
            '${top.name} ${(top.intensity * 100).round()}%',
          );
        } else {
          final top = inBody.pkItems.first;
          inBodySub = it.inBodySummarySub(
            inBody.totalActive,
            top.name,
          );
        }

        final activeTols = ctrl.engine.toleranceStates
            .where((s) => s.isActive)
            .toList();
        final maxTolPct = activeTols.isEmpty
            ? 0
            : (activeTols
                      .map((s) => s.currentTolerance)
                      .reduce((a, b) => a > b ? a : b) *
                  100)
                  .round();

        final receptorLoad = computeReceptorLoadReport(
          ctrl: ctrl,
          nowH: nowH,
          windowHours: 24.0,
          loc: loc,
          sampleCount: 24,
        );
        final receptorSub = receptorLoad.isEmpty
            ? it.receptorLoadSub
            : it.receptorLoadActiveSub(
                receptorLoad.systems.length,
                receptorLoad.systems.first.label,
                (receptorLoad.systems.first.currentLoad * 100).round(),
              );

        final body = Padding(
          padding: widget.inSidebar
              ? EdgeInsets.fromLTRB(scale.panePad, 0, scale.panePad, 16)
              : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Keep top active DDI warnings whenever active doses interact
              if (activeWarnings.isNotEmpty) ...[
                ActiveDdiAlertPanel(
                  warnings: activeWarnings,
                  allDrugs: ctrl.engine.allDrugs,
                  loc: loc,
                  msg: msg,
                ),
                const FlatSectionDivider(),
              ],

              // 2. Piru-inspired 7-module Sharp Insights Hub
              FlatSectionHeader(title: it.insightsHubHeader),
              const SizedBox(height: 8),
              _SharpInsightHubCard(
                key: const ValueKey('insight-hub-usage'),
                bg: cardBg,
                icon: 'grid',
                accent: t.info.base,
                title: it.usageTitle,
                subtitle: usageSub,
                onTap: () => wb.openSubstanceStats(loc),
              ),
              const SizedBox(height: 8),
              _SharpInsightHubCard(
                key: const ValueKey('insight-hub-adherence'),
                bg: cardBg,
                icon: 'calendar',
                accent: t.primary.base,
                title: it.adherenceTitle,
                subtitle: adherenceSub,
                onTap: () => wb.openInsightAdherence(loc),
              ),
              const SizedBox(height: 8),
              _SharpInsightHubCard(
                key: const ValueKey('insight-hub-inbody'),
                bg: cardBg,
                icon: 'curve',
                accent: t.secondary.base,
                title: it.inBodyTitle,
                subtitle: inBodySub,
                onTap: () => wb.openInsightInBody(loc),
              ),
              const SizedBox(height: 8),
              _SharpInsightHubCard(
                key: const ValueKey('insight-hub-tolerance'),
                bg: cardBg,
                icon: 'sparkles',
                accent: t.warning.base,
                title: it.modeledTolTitle,
                headline: activeTols.isEmpty
                    ? it.modeledTolEmptyHeadline
                    : null,
                subtitle: activeTols.isEmpty
                    ? it.modeledTolEmptySub
                    : it.modeledTolActiveSub(activeTols.length, maxTolPct),
                onTap: () => wb.openToleranceDetail(loc),
              ),
              const SizedBox(height: 8),
              _SharpInsightHubCard(
                key: const ValueKey('insight-hub-receptor-load'),
                bg: cardBg,
                icon: 'biotech',
                accent: t.danger.base,
                title: it.receptorLoadTitle,
                subtitle: receptorSub,
                onTap: () => wb.openInsightReceptorLoad(loc),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _SharpInsightTileCard(
                        key: const ValueKey('insight-hub-patterns'),
                        bg: cardBg,
                        icon: 'compass',
                        accent: t.warning.base,
                        title: it.patternsTitle,
                        subtitle: it.patternsSub,
                        onTap: () => wb.openInsightPatterns(loc),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SharpInsightTileCard(
                        key: const ValueKey('insight-hub-reports'),
                        bg: cardBg,
                        icon: 'doc',
                        accent: t.info.base,
                        title: it.reportsTitle,
                        subtitle: it.reportsSub,
                        onTap: () => wb.openInsightReports(loc),
                      ),
                    ),
                  ],
                ),
              ),
              const FlatSectionDivider(),

              // 3. Feelings Analysis ABOVE Tolerance Analysis
              const FeelingsInsightsSection(),
              const FlatSectionDivider(),

              // 4. Receptor Tolerance Analysis
              InsightsToleranceSection(
                ctrl: ctrl,
                loc: loc,
                inSidebar: widget.inSidebar,
                range: _tolRange,
                windowDays: _tolWindowDays,
                onRangeChanged: (next) => setState(() => _tolRange = next),
              ),
            ],
          ),
        );

        if (!widget.inSidebar) return body;

        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: hMsg.title),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.only(
                    bottom: scale.isPhone
                        ? VlDockSheet.dockedClearance(context)
                        : 12,
                  ),
                  child: body,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SharpInsightHubCard extends StatelessWidget {
  const _SharpInsightHubCard({
    super.key,
    required this.bg,
    required this.icon,
    required this.accent,
    required this.title,
    this.headline,
    required this.subtitle,
    required this.onTap,
  });

  final Color bg;
  final String icon;
  final Color accent;
  final String title;
  final String? headline;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            left: BorderSide(color: accent, width: 3),
            top: BorderSide(color: t.dividerHairline),
            right: BorderSide(color: t.dividerHairline),
            bottom: BorderSide(color: t.dividerHairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  color: accent.withValues(alpha: 0.14),
                  child: Center(child: VlIcon(icon, size: 14, color: accent)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                VlIcon('chevron-right', size: 13, color: t.textMuted),
              ],
            ),
            if (headline != null) ...[
              const SizedBox(height: 6),
              Text(
                headline!,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharpInsightTileCard extends StatelessWidget {
  const _SharpInsightTileCard({
    super.key,
    required this.bg,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color bg;
  final String icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            left: BorderSide(color: accent, width: 3),
            top: BorderSide(color: t.dividerHairline),
            right: BorderSide(color: t.dividerHairline),
            bottom: BorderSide(color: t.dividerHairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  color: accent.withValues(alpha: 0.14),
                  child: Center(child: VlIcon(icon, size: 14, color: accent)),
                ),
                const Spacer(),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontBase,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
