import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../features/feelings/ui/feelings_insights_view.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/substance_colors_store.dart';
import '../../widgets/flat_ui.dart';
import 'insights_models.dart';

/// 1. Adherence Insights View (`依从性`)
class AdherenceInsightsView extends StatefulWidget {
  const AdherenceInsightsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<AdherenceInsightsView> createState() => _AdherenceInsightsViewState();
}

class _AdherenceInsightsViewState extends State<AdherenceInsightsView> {
  int _windowDays = 14;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final report = computeAdherenceReport(
          plans: ctrl.engine.plans,
          doses: ctrl.engine.doses,
          windowDays: _windowDays,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.adherenceTitle),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<int>(
              value: _windowDays,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 7, label: it.reportRange7d),
                const VlSegmentOption(value: 14, label: '14d'),
                VlSegmentOption(value: 30, label: it.reportRange30d),
              ],
              onChanged: (v) => setState(() => _windowDays = v),
            ),
            const SizedBox(height: 12),
            if (!report.hasPlans)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: VlEmptyState(
                  compact: true,
                  icon: 'calendar',
                  title: it.adherenceNoPlansTitle,
                  description: it.adherenceNoPlansDesc,
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _InsightStatBox(
                      label: it.adherenceOverallRate,
                      value: '${report.overallPct}%',
                      accent: report.overallPct >= 80
                          ? t.success.base
                          : t.warning.base,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _InsightStatBox(
                      label: it.adherenceStreakDays(report.streakDays),
                      value: '${report.streakDays}',
                      accent: t.primary.base,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                it.adherenceCompletedVsScheduled(
                  report.completedCount,
                  report.scheduledCount,
                ),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 14),
              FlatSectionHeader(title: it.adherenceHeatmapHeader),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final cell in report.dailyCells)
                      _AdherenceDaySquare(cell: cell),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FlatSectionHeader(title: it.adherencePerPlanHeader),
              const SizedBox(height: 8),
              for (var i = 0; i < report.perPlan.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _PlanAdherenceCard(
                  ctrl: ctrl,
                  row: report.perPlan[i],
                  loc: loc,
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _AdherenceDaySquare extends StatelessWidget {
  const _AdherenceDaySquare({required this.cell});

  final AdherenceDayCell cell;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final ratio = cell.ratio;
    final Color fill;
    final Color fg;
    if (ratio < 0) {
      fill = t.bgChip;
      fg = t.textMuted;
    } else if (ratio >= 0.99) {
      fill = t.success.base;
      fg = t.bgBase;
    } else if (ratio >= 0.5) {
      fill = t.primary.soft;
      fg = t.primary.text;
    } else if (ratio > 0) {
      fill = t.warning.soft;
      fg = t.warning.text;
    } else {
      fill = t.danger.soft;
      fg = t.danger.text;
    }
    return Container(
      width: 34,
      height: 34,
      color: fill,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${cell.day.day}',
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (cell.scheduled > 0)
            Text(
              '${cell.completed}/${cell.scheduled}',
              style: TextStyle(
                color: fg.withValues(alpha: 0.85),
                fontSize: 8.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanAdherenceCard extends StatelessWidget {
  const _PlanAdherenceCard({
    required this.ctrl,
    required this.row,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final PlanAdherenceRow row;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final plan = row.plan;
    final drug = ctrl.engine.getDrug(plan.drugId);
    final accent = ctrl.colors.getSubstanceFlutterColor(
      resolveSubstanceColorKey(
        groupId: drug?.groupId,
        drugId: plan.drugId,
        name: plan.drugName,
      ),
    );
    final pct = (row.ratio * 100).round();
    final name = plan.name.isNotEmpty
        ? plan.name
        : resolveDisplayDrugName(
            plan.drugId,
            plan.drugName,
            ctrl.engine.allDrugs,
            loc,
          );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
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
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontBase,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$pct% (${row.completedCount}/${row.scheduledCount})',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 4,
            child: ColoredBox(
              color: t.bgChip,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: row.ratio,
                  heightFactor: 1.0,
                  child: ColoredBox(color: accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. In Body Insights View (`体内`)
class InBodyInsightsView extends StatelessWidget {
  const InBodyInsightsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.prefs,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final nowH = dateTimeToEpochHours(DateTime.now());
        final snap = computeInBodySnapshot(ctrl: ctrl, nowH: nowH, loc: loc);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!inSheet) ...[
              WorkspaceViewHeader(title: it.inBodyTitle),
              const SizedBox(height: 10),
            ],
            if (snap.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: VlEmptyState(
                  compact: true,
                  icon: 'curve',
                  title: it.inBodyNothingActiveTitle,
                  description: it.inBodyNothingActiveDesc,
                ),
              )
            else ...[
              if (snap.pkItems.isNotEmpty) ...[
                FlatSectionHeader(
                  title: it.inBodyPkHeader,
                  meta: '${snap.pkItems.length}',
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < snap.pkItems.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _InBodyPkCard(ctrl: ctrl, item: snap.pkItems[i], loc: loc),
                ],
              ],
              if (snap.pkItems.isNotEmpty && snap.pdItems.isNotEmpty)
                const SizedBox(height: 14),
              if (snap.pdItems.isNotEmpty) ...[
                FlatSectionHeader(
                  title: it.inBodyPdHeader,
                  meta: '${snap.pdItems.length}',
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < snap.pdItems.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _InBodyPdCard(ctrl: ctrl, item: snap.pdItems[i], loc: loc),
                ],
              ],
            ],
            const SizedBox(height: 10),
            Text(
              it.toolDisclaimerBanner,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.4,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InBodyPkCard extends StatelessWidget {
  const _InBodyPkCard({
    required this.ctrl,
    required this.item,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final InBodyPkItem item;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final it = ctrl.messages.insightsTools;
    final accent = ctrl.colors.getSubstanceFlutterColor(
      resolveSubstanceColorKey(
        groupId: item.groupId,
        drugId: item.drugId,
        name: item.name,
      ),
    );
    final drug = ctrl.engine.getDrug(item.drugId);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: drug == null
          ? null
          : () => ctrl.workbench.openDrugDetailTab(drug, loc),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
        decoration: BoxDecoration(
          color: t.bgSurface,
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
                Expanded(
                  child: Text(
                    item.name,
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
                Text(
                  formatConcentration(item.currentValue, item.unit),
                  style: TextStyle(
                    color: accent,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 4,
              child: ColoredBox(
                color: t.bgChip,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: item.ratioOfPeak,
                    heightFactor: 1.0,
                    child: ColoredBox(color: accent),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  '${(item.ratioOfPeak * 100).round()}% peak',
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontXs,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (item.halfLifeH != null)
                  Text(
                    't½ ${formatCompactDurationH(item.halfLifeH!, loc)}',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                    ),
                  ),
                if (item.clearanceEtaH != null && item.clearanceEtaH! > 0.1)
                  Text(
                    it.inBodyClearanceEta(
                      formatCompactDurationH(item.clearanceEtaH!, loc),
                    ),
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InBodyPdCard extends StatelessWidget {
  const _InBodyPdCard({
    required this.ctrl,
    required this.item,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final InBodyPdItem item;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final it = ctrl.messages.insightsTools;
    final drug = ctrl.engine.getDrug(item.drugId);
    final accent = ctrl.colors.getSubstanceFlutterColor(
      resolveSubstanceColorKey(
        groupId: drug?.groupId,
        drugId: item.drugId,
        name: item.name,
      ),
    );
    final pct = (item.intensity * 100).round();
    final phaseLabel = getLocalizedEffectPhaseLabel(item.phase, loc);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: drug == null
          ? null
          : () => ctrl.workbench.openDrugDetailTab(drug, loc),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
        decoration: BoxDecoration(
          color: t.bgSurface,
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
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontMd,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  color: accent.withValues(alpha: 0.16),
                  child: Text(
                    '$phaseLabel · $pct%',
                    style: TextStyle(
                      color: accent,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 4,
              child: ColoredBox(
                color: t.bgChip,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: item.intensity.clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    child: ColoredBox(color: accent),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                if (item.remainingH > 0.1)
                  Text(
                    it.inBodyRemainingTime(
                      formatCompactDurationH(item.remainingH, loc),
                    ),
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                    ),
                  ),
                if (!item.isMaintenance && item.receptorR < 0.99)
                  Text(
                    'R=${(item.receptorR * 100).round()}%',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. Receptor Load Insights View (`受体负荷`)
class ReceptorLoadInsightsView extends StatefulWidget {
  const ReceptorLoadInsightsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<ReceptorLoadInsightsView> createState() =>
      _ReceptorLoadInsightsViewState();
}

class _ReceptorLoadInsightsViewState extends State<ReceptorLoadInsightsView> {
  double _windowHours = 24.0;

  static const List<Color> _palette = [
    Color(0xFFEF4444),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final nowH = dateTimeToEpochHours(DateTime.now());
        final report = computeReceptorLoadReport(
          ctrl: ctrl,
          nowH: nowH,
          windowHours: _windowHours,
          loc: loc,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.receptorLoadTitle),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<double>(
              value: _windowHours,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 24.0, label: it.receptorLoadWindow24h),
                VlSegmentOption(value: 168.0, label: it.receptorLoadWindow7d),
                VlSegmentOption(value: 720.0, label: it.receptorLoadWindow30d),
              ],
              onChanged: (v) => setState(() => _windowHours = v),
            ),
            const SizedBox(height: 12),
            if (report.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: VlEmptyState(
                  compact: true,
                  icon: 'biotech',
                  title: it.receptorLoadEmptyTitle,
                  description: it.receptorLoadEmptyDesc,
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      it.receptorLoadChartTitle,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 170,
                      child: CustomPaint(
                        painter: _ReceptorLoadPainter(
                          tokens: t,
                          systems: report.systems.take(6).toList(),
                          palette: _palette,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < report.systems.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _ReceptorSystemCard(
                  system: report.systems[i],
                  accent: _palette[i % _palette.length],
                  it: it,
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _ReceptorLoadPainter extends CustomPainter {
  const _ReceptorLoadPainter({
    required this.tokens,
    required this.systems,
    required this.palette,
  });

  final VlThemeTokens tokens;
  final List<ReceptorLoadSystem> systems;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = tokens.dividerHairline
      ..strokeWidth = 1;
    for (final frac in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final y = size.height * (1.0 - frac);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (var sIdx = 0; sIdx < systems.length; sIdx++) {
      final vals = systems[sIdx].values;
      if (vals.length < 2) continue;
      final color = palette[sIdx % palette.length];
      final path = Path();
      for (var i = 0; i < vals.length; i++) {
        final x = (i / (vals.length - 1)) * size.width;
        final y = size.height * (1.0 - vals[i].clamp(0.0, 1.0));
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ReceptorLoadPainter oldDelegate) => true;
}

class _ReceptorSystemCard extends StatelessWidget {
  const _ReceptorSystemCard({
    required this.system,
    required this.accent,
    required this.it,
  });

  final ReceptorLoadSystem system;
  final Color accent;
  final InsightsToolsMessages it;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final curPct = (system.currentLoad * 100).round();
    final peakPct = (system.peakLoad * 100).round();
    final avgPct = (system.avgLoad * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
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
              Expanded(
                child: Text(
                  system.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontBase,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$curPct%',
                style: TextStyle(
                  color: accent,
                  fontSize: scale.fontMd,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 4,
            child: ColoredBox(
              color: t.bgChip,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: system.currentLoad.clamp(0.0, 1.0),
                  heightFactor: 1.0,
                  child: ColoredBox(color: accent),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                '${it.receptorLoadPeakLabel} $peakPct%',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '${it.receptorLoadAvgLabel} $avgPct%',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (system.contributors.isNotEmpty)
                Text(
                  system.contributors.join(' · '),
                  style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 4. Patterns Insights View (`规律`)
class PatternsInsightsView extends StatelessWidget {
  const PatternsInsightsView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.feelings, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final report = computeDosingPatterns(
          doses: ctrl.engine.doses,
          allDrugs: ctrl.engine.allDrugs,
          loc: loc,
        );
        final weekdays = ctrl.messages.planEditor.weekdaysShort;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!inSheet) ...[
              WorkspaceViewHeader(title: it.patternsTitle),
              const SizedBox(height: 10),
            ],
            if (report.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: VlEmptyState(
                  compact: true,
                  icon: 'compass',
                  title: it.patternsEmptyTitle,
                  description: it.patternsEmptyDesc,
                ),
              )
            else ...[
              FlatSectionHeader(title: it.patternsTimeOfDayHeader),
              const SizedBox(height: 8),
              _SharpBarBucketBox(
                labels: it.patternsTimeBuckets,
                counts: report.timeOfDayBuckets,
                accent: t.primary.base,
              ),
              const SizedBox(height: 14),
              FlatSectionHeader(title: it.patternsWeekdayHeader),
              const SizedBox(height: 8),
              _SharpBarBucketBox(
                labels: weekdays,
                counts: report.weekdayBuckets,
                accent: t.secondary.base,
              ),
              const SizedBox(height: 14),
              FlatSectionHeader(title: it.patternsIntervalsHeader),
              const SizedBox(height: 8),
              for (var i = 0; i < report.intervals.take(10).length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border.all(color: t.dividerHairline),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          report.intervals[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        report.intervals[i].avgIntervalH != null
                            ? '${it.patternsAvgInterval(formatCompactDurationH(report.intervals[i].avgIntervalH!, loc))} · ${it.patternsDoseCount(report.intervals[i].doseCount)}'
                            : it.patternsDoseCount(
                                report.intervals[i].doseCount,
                              ),
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontXs,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const FlatSectionDivider(),
            const FeelingsInsightsSection(),
          ],
        );
      },
    );
  }
}

class _SharpBarBucketBox extends StatelessWidget {
  const _SharpBarBucketBox({
    required this.labels,
    required this.counts,
    required this.accent,
  });

  final List<String> labels;
  final List<int> counts;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final maxCount = counts.isEmpty ? 1 : math.max(1, counts.reduce(math.max));

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < math.min(labels.length, counts.length); i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${counts[i]}',
                    style: TextStyle(
                      color: counts[i] > 0 ? t.textPrimary : t.textMuted,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 68,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        height: math.max(3.0, (counts[i] / maxCount) * 68.0),
                        color: counts[i] > 0 ? accent : t.bgChip,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.textMuted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 5. Clinical Report Export View (`报告`)
class ReportExportView extends StatefulWidget {
  const ReportExportView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<ReportExportView> createState() => _ReportExportViewState();
}

class _ReportExportViewState extends State<ReportExportView> {
  int? _windowDays = 30;
  final Set<String> _sections = {
    'usage',
    'adherence',
    'inBody',
    'labs',
    'feelings',
    'inventory',
  };

  Future<void> _exportFile(ValenceAppController ctrl, String markdown) async {
    final it = ctrl.messages.insightsTools;
    try {
      final now = DateTime.now();
      final suggested =
          'valence-report-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.md';
      final saveLoc = await getSaveLocation(suggestedName: suggested);
      if (saveLoc == null) return;
      final bytes = Uint8List.fromList(utf8.encode(markdown));
      final xf = XFile.fromData(
        bytes,
        mimeType: 'text/markdown',
        name: suggested,
      );
      await xf.saveTo(saveLoc.path);
      if (mounted) {
        ctrl.toast.show(it.reportExportedToast, tone: VlToastTone.success);
      }
    } on Object catch (e) {
      if (mounted) {
        ctrl.toast.show(e.toString(), tone: VlToastTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.feelings,
        ctrl.inventory,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final preview = buildClinicalSummaryMarkdown(
          ctrl: ctrl,
          windowDays: _windowDays,
          sections: _sections,
        );
        final sectionDefs = <(String, String)>[
          ('usage', it.reportIncludeUsage),
          ('adherence', it.reportIncludeAdherence),
          ('inBody', it.reportIncludeInBody),
          ('labs', it.reportIncludeLabs),
          ('feelings', it.reportIncludeFeelings),
          ('inventory', it.reportIncludeInventory),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.reportsTitle),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<int?>(
              value: _windowDays,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 7, label: it.reportRange7d),
                VlSegmentOption(value: 30, label: it.reportRange30d),
                VlSegmentOption(value: 90, label: it.reportRange90d),
                VlSegmentOption(value: null, label: it.reportRangeAll),
              ],
              onChanged: (v) => setState(() => _windowDays = v),
            ),
            const SizedBox(height: 12),
            FlatSectionHeader(title: it.reportSectionsHeader),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < sectionDefs.length; i++) ...[
                    if (i > 0) Container(height: 1, color: t.dividerHairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              sectionDefs[i].$2,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          VlSwitch(
                            value: _sections.contains(sectionDefs[i].$1),
                            onChanged: (on) => setState(() {
                              if (on) {
                                _sections.add(sectionDefs[i].$1);
                              } else {
                                _sections.remove(sectionDefs[i].$1);
                              }
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VlButton(
                    key: const ValueKey('report-copy-btn'),
                    variant: VlButtonVariant.primary,
                    size: VlButtonSize.md,
                    icon: 'copy',
                    onPressed: () {
                      unawaited(Clipboard.setData(ClipboardData(text: preview)));
                      ctrl.toast.show(
                        it.reportCopiedToast,
                        tone: VlToastTone.success,
                      );
                    },
                    child: Text(it.reportCopyBtn),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VlButton(
                    key: const ValueKey('report-export-btn'),
                    variant: VlButtonVariant.secondary,
                    size: VlButtonSize.md,
                    icon: 'download',
                    onPressed: () => unawaited(_exportFile(ctrl, preview)),
                    child: Text(it.reportExportBtn),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FlatSectionHeader(title: it.reportPreviewHeader),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: SelectableText(
                preview,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontXs,
                  height: 1.5,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InsightStatBox extends StatelessWidget {
  const _InsightStatBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: accent, width: 2),
          left: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
