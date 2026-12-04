import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../domain/feeling_models.dart';

/// Streamlined, flat, borderless Affect Circumplex feeling composer built
/// exclusively with `valance_ui` components:
/// - Compact top-right `VlDateTimePicker(compact: true)` capsule (no heavy
///   bottom date form taking over the sheet)
/// - Full-screen quadrant button opening [FeelingFullCanvasPage] (`VlPushPage`)
/// - Contextual tags hidden on initial open; after touching the quadrant,
///   smoothly surfaces 4 quadrant-relevant tags + a `+ 更多` toggle
/// - Dedicated Note button styled identically to `DoseFormView`'s substance
///   picker, opening [FeelingNoteEditorPage] (`VlPushPage`)
class FeelingComposer extends StatefulWidget {
  const FeelingComposer({
    super.key,
    this.expanded = false,
    this.onSaved,
    this.inDockSheet = false,
  });

  final bool expanded;
  final ValueChanged<FeelingEntry>? onSaved;
  final bool inDockSheet;

  @override
  State<FeelingComposer> createState() => _FeelingComposerState();
}

class _FeelingComposerState extends State<FeelingComposer> {
  final GlobalKey _canvasBoxKey = GlobalKey();
  bool _saving = false;
  bool _showAllTags = false;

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
      setState(() => _showAllTags = false);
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
        ctrl.feelings.draft,
      ]),
      builder: (context, _) {
        final draft = ctrl.feelings.draft;
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;

        final zone = classifyVlQuadrantZone(
          draft.effectiveValence,
          draft.effectiveArousal,
        );
        final accent = vlQuadrantColor(
          draft.effectiveValence,
          draft.effectiveArousal,
          t,
        );
        final maxCanvasSide = widget.expanded ? 440.0 : 380.0;
        final contextualTags = FeelingTagCatalog.contextualTagsFor(zone);
        final contextualSet = contextualTags.toSet();
        final primaryTags = _showAllTags
            ? contextualTags
            : {
                ...contextualTags,
                ...draft.selectedTags,
              }.toList(growable: false);
        final extraTags = [
          for (final id in FeelingTagCatalog.allTags)
            if (!contextualSet.contains(id)) id,
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Uncrowded readout header: full width for state label + V/A without truncation
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  color: draft.hasSelection ? accent : t.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    draft.hasSelection
                        ? '${fMsg.zoneLabel(zone)}  ·  '
                              'V ${_signed(draft.effectiveValence)}  '
                              'A ${_signed(draft.effectiveArousal)}'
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
              ],
            ),
            const SizedBox(height: 10),

            // Compact in half-height Dock-to-Sheet so actions + Save stay visible;
            // morphs to a true 1:1 square in full-height Sheet (non-fullscreen) & desktop.
            LayoutBuilder(
              builder: (context, constraints) {
                final availW = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : 320.0;
                final squareSide = math.min(availW, maxCanvasSide);
                final targetHeight = (widget.inDockSheet && !widget.expanded)
                    ? math.min(208.0, squareSide)
                    : squareSide;
                return Center(
                  child: AnimatedContainer(
                    key: _canvasBoxKey,
                    duration: VlMotion.reducedOf(context)
                        ? Duration.zero
                        : VlMotion.medium,
                    curve: VlMotion.continuity,
                    width: squareSide,
                    height: targetHeight,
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
                );
              },
            ),
            const SizedBox(height: 10),

            // Balanced compact canvas toolbar: time capsule on left, sm icon buttons on right
            Row(
              children: [
                VlDateTimePicker(
                  key: const ValueKey('feeling-datetime-picker'),
                  compact: true,
                  nowText: fMsg.nowShortLabel,
                  value: draft.timestamp,
                  onChanged: draft.setTimestamp,
                ),
                const Spacer(),
                if (draft.hasSelection) ...[
                  VlIconButton(
                    icon: 'undo',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.undoBtn,
                    onPressed: draft.undo,
                  ),
                  const SizedBox(width: 6),
                  VlIconButton(
                    icon: 'trash',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.clearBtn,
                    onPressed: draft.clearCanvas,
                  ),
                  const SizedBox(width: 6),
                ],
                VlIconButton(
                  key: const ValueKey('feeling-canvas-fullscreen-btn'),
                  icon: 'maximize',
                  size: VlIconButtonSize.sm,
                  tooltip: fMsg.expandFullTooltip,
                  onPressed: () {
                    final box =
                        _canvasBoxKey.currentContext?.findRenderObject()
                            as RenderBox?;
                    final rect = (box != null && box.hasSize)
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    ctrl.workbench.openFeelingCanvasPage(loc, sourceRect: rect);
                  },
                ),
              ],
            ),

            // Dynamic contextual tags: flush-left aligned in both collapsed & expanded
            // states, and reusing VlCollapse (.tree-collapse) for both tray & "+ 更多".
            VlCollapse(
              open: draft.hasSelection,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.start,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tagId in primaryTags)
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
                          VlTag(
                            key: const ValueKey('feeling-tags-more-chip'),
                            size: VlTagSize.sm,
                            clickable: true,
                            tone: VlTone.neutral,
                            onTap: () => setState(
                              () => _showAllTags = !_showAllTags,
                            ),
                            child: Text(
                              _showAllTags
                                  ? fMsg.collapseAdvice
                                  : '+ ${fMsg.moreTagsBtn}',
                            ),
                          ),
                        ],
                      ),
                      VlCollapse(
                        open: _showAllTags,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              alignment: WrapAlignment.start,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final tagId in extraTags)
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
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Dedicated Note button styled identically to DoseFormView's substance picker -> opens Note Editor PushPage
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
            const SizedBox(height: 12),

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
