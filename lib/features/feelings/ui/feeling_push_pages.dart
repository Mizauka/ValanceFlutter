import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';

/// Dedicated full-screen 2D Affect Circumplex PushPage opened from the
/// quadrant expand button inside [FeelingComposer].
///
/// Shares [FeelingsStore.draft] so every tap point, freehand stroke, and
/// fine-tuned slider value stays live across Dock-to-Sheet <-> PushPage.
class FeelingFullCanvasPage extends StatelessWidget {
  const FeelingFullCanvasPage({
    super.key,
    required this.onDone,
  });

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.feelings.draft, ctrl.locale]),
      builder: (context, _) {
        final draft = ctrl.feelings.draft;
        final fMsg = ctrl.messages.feelings;
        final zone = classifyVlQuadrantZone(
          draft.effectiveValence,
          draft.effectiveArousal,
        );
        final accent = vlQuadrantColor(
          draft.effectiveValence,
          draft.effectiveArousal,
          t,
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final safeBottom = MediaQuery.paddingOf(context).bottom;
            final availW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final availH = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height;
            final canvasH = math.min(
              math.max(260.0, availH * 0.46),
              math.max(260.0, availW - 32),
            );

            return VlScrollArea(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 20 + safeBottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Flat, borderless full-width Affect Circumplex canvas
                  SizedBox(
                    height: canvasH,
                    child: VlQuadrantCanvas(
                      key: const ValueKey('feeling-fullscreen-canvas'),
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
                  const SizedBox(height: 14),

                  VlSlider(
                    label: fMsg.valenceLabel,
                    value: (draft.effectiveValence * 100).roundToDouble(),
                    min: -100,
                    max: 100,
                    step: 5,
                    unit: '%',
                    tone: draft.effectiveValence >= 0
                        ? VlTone.success
                        : VlTone.danger,
                    onChanged: (v) => draft.setValence(v / 100.0),
                  ),
                  const SizedBox(height: 6),
                  VlSlider(
                    label: fMsg.arousalLabel,
                    value: (draft.effectiveArousal * 100).roundToDouble(),
                    min: -100,
                    max: 100,
                    step: 5,
                    unit: '%',
                    tone: VlTone.primary,
                    onChanged: (v) => draft.setArousal(v / 100.0),
                  ),
                  const SizedBox(height: 6),
                  VlSlider(
                    label: fMsg.spreadLabel,
                    value: (draft.effectiveSpread * 100).roundToDouble(),
                    min: 0,
                    max: 100,
                    step: 5,
                    unit: '%',
                    tone: VlTone.warning,
                    onChanged: (v) => draft.setSpread(v / 100.0),
                  ),
                  const SizedBox(height: 16),

                  VlButton(
                    key: const ValueKey('feeling-fullscreen-done-btn'),
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.morph,
                    block: true,
                    icon: 'check',
                    onPressed: onDone,
                    child: Text(fMsg.doneBtn),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Dedicated PushPage text editor for writing freeform feeling notes.
///
/// Bound directly to [FeelingsStore.draft.note] so edits reflect immediately
/// back on the note selector button inside [FeelingComposer].
class FeelingNoteEditorPage extends StatefulWidget {
  const FeelingNoteEditorPage({
    super.key,
    required this.onDone,
  });

  final VoidCallback onDone;

  @override
  State<FeelingNoteEditorPage> createState() => _FeelingNoteEditorPageState();
}

class _FeelingNoteEditorPageState extends State<FeelingNoteEditorPage> {
  late final TextEditingController _textCtrl;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final ctrl = ValenceScope.of(context);
      _textCtrl = TextEditingController(text: ctrl.feelings.draft.note);
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        return VlScrollArea(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + safeBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlTextarea(
                key: const ValueKey('feeling-note-editor-textarea'),
                controller: _textCtrl,
                label: fMsg.noteLabel,
                placeholder: fMsg.notePlaceholder,
                minLines: 8,
                maxLines: 18,
                onChanged: ctrl.feelings.draft.setNote,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_textCtrl.text.isNotEmpty) ...[
                    VlButton(
                      variant: VlButtonVariant.secondary,
                      shape: VlButtonShape.morph,
                      icon: 'trash',
                      onPressed: () {
                        _textCtrl.clear();
                        ctrl.feelings.draft.setNote('');
                        setState(() {});
                      },
                      child: Text(fMsg.clearBtn),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: VlButton(
                      key: const ValueKey('feeling-note-done-btn'),
                      variant: VlButtonVariant.primary,
                      shape: VlButtonShape.morph,
                      block: true,
                      icon: 'check',
                      onPressed: () {
                        ctrl.feelings.draft.setNote(_textCtrl.text);
                        widget.onDone();
                      },
                      child: Text(fMsg.doneBtn),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);
