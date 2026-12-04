import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/flat_ui.dart';
import '../widgets/tolerance_timeline_chart.dart';

enum _ToleranceWindow { month1, month2, month6 }

/// Secondary page combining PsychonautWiki Journal's Tolerance Chart with the
/// PK/PD Receptor Downregulation ODE model (`1 - R(t)` continuous 0%–100% curve,
/// receptor sensitivity `R(t)`, dynamic `EC50` magnification, `k_down` & `k_rec`).
class ToleranceDetailView extends StatefulWidget {
  const ToleranceDetailView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<ToleranceDetailView> createState() => _ToleranceDetailViewState();
}

class _ToleranceDetailViewState extends State<ToleranceDetailView> {
  _ToleranceWindow _window = _ToleranceWindow.month2;

  double get _windowDays => switch (_window) {
    _ToleranceWindow.month1 => 30.0,
    _ToleranceWindow.month2 => 60.0,
    _ToleranceWindow.month6 => 180.0,
  };

  String _title(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.detailTitle;

  String _winLabel(_ToleranceWindow w, VlLocale loc) {
    final ts = getTvpMessages(loc).toleranceStats;
    return switch (w) {
      _ToleranceWindow.month1 => ts.windowMonth1,
      _ToleranceWindow.month2 => ts.windowMonth2,
      _ToleranceWindow.month6 => ts.windowMonth6,
    };
  }

  String _odeCurveHeader(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.detailOdeHeader;

  String _journalChartHeader(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.detailTimelineHeader;

  String _fullLabel(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.fullTolLabel;

  String _halfLabel(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.halfTolLabel;

  String _zeroLabel(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.zeroTolLabel;

  String _sensitivityLabel(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.sensitivityShiftLabel;

  String _paramsLabel(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.odeParamsLabel;

  String _crossText(VlLocale loc, String groupLabel) =>
      getTvpMessages(loc).toleranceStats.crossWithGroupText(groupLabel);

  String _activeBadge(VlLocale loc, int pct) =>
      getTvpMessages(loc).toleranceStats.activeTolBadge(pct);

  String _clearedBadge(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.baselineBadge;

  String _etaSuffix(VlLocale loc, double timeH) {
    final dt = epochHoursToDateTime(timeH);
    return getTvpMessages(
      loc,
    ).toleranceStats.etaDateSuffix('${dt.month}/${dt.day}');
  }

  String _emptyTitle(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.detailEmptyTitle;

  String _emptyDesc(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.detailEmptyDesc;

  String _legendFull(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.legendFull;

  String _legendHalf(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.legendHalf;

  String _disclaimerText(VlLocale loc) =>
      getTvpMessages(loc).toleranceStats.modelDisclaimer;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final futurePadH = 7.0 * 24.0;
        final windowStartH = nowH - _windowDays * 24.0;
        final windowEndH = nowH + futurePadH;

        final states = [
          for (final s in ctrl.engine.toleranceStates)
            if (s.segments.any(
                  (seg) => seg.endH >= windowStartH && seg.startH <= windowEndH,
                ) ||
                s.isActive)
              s,
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: _title(loc)),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<_ToleranceWindow>(
              value: _window,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                for (final w in _ToleranceWindow.values)
                  VlSegmentOption(value: w, label: _winLabel(w, loc)),
              ],
              onChanged: (next) => setState(() => _window = next),
            ),
            const SizedBox(height: 12),
            if (states.isEmpty)
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: VlEmptyState(
                  compact: true,
                  shape: M3ShapeName.clover4,
                  icon: 'clock',
                  title: _emptyTitle(loc),
                  description: _emptyDesc(loc),
                ),
              )
            else ...[
              // 1. Continuous 0%–100% PK/PD Receptor Downregulation Curve: 1 - R(t)
              FlatSectionHeader(
                title: _odeCurveHeader(loc),
                meta: '0% – 100%',
              ),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: EdgeInsets.all(scale.panePad),
                child: ReceptorToleranceCurveChart(
                  states: states,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  height: scale.isPhone ? 172 : 206,
                ),
              ),
              const SizedBox(height: 14),
              // 2. PsychonautWiki Journal-style Horizontal Tolerance Timeline
              FlatSectionHeader(title: _journalChartHeader(loc)),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: EdgeInsets.all(scale.panePad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ToleranceTimelineChart(
                      states: states,
                      windowStartH: windowStartH,
                      windowEndH: windowEndH,
                      nowH: nowH,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 8,
                              color: t.primary.base,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _legendFull(loc),
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 8,
                              color: t.primary.base.withValues(alpha: 0.36),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _legendHalf(loc),
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 3. Per-substance borderless breakdown cards (fade in after container expand)
              VlPushPageDelayedContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < states.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _buildSubstanceCard(
                        context: context,
                        ctrl: ctrl,
                        loc: loc,
                        state: states[i],
                        nowH: nowH,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      _disclaimerText(loc),
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                        height: 1.45,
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

  Widget _buildSubstanceCard({
    required BuildContext context,
    required ValenceAppController ctrl,
    required VlLocale loc,
    required SubstanceToleranceState state,
    required double nowH,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final colorKey = resolveSubstanceColorKey(
      groupId: state.groupId,
      drugId: state.drugId,
      name: state.name,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = getDrugPrimaryNameFromParts(
      drugId: state.drugId,
      name: state.name,
      zhName: state.zhName,
      locale: loc,
    );
    final pct = (state.currentTolerance * 100).round();
    final rPct = (state.currentReceptorR * 100).round();
    final halfText =
        formatToleranceDaysRange(state.profile.halfRangeDays, loc) +
        (state.estimatedHalfTimeH != null && state.estimatedHalfTimeH! > nowH
            ? _etaSuffix(loc, state.estimatedHalfTimeH!)
            : '');
    final zeroText =
        formatToleranceDaysRange(state.profile.zeroRangeDays, loc) +
        (state.estimatedZeroTimeH != null && state.estimatedZeroTimeH! > nowH
            ? _etaSuffix(loc, state.estimatedZeroTimeH!)
            : '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                color: state.isActive ? t.primary.soft : t.bgActivity,
                child: Text(
                  state.isActive
                      ? _activeBadge(loc, pct)
                      : _clearedBadge(loc),
                  style: TextStyle(
                    color: state.isActive ? t.primary.text : t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          color: t.bgSurface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kvRow(
                context,
                label: _sensitivityLabel(loc),
                value: '$rPct% · ×${state.ec50Multiplier.toStringAsFixed(2)}',
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(
                context,
                label: _paramsLabel(loc),
                value:
                    '${state.profile.kDown.toStringAsFixed(3)} / ${state.profile.kRec.toStringAsFixed(4)} h⁻¹',
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(
                context,
                label: _fullLabel(loc),
                value: formatToleranceBuildSpeed(state.profile.buildSpeed, loc),
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(context, label: _halfLabel(loc), value: halfText),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(context, label: _zeroLabel(loc), value: zeroText),
              if (state.profile.crossToleranceGroup != null) ...[
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    _crossText(
                      loc,
                      formatCrossToleranceGroupLabel(
                        state.profile.crossToleranceGroup!,
                        loc,
                      ),
                    ),
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _kvRow(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontSm,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
