import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../ui/widgets/flat_ui.dart';
import '../domain/feeling_advice_engine.dart';
import '../domain/feeling_correlator.dart';
import '../domain/feeling_prompt_builder.dart';
import 'feeling_composer.dart';

/// Flat, borderless Feelings × Pharmacology insights section placed at the top
/// of Insights (above Tolerance):
/// - 1-click zero-cost 7-day anonymized Markdown Prompt copy button
/// - Top-2 prioritized state notes (`VlCalloutBanner`) with smooth animated
///   expand/collapse for overflow cards so the page never becomes a wall of text
/// - 4-quadrant dose trajectory map (`VlQuadrantCanvas` in trajectory mode)
class FeelingsInsightsSection extends StatefulWidget {
  const FeelingsInsightsSection({
    super.key,
    this.showComposer = false,
  });

  final bool showComposer;

  @override
  State<FeelingsInsightsSection> createState() =>
      _FeelingsInsightsSectionState();
}

class _FeelingsInsightsSectionState extends State<FeelingsInsightsSection> {
  String? _selectedDoseId;
  bool _expandAllAdvice = false;

  Future<void> _copyWeeklyPrompt(ValenceAppController ctrl) async {
    final fMsg = ctrl.messages.feelings;
    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    final prompt = buildWeeklyFeelingAnalysisPrompt(
      analytics: ctrl.feelings.analytics,
      msg: fMsg,
      nowH: nowH,
    );
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!mounted) return;
    ctrl.toast.show(fMsg.promptCopiedToast, tone: VlToastTone.success);
  }

  FeelingAdviceItem _localizeSubject(
    FeelingAdviceItem item,
    ValenceAppController ctrl,
    VlLocale loc,
  ) {
    final id = item.subjectDrugId;
    final rawName = item.subjectName;
    if ((id == null || id.isEmpty) && (rawName == null || rawName.isEmpty)) {
      return item;
    }
    final direct = id != null ? ctrl.engine.getDrug(id) : null;
    if (direct != null) {
      return item.withSubjectName(getDrugPrimaryName(direct, loc));
    }
    final resolved = resolveDisplayDrugName(
      id ?? '',
      rawName ?? '',
      ctrl.engine.allDrugs,
      loc,
    );
    return item.withSubjectName(resolved.isNotEmpty ? resolved : rawName);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings, ctrl.engine, ctrl.locale]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        final analytics = ctrl.feelings.analytics;
        final allAdvice = [
          for (final item in ctrl.feelings.advice)
            _localizeSubject(item, ctrl, loc),
        ];
        final primaryAdvice = allAdvice.take(2).toList();
        final overflowAdvice = allAdvice.skip(2).toList();
        final trajectories = analytics.trajectories;

        FeelingDoseTrajectory? activeTrajectory;
        if (trajectories.isNotEmpty) {
          activeTrajectory = trajectories.first;
          for (final tr in trajectories) {
            if (tr.doseId == _selectedDoseId) {
              activeTrajectory = tr;
              break;
            }
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showComposer) ...[
              const FeelingComposer(expanded: true),
              const FlatSectionDivider(),
            ],

            // Flat flush section header + zero-cost AI Prompt export button
            FlatSectionHeader(
              title: fMsg.insightsSectionTitle,
              meta: fMsg.sampleCountBadge(ctrl.feelings.entries.length),
            ),
            const SizedBox(height: 10),
            VlButton(
              key: const ValueKey('feelings-copy-prompt-btn'),
              variant: VlButtonVariant.secondary,
              shape: VlButtonShape.morph,
              size: scale.isPhone ? VlButtonSize.md : VlButtonSize.sm,
              block: true,
              icon: 'copy',
              onPressed: () => _copyWeeklyPrompt(ctrl),
              child: Text(fMsg.copyPromptBtn),
            ),
            const SizedBox(height: 14),

            // 1. Prioritized State Notes (max 2 visible by default + smooth expand)
            FlatSectionHeader(
              title: fMsg.adviceTitle,
              meta: allAdvice.isEmpty
                  ? null
                  : fMsg.groupCountBadge(allAdvice.length),
            ),
            const SizedBox(height: 8),
            if (allAdvice.isEmpty)
              VlEmptyState(
                compact: true,
                shape: M3ShapeName.clover4,
                icon: 'compass',
                title: fMsg.adviceTitle,
                description: fMsg.adviceEmptyHint,
              )
            else ...[
              for (final item in primaryAdvice) ...[
                _AdviceBanner(item: item, msg: fMsg),
                const SizedBox(height: 6),
              ],
              if (overflowAdvice.isNotEmpty) ...[
                AnimatedSize(
                  duration: VlMotion.medium,
                  curve: VlMotion.decel,
                  alignment: Alignment.topCenter,
                  child: AnimatedOpacity(
                    duration: VlMotion.fast,
                    opacity: _expandAllAdvice ? 1.0 : 0.0,
                    child: _expandAllAdvice
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final item in overflowAdvice) ...[
                                _AdviceBanner(item: item, msg: fMsg),
                                const SizedBox(height: 6),
                              ],
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
                VlButton(
                  key: const ValueKey('feelings-advice-expand-btn'),
                  variant: VlButtonVariant.ghost,
                  size: VlButtonSize.sm,
                  block: true,
                  icon: _expandAllAdvice ? 'chevron-up' : 'chevron-down',
                  onPressed: () =>
                      setState(() => _expandAllAdvice = !_expandAllAdvice),
                  child: Text(
                    _expandAllAdvice
                        ? fMsg.collapseAdvice
                        : fMsg.expandMoreAdvice(overflowAdvice.length),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),

            // 2. 4-Quadrant Dose Trajectory Map (flat borderless VlQuadrantCanvas)
            FlatSectionHeader(title: fMsg.trajectoryTitle),
            const SizedBox(height: 2),
            Text(
              fMsg.trajectorySubtitle,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            if (activeTrajectory == null)
              VlEmptyState(
                compact: true,
                shape: M3ShapeName.softBurst,
                icon: 'curve',
                title: fMsg.trajectoryTitle,
                description: fMsg.trajectoryEmptyHint,
              )
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final tr in trajectories.take(8))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: VlTag(
                          size: VlTagSize.sm,
                          clickable: true,
                          active: tr.doseId == activeTrajectory.doseId,
                          tone: tr.doseId == activeTrajectory.doseId
                              ? VlTone.primary
                              : VlTone.neutral,
                          onTap: () =>
                              setState(() => _selectedDoseId = tr.doseId),
                          child: Text(() {
                            final d = ctrl.engine.getDrug(tr.drugId);
                            final name = d != null
                                ? getDrugPrimaryName(d, loc)
                                : tr.drugName;
                            return '$name · ${_formatShortTime(tr.doseTimeH)}';
                          }()),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 230,
                child: VlQuadrantCanvas(
                  key: const ValueKey('feelings-trajectory-canvas'),
                  interactive: false,
                  labels: VlQuadrantLabels(
                    topRight: fMsg.quadTopRight,
                    bottomRight: fMsg.quadBottomRight,
                    topLeft: fMsg.quadTopLeft,
                    bottomLeft: fMsg.quadBottomLeft,
                  ),
                  trajectoryNodes: [
                    for (final wp in activeTrajectory.waypoints)
                      VlQuadrantTrajectoryNode(
                        valence: wp.valence,
                        arousal: wp.arousal,
                        spread: wp.spread,
                        label:
                            '${fMsg.phaseLabel(wp.phase)} · ${_formatClockOnly(wp.timeH)}',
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

/// Desktop left-sidebar Feelings panel (flat borderless ValanceUI).
class FeelingsSidebarPanel extends StatelessWidget {
  const FeelingsSidebarPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings, ctrl.locale]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(
                title: fMsg.sectionTitle,
                action: VlIconButton(
                  icon: 'expand',
                  size: VlIconButtonSize.sm,
                  tooltip: fMsg.insightsSectionTitle,
                  onPressed: () =>
                      ctrl.workbench.openFeelingsWorkspace(ctrl.locale.locale),
                ),
              ),
              Expanded(
                child: VlScrollArea(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FeelingComposer(expanded: false),
                      const SizedBox(height: 10),
                      VlButton(
                        variant: VlButtonVariant.secondary,
                        shape: VlButtonShape.morph,
                        size: VlButtonSize.sm,
                        block: true,
                        icon: 'sparkles',
                        onPressed: () => ctrl.workbench.openFeelingsWorkspace(
                          ctrl.locale.locale,
                        ),
                        child: Text(fMsg.insightsSectionTitle),
                      ),
                      if (ctrl.feelings.advice.isNotEmpty) ...[
                        const FlatSectionDivider(),
                        FlatSectionHeader(title: fMsg.adviceTitle),
                        const SizedBox(height: 8),
                        for (final raw in ctrl.feelings.advice.take(2)) ...[
                          _AdviceBanner(
                            item: () {
                              final d = raw.subjectDrugId != null
                                  ? ctrl.engine.getDrug(raw.subjectDrugId!)
                                  : null;
                              if (d != null) {
                                return raw.withSubjectName(
                                  getDrugPrimaryName(d, loc),
                                );
                              }
                              return raw;
                            }(),
                            msg: fMsg,
                          ),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop workspace tab view hosting full composer + Feelings insights.
class FeelingsWorkspaceView extends StatelessWidget {
  const FeelingsWorkspaceView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WorkspaceViewHeader(title: fMsg.sectionTitle),
            const SizedBox(height: 12),
            const FeelingsInsightsSection(showComposer: true),
          ],
        );
      },
    );
  }
}

class _AdviceBanner extends StatelessWidget {
  const _AdviceBanner({required this.item, required this.msg});

  final FeelingAdviceItem item;
  final FeelingsMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final copy = msg.adviceCopy(item);
    final accent = switch (item.severity) {
      FeelingAdviceSeverity.warning => t.danger.base,
      FeelingAdviceSeverity.caution => t.warning.base,
      FeelingAdviceSeverity.info => t.info.base,
      FeelingAdviceSeverity.positive => t.success.base,
    };
    final icon = switch (item.severity) {
      FeelingAdviceSeverity.warning => 'warning',
      FeelingAdviceSeverity.caution => 'alert-circle',
      FeelingAdviceSeverity.info => 'info',
      FeelingAdviceSeverity.positive => 'check-circle',
    };

    return VlCalloutBanner(
      accentColor: accent,
      backgroundAlpha: 0.11,
      icon: icon,
      title: copy.title,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(11, 0, 11, 9),
          child: Text(
            copy.body,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontXs,
              height: 1.48,
            ),
          ),
        ),
      ],
    );
  }
}

String _formatShortTime(double timeH) {
  final dt = DateTime.fromMillisecondsSinceEpoch((timeH * 3600000.0).round());
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.month}/${dt.day} $hh:$mm';
}

String _formatClockOnly(double timeH) {
  final dt = DateTime.fromMillisecondsSinceEpoch((timeH * 3600000.0).round());
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
