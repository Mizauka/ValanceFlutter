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

/// Flat, borderless State Notes (`状态留意`) card body mounted on the Home
/// dashboard ([CurveWorkspace]) so users can reorder, resize, or hide it via
/// Home layout customization:
/// - Top-2 prioritized deterministic advice banners (`VlCalloutBanner`)
/// - Smooth `VlCollapse` (.tree-collapse) expand/collapse for remaining items
class FeelingStateNotesCardBody extends StatefulWidget {
  const FeelingStateNotesCardBody({super.key});

  @override
  State<FeelingStateNotesCardBody> createState() =>
      _FeelingStateNotesCardBodyState();
}

class _FeelingStateNotesCardBodyState extends State<FeelingStateNotesCardBody> {
  bool _expandAllAdvice = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings, ctrl.engine, ctrl.locale]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        final allAdvice = [
          for (final item in ctrl.feelings.advice)
            _localizeAdviceSubject(item, ctrl, loc),
        ];
        final primaryAdvice = allAdvice.take(2).toList();
        final overflowAdvice = allAdvice.skip(2).toList();

        if (allAdvice.isEmpty) {
          return VlEmptyState(
            compact: true,
            shape: M3ShapeName.clover4,
            icon: 'compass',
            title: fMsg.adviceEmptyHint,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < primaryAdvice.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _AdviceBanner(item: primaryAdvice[i], msg: fMsg),
            ],
            if (overflowAdvice.isNotEmpty) ...[
              const SizedBox(height: 6),
              VlCollapse(
                open: _expandAllAdvice,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in overflowAdvice) ...[
                      _AdviceBanner(item: item, msg: fMsg),
                      const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),
              VlButton(
                key: const ValueKey('feelings-advice-expand-btn'),
                variant: VlButtonVariant.neutral,
                shape: VlButtonShape.morph,
                size: VlButtonSize.md,
                block: true,
                icon: 'chevron-down',
                iconTurns: _expandAllAdvice ? 0.5 : 0.0,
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
        );
      },
    );
  }
}

FeelingAdviceItem _localizeAdviceSubject(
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

/// Flat, borderless Feelings × Pharmacology insights section placed at the top
/// of Insights (above Tolerance):
/// - 1-click zero-cost 7-day anonymized Markdown Prompt copy button
/// - 4-quadrant dose trajectory map (`VlQuadrantCanvas` in trajectory mode)
///
/// Prioritized State Notes (`状态留意`) now live on the Home dashboard via
/// [FeelingStateNotesCardBody] (`HomeCardId.stateNotes`).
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

enum _TrajectoryViewMode { day, week, dose }

class _FeelingsInsightsSectionState extends State<FeelingsInsightsSection> {
  String? _selectedDoseId;
  String? _selectedDayKey;
  _TrajectoryViewMode? _userSelectedMode;

  Future<void> _copyWeeklyPrompt(ValenceAppController ctrl) async {
    final fMsg = ctrl.messages.feelings;
    final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
    final prompt = buildWeeklyFeelingAnalysisPrompt(
      analytics: ctrl.feelings.analytics,
      msg: fMsg,
      nowH: nowH,
      additionalDdiWarnings: ctrl.prefs.isFeelingsOnlyMode
          ? const []
          : ctrl.engine.activeDdiWarnings,
      moodOnly: ctrl.prefs.isFeelingsOnlyMode,
    );
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!mounted) return;
    ctrl.toast.show(fMsg.promptCopiedToast, tone: VlToastTone.success);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.feelings,
        ctrl.engine,
        ctrl.prefs,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        final analytics = ctrl.feelings.analytics;
        final trajectories = analytics.trajectories;
        final dayTrajectories = analytics.dayTrajectories;
        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;
        final canShowDoseMode = !isFeelingsOnly && trajectories.isNotEmpty;

        final _TrajectoryViewMode activeMode;
        if (_userSelectedMode != null &&
            (_userSelectedMode != _TrajectoryViewMode.dose ||
                canShowDoseMode)) {
          activeMode = _userSelectedMode!;
        } else {
          activeMode = canShowDoseMode
              ? _TrajectoryViewMode.dose
              : _TrajectoryViewMode.day;
        }

        FeelingDoseTrajectory? activeDoseTrajectory;
        if (trajectories.isNotEmpty) {
          activeDoseTrajectory = trajectories.first;
          for (final tr in trajectories) {
            if (tr.doseId == _selectedDoseId) {
              activeDoseTrajectory = tr;
              break;
            }
          }
        }

        FeelingDayTrajectory? activeDayTrajectory;
        if (dayTrajectories.isNotEmpty) {
          activeDayTrajectory = dayTrajectories.first;
          for (final dt in dayTrajectories) {
            if (dt.dayKey == _selectedDayKey) {
              activeDayTrajectory = dt;
              break;
            }
          }
        }

        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final weekCutoffH = nowH - 7.0 * 24.0;
        final weekEntries = [
          for (final ctx in analytics.contexts)
            if (ctx.entry.timeH >= weekCutoffH) ctx.entry,
        ];
        final recentWeekSlice = weekEntries.length > 40
            ? weekEntries.sublist(weekEntries.length - 40)
            : weekEntries;

        final List<VlQuadrantTrajectoryNode> nodes;
        switch (activeMode) {
          case _TrajectoryViewMode.dose:
            nodes = activeDoseTrajectory == null
                ? const []
                : [
                    for (final wp in activeDoseTrajectory.waypoints)
                      VlQuadrantTrajectoryNode(
                        valence: wp.valence,
                        arousal: wp.arousal,
                        spread: wp.spread,
                        label:
                            '${fMsg.phaseLabel(wp.phase)} · ${_formatClockOnly(wp.timeH)}',
                      ),
                  ];
          case _TrajectoryViewMode.day:
            nodes = activeDayTrajectory == null
                ? const []
                : [
                    for (final e in activeDayTrajectory.entries)
                      VlQuadrantTrajectoryNode(
                        valence: e.valence,
                        arousal: e.arousal,
                        spread: e.spread,
                        label:
                            '${_formatClockOnly(e.timeH)} · ${fMsg.zoneLabel(e.zone)}',
                      ),
                  ];
          case _TrajectoryViewMode.week:
            nodes = [
              for (final e in recentWeekSlice)
                VlQuadrantTrajectoryNode(
                  valence: e.valence,
                  arousal: e.arousal,
                  spread: e.spread,
                  label: _formatShortTime(e.timeH),
                ),
            ];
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
              size: VlButtonSize.md,
              block: true,
              icon: 'copy',
              onPressed: () => _copyWeeklyPrompt(ctrl),
              child: Text(fMsg.copyPromptBtn),
            ),
            const SizedBox(height: 14),

            // 4-Quadrant Affect Trajectory Map (supports By Day, 7 Days, and By Dose)
            FlatSectionHeader(title: fMsg.trajectoryTitle),
            const SizedBox(height: 2),
            Text(
              activeMode == _TrajectoryViewMode.dose
                  ? fMsg.trajectorySubtitle
                  : fMsg.trajectoryDaySubtitle,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            VlSegmentedControl<_TrajectoryViewMode>(
              key: const ValueKey('feelings-trajectory-mode-seg'),
              value: activeMode,
              size: VlSegmentSize.sm,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                if (canShowDoseMode)
                  VlSegmentOption(
                    value: _TrajectoryViewMode.dose,
                    label: fMsg.trajectoryModeDose,
                  ),
                VlSegmentOption(
                  value: _TrajectoryViewMode.day,
                  label: fMsg.trajectoryModeDay,
                ),
                VlSegmentOption(
                  value: _TrajectoryViewMode.week,
                  label: fMsg.trajectoryModeWeek,
                ),
              ],
              onChanged: (next) => setState(() => _userSelectedMode = next),
            ),
            const SizedBox(height: 10),
            if (activeMode == _TrajectoryViewMode.dose &&
                activeDoseTrajectory != null) ...[
              VlSelect<String>(
                key: const ValueKey('feelings-trajectory-select'),
                value: activeDoseTrajectory.doseId,
                options: [
                  for (final tr in trajectories.take(12))
                    VlSelectOption(
                      value: tr.doseId,
                      label: () {
                        final d = ctrl.engine.getDrug(tr.drugId);
                        final name = d != null
                            ? getDrugPrimaryName(d, loc)
                            : tr.drugName;
                        return '$name · ${_formatShortTime(tr.doseTimeH)}';
                      }(),
                    ),
                ],
                onChanged: (id) => setState(() => _selectedDoseId = id),
              ),
              const SizedBox(height: 10),
            ] else if (activeMode == _TrajectoryViewMode.day &&
                activeDayTrajectory != null) ...[
              VlSelect<String>(
                key: const ValueKey('feelings-day-trajectory-select'),
                value: activeDayTrajectory.dayKey,
                options: [
                  for (final dt in dayTrajectories.take(14))
                    VlSelectOption(
                      value: dt.dayKey,
                      label:
                          '${dt.dayDate.month}/${dt.dayDate.day} · '
                          '${fMsg.trajectoryDayEntriesCount(dt.entries.length)}',
                    ),
                ],
                onChanged: (key) => setState(() => _selectedDayKey = key),
              ),
              const SizedBox(height: 10),
            ],
            if (nodes.isEmpty)
              VlEmptyState(
                compact: true,
                shape: M3ShapeName.softBurst,
                icon: 'curve',
                title: fMsg.trajectoryTitle,
                description: activeMode == _TrajectoryViewMode.dose
                    ? fMsg.trajectoryEmptyHint
                    : fMsg.trajectoryDayEmptyHint,
              )
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: VlQuadrantCanvas(
                      key: const ValueKey('feelings-trajectory-canvas'),
                      interactive: false,
                      labels: VlQuadrantLabels(
                        topRight: fMsg.quadTopRight,
                        bottomRight: fMsg.quadBottomRight,
                        topLeft: fMsg.quadTopLeft,
                        bottomLeft: fMsg.quadBottomLeft,
                      ),
                      trajectoryNodes: nodes,
                    ),
                  ),
                ),
              ),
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
                  icon: 'maximize',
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
                        size: VlButtonSize.md,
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
