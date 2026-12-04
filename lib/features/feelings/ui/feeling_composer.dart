import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../ui/views/dose_form_widgets.dart';
import '../domain/feeling_models.dart';

/// Flat, borderless Affect Circumplex feeling composer built exclusively with
/// `valance_ui` components.
///
/// Bound to [FeelingsStore.draft] so opening the full-screen Quadrant Canvas
/// PushPage or the dedicated Note Editor PushPage preserves all drawn marks,
/// coordinates, tags, timestamp, and text losslessly.
class FeelingComposer extends StatefulWidget {
  const FeelingComposer({
    super.key,
    this.expanded = false,
    this.onSaved,
    this.inDockSheet = false,
  });

  /// When `true` (e.g. dock sheet stretched to full detent or desktop tab),
  /// shows the full 16-tag palette and slightly taller canvas.
  final bool expanded;

  /// Optional callback invoked after saving a feeling entry.
  final ValueChanged<FeelingEntry>? onSaved;

  final bool inDockSheet;

  @override
  State<FeelingComposer> createState() => _FeelingComposerState();
}

class _FeelingComposerState extends State<FeelingComposer> {
  bool _saving = false;

  Future<void> _save(ValenceAppController ctrl) async {
    final fMsg = ctrl.messages.feelings;
    if (!ctrl.feelings.draft.hasSelection) {
      ctrl.toast.show(fMsg.emptyCanvasToast, tone: VlToastTone.warning);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final entry = await ctrl.feelings.saveDraft();
      if (!mounted) return;
      ctrl.toast.show(fMsg.savedToast, tone: VlToastTone.success);
      widget.onSaved?.call(entry);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.engine,
        ctrl.feelings.draft,
      ]),
      builder: (context, _) {
        final draft = ctrl.feelings.draft;
        final fMsg = ctrl.messages.feelings;
        final df = ctrl.messages.doseForm;
        final loc = ctrl.locale.locale;

        final liveSnap = ctrl.engine.snapshotAt(draft.targetTimeH);
        final activeSubs = FrozenPkSnapshot.fromLive(
          liveSnap,
        ).substances.where((s) => s.isActive).toList();
        final zone = classifyVlQuadrantZone(
          draft.effectiveValence,
          draft.effectiveArousal,
        );
        final accent = vlQuadrantColor(
          draft.effectiveValence,
          draft.effectiveArousal,
          t,
        );
        final canvasHeight = widget.expanded ? 248.0 : 196.0;
        final tagIds = widget.expanded
            ? FeelingTagCatalog.allTags
            : FeelingTagCatalog.quickTags;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Precision readout bar + Undo / Clear / Full-Screen PushPage button
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  color: draft.hasSelection ? accent : t.textMuted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    draft.hasSelection
                        ? '${fMsg.zoneLabel(zone)}  ·  '
                              '${fMsg.valenceLabel} ${_signed(draft.effectiveValence)}  '
                              '${fMsg.arousalLabel} ${_signed(draft.effectiveArousal)}  '
                              '${fMsg.spreadLabel} ${(draft.effectiveSpread * 100).round()}%'
                        : fMsg.quickLogTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: draft.hasSelection
                          ? t.textPrimary
                          : t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (draft.hasSelection) ...[
                  VlIconButton(
                    icon: 'reset',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.undoBtn,
                    onPressed: draft.undo,
                  ),
                  const SizedBox(width: 2),
                  VlIconButton(
                    icon: 'trash',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.clearBtn,
                    onPressed: draft.clearCanvas,
                  ),
                ],
                const SizedBox(width: 2),
                VlIconButton(
                  key: const ValueKey('feeling-canvas-fullscreen-btn'),
                  icon: 'expand',
                  size: VlIconButtonSize.sm,
                  tooltip: fMsg.expandFullTooltip,
                  onPressed: () => ctrl.workbench.openFeelingCanvasPage(loc),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Flat, borderless Affect Circumplex Canvas (ValanceUI)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              height: canvasHeight,
              child: VlQuadrantCanvas(
                key: const ValueKey('feeling-quadrant-canvas'),
                points: draft.points,
                strokes: draft.strokes,
                overrideCentroid: draft.overrideCentroid,
                overrideSpread: draft.overrideSpread,
                labels: VlQuadrantLabels(
                  topRight: fMsg.quadTopRight,
                  bottomRight: fMsg.quadBottomRight,
                  topLeft: fMsg.quadTopLeft,
                  bottomLeft: fMsg.quadBottomLeft,
                  emptyHint: fMsg.canvasEmptyHint,
                ),
                onPointAdded: draft.addPoint,
                onStrokeAdded: draft.addStroke,
              ),
            ),

            // Borderless live PK/PD context strip separated by hairlines
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  VlIcon('biotech', size: 13, color: t.primary.text),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      activeSubs.isEmpty
                          ? '${fMsg.activeContextPrefix}${fMsg.noActiveSubstanceLabel}'
                          : '${fMsg.activeContextPrefix}${activeSubs.take(3).map((s) {
                              final d = ctrl.engine.getDrug(s.drugId);
                              final label = d != null ? getDrugPrimaryName(d, loc) : s.drugName;
                              final phaseStr = s.phase != null ? ' · ${getLocalizedEffectPhaseLabel(s.phase!, loc)}' : '';
                              return '$label$phaseStr';
                            }).join(' / ')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const VlSectionDivider(),
            const SizedBox(height: 10),

            // Somatic & cognitive tags (ValanceUI VlTag)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tagId in tagIds)
                  VlTag(
                    size: VlTagSize.sm,
                    clickable: true,
                    active: draft.selectedTags.contains(tagId),
                    tone: draft.selectedTags.contains(tagId)
                        ? VlTone.primary
                        : VlTone.neutral,
                    onTap: () => draft.toggleTag(tagId),
                    child: Text(fMsg.tagLabel(tagId)),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Dedicated note button styled identically to DoseFormView's substance picker -> opens Note Editor PushPage
            VlButton(
              key: const ValueKey('feeling-note-picker-btn'),
              variant: VlButtonVariant.outline,
              shape: VlButtonShape.morph,
              block: true,
              icon: 'comment',
              iconRight: 'chevron-right',
              onPressed: () => ctrl.workbench.openFeelingNotePage(loc),
              child: Text(
                draft.note.trim().isNotEmpty
                    ? draft.note.trim()
                    : fMsg.addNoteBtnPlaceholder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 10),

            // Standard ValanceUI Date/Time picker + QuickTimeChips (matching DoseFormView)
            VlDateTimePicker(
              key: const ValueKey('feeling-datetime-picker'),
              label: fMsg.timeLabel,
              value: draft.timestamp,
              onChanged: draft.setTimestamp,
            ),
            const SizedBox(height: 8),
            QuickTimeChips(
              df: df,
              onOffsetMinutes: (m) => draft.setTimestamp(
                DateTime.now().subtract(Duration(minutes: m)),
              ),
            ),
            const SizedBox(height: 14),

            VlButton(
              key: const ValueKey('feeling-save-btn'),
              variant: VlButtonVariant.primary,
              shape: VlButtonShape.morph,
              block: true,
              icon: 'check',
              loading: _saving,
              onPressed: () => _save(ctrl),
              child: Text(fMsg.saveBtn),
            ),
          ],
        );
      },
    );
  }
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);
