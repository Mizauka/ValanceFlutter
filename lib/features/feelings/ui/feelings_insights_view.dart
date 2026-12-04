import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../ui/widgets/flat_ui.dart';
import '../domain/feeling_advice_engine.dart';
import '../domain/feeling_correlator.dart';
import '../domain/feeling_models.dart';
import '../domain/feeling_prompt_builder.dart';
import 'feeling_composer.dart';

/// Full-featured Feelings × Pharmacology insights section:
/// - 1-click zero-cost 7-day anonymized Markdown Prompt copy button
/// - 26-rule deterministic local advice cards
/// - 4-quadrant dose trajectory map (baseline -> onset -> peak -> comedown)
/// - Phase-bucketed emotional offset statistics
/// - Recent feelings log with live/frozen PK context & delete action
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
        final advice = ctrl.feelings.advice;
        final trajectories = analytics.trajectories;
        final buckets = analytics.phaseBuckets;
        final recent = analytics.contexts.reversed.take(15).toList();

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
              FeelingComposer(expanded: true),
              const FlatSectionDivider(),
            ],

            // Section header + Zero-cost AI Prompt button
            Row(
              children: [
                VlIcon('compass', size: 15, color: t.primary.text),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    fMsg.insightsSectionTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontMd,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                VlTag(
                  size: VlTagSize.sm,
                  tone: VlTone.neutral,
                  child: Text(fMsg.sampleCountBadge(ctrl.feelings.entries.length)),
                ),
              ],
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

            // 1. Deterministic Local Advice Cards
            _SectionHeader(title: fMsg.adviceTitle),
            const SizedBox(height: 8),
            if (advice.isEmpty)
              _EmptyHintBox(text: fMsg.adviceEmptyHint)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in advice) ...[
                    _AdviceCard(item: item, msg: fMsg),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            const SizedBox(height: 8),

            // 2. 4-Quadrant Dose Trajectory Map
            _SectionHeader(
              title: fMsg.trajectoryTitle,
              subtitle: fMsg.trajectorySubtitle,
            ),
            const SizedBox(height: 8),
            if (activeTrajectory == null)
              _EmptyHintBox(text: fMsg.trajectoryEmptyHint)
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
                        label: fMsg.phaseLabel(wp.phase),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // 3. Phase-Bucketed Emotional Shifts
            _SectionHeader(title: fMsg.phaseStatsTitle),
            const SizedBox(height: 8),
            if (buckets.isEmpty)
              _EmptyHintBox(text: fMsg.phaseStatsEmptyHint)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final b in buckets.take(8)) ...[
                    _PhaseBucketCard(bucket: b, ctrl: ctrl, msg: fMsg),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            const SizedBox(height: 14),

            // 4. Recent Feelings Timeline
            _SectionHeader(title: fMsg.recentLogsTitle),
            const SizedBox(height: 8),
            if (recent.isEmpty)
              _EmptyHintBox(text: fMsg.recentLogsEmptyHint)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ctx in recent) ...[
                    _FeelingLogCard(
                      ctx: ctx,
                      ctrl: ctrl,
                      msg: fMsg,
                      onDelete: () async {
                        await ctrl.feelings.deleteFeeling(ctx.entry.id);
                        if (!context.mounted) return;
                        ctrl.toast.show(
                          fMsg.deletedToast,
                          tone: VlToastTone.info,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Desktop left-sidebar Feelings panel (quick quadrant composer + button to
/// open the full Feelings × Pharmacology workspace tab + top advice preview).
class FeelingsSidebarPanel extends StatelessWidget {
  const FeelingsSidebarPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings, ctrl.locale]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        return VlScrollArea(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  VlIcon('compass', size: 15, color: t.primary.text),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      fMsg.sectionTitle,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FeelingComposer(
                expanded: false,
                onToggleExpanded: () =>
                    ctrl.workbench.openFeelingsWorkspace(ctrl.locale.locale),
              ),
              const SizedBox(height: 10),
              VlButton(
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                size: VlButtonSize.sm,
                block: true,
                icon: 'sparkles',
                onPressed: () =>
                    ctrl.workbench.openFeelingsWorkspace(ctrl.locale.locale),
                child: Text(fMsg.insightsSectionTitle),
              ),
              if (ctrl.feelings.advice.isNotEmpty) ...[
                const SizedBox(height: 14),
                _SectionHeader(title: fMsg.adviceTitle),
                const SizedBox(height: 8),
                for (final item in ctrl.feelings.advice.take(2)) ...[
                  _AdviceCard(item: item, msg: fMsg),
                  const SizedBox(height: 6),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Desktop workspace tab view hosting full expanded composer + complete
/// Feelings × Pharmacology insights dashboard.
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: scale.fontSm,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyHintBox extends StatelessWidget {
  const _EmptyHintBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgActivity,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.dividerHairline),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: t.textMuted,
          fontSize: scale.fontXs,
          height: 1.5,
        ),
      ),
    );
  }
}

class _AdviceCard extends StatelessWidget {
  const _AdviceCard({required this.item, required this.msg});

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
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _PhaseBucketCard extends StatelessWidget {
  const _PhaseBucketCard({
    required this.bucket,
    required this.ctrl,
    required this.msg,
  });

  final FeelingPhaseBucket bucket;
  final ValenceAppController ctrl;
  final FeelingsMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final drug = ctrl.engine.getDrug(bucket.drugId);
    final name = drug != null ? getDrugPrimaryName(drug, loc) : bucket.drugName;
    final dotColor = vlQuadrantColor(bucket.meanValence, bucket.meanArousal, t);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.dividerHairline),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name · ${msg.phaseLabel(bucket.phase)}',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  msg.deltaVsBaseline(
                    _signedPct(bucket.deltaValence),
                    _signedPct(bucket.deltaArousal),
                  ),
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontXs,
                  ),
                ),
              ],
            ),
          ),
          VlTag(
            size: VlTagSize.sm,
            tone: VlTone.neutral,
            child: Text(msg.sampleCountBadge(bucket.sampleCount)),
          ),
        ],
      ),
    );
  }
}

class _FeelingLogCard extends StatelessWidget {
  const _FeelingLogCard({
    required this.ctx,
    required this.ctrl,
    required this.msg,
    required this.onDelete,
  });

  final ResolvedFeelingContext ctx;
  final ValenceAppController ctrl;
  final FeelingsMessages msg;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final loc = ctrl.locale.locale;
    final e = ctx.entry;
    final color = vlQuadrantColor(e.valence, e.arousal, t);
    final subs = ctx.effectiveSubstances.where((s) => s.isActive).toList();

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '${msg.zoneLabel(e.zone)} · ${_formatShortTime(e.timeH)}',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              VlTag(
                size: VlTagSize.sm,
                tone: ctx.usedLiveEngine ? VlTone.info : VlTone.neutral,
                child: Text(
                  ctx.usedLiveEngine
                      ? msg.liveSyncedBadge
                      : msg.frozenSnapshotBadge,
                ),
              ),
              const SizedBox(width: 4),
              VlIconButton(
                icon: 'trash',
                size: VlIconButtonSize.sm,
                tooltip: msg.deleteBtn,
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${msg.valenceLabel} ${_signed(e.valence)} · '
            '${msg.arousalLabel} ${_signed(e.arousal)} · '
            '${msg.spreadLabel} ${(e.spread * 100).round()}%',
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
            ),
          ),
          if (subs.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${msg.activeContextPrefix}${subs.take(3).map((s) {
                final d = ctrl.engine.getDrug(s.drugId);
                final label = d != null ? getDrugPrimaryName(d, loc) : s.drugName;
                final phase = s.phase != null ? ' (${getLocalizedEffectPhaseLabel(s.phase!, loc)})' : '';
                return '$label$phase';
              }).join(', ')}',
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
              ),
            ),
          ],
          if (e.tags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final tag in e.tags)
                  VlTag(
                    size: VlTagSize.sm,
                    tone: VlTone.neutral,
                    child: Text(msg.tagLabel(tag)),
                  ),
              ],
            ),
          ],
          if (e.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              e.note,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

String _signedPct(double v) {
  final p = (v * 100).round();
  return p >= 0 ? '+$p%' : '$p%';
}

String _formatShortTime(double timeH) {
  final dt = DateTime.fromMillisecondsSinceEpoch((timeH * 3600000.0).round());
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.month}/${dt.day} $hh:$mm';
}
