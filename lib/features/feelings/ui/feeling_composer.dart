import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../domain/feeling_models.dart';

enum _CanvasActionKind { point, stroke }

/// Unified half-sheet / full-screen Affect Circumplex feeling composer.
///
/// Designed to stay mounted across [VlDockDetent.half] <-> [VlDockDetent.full]
/// transitions so tapped points, freehand strokes, tags, and notes are
/// preserved losslessly while seamlessly unfolding advanced controls in full
/// screen mode.
class FeelingComposer extends StatefulWidget {
  const FeelingComposer({
    super.key,
    this.expanded = false,
    this.onToggleExpanded,
    this.onSaved,
    this.inDockSheet = false,
  });

  /// When `false`, renders the thumb-friendly half-sheet quick logger
  /// (compact quadrant canvas + quick tags + save).
  /// When `true`, expands the canvas and unfolds fine-tuning sliders, full
  /// somatic tag palette, timestamp adjustment, and freeform context note.
  final bool expanded;

  /// Optional callback invoked when tapping the corner expand/collapse button.
  final VoidCallback? onToggleExpanded;

  /// Optional callback invoked after a feeling entry is persisted.
  final ValueChanged<FeelingEntry>? onSaved;

  final bool inDockSheet;

  @override
  State<FeelingComposer> createState() => _FeelingComposerState();
}

class _FeelingComposerState extends State<FeelingComposer> {
  final List<VlQuadrantPoint> _points = [];
  final List<VlQuadrantStroke> _strokes = [];
  final List<_CanvasActionKind> _history = [];
  final Set<String> _selectedTags = {};
  final TextEditingController _noteCtrl = TextEditingController();

  VlQuadrantPoint? _overrideCentroid;
  double? _overrideSpread;
  int _offsetMinutes = 0; // 0 = now, negative = backdated (e.g. -30, -60)
  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  VlQuadrantMetrics get _computed =>
      computeVlQuadrantMetrics(points: _points, strokes: _strokes);

  bool get _hasSelection => _computed.isNotEmpty || _overrideCentroid != null;

  double get _effectiveValence =>
      _overrideCentroid != null ? _overrideCentroid!.x : _computed.valence;

  double get _effectiveArousal =>
      _overrideCentroid != null ? _overrideCentroid!.y : _computed.arousal;

  double get _effectiveSpread =>
      (_overrideSpread ?? _computed.spread).clamp(0.0, 1.0);

  double get _targetTimeH =>
      (DateTime.now().millisecondsSinceEpoch + _offsetMinutes * 60000) /
      3600000.0;

  void _addPoint(VlQuadrantPoint pt) {
    setState(() {
      _points.add(pt);
      _history.add(_CanvasActionKind.point);
      _overrideCentroid = null;
      _overrideSpread = null;
    });
  }

  void _addStroke(VlQuadrantStroke stroke) {
    setState(() {
      _strokes.add(stroke);
      _history.add(_CanvasActionKind.stroke);
      _overrideCentroid = null;
      _overrideSpread = null;
    });
  }

  void _undo() {
    if (_history.isEmpty) {
      if (_overrideCentroid != null || _overrideSpread != null) {
        setState(() {
          _overrideCentroid = null;
          _overrideSpread = null;
        });
      }
      return;
    }
    setState(() {
      final last = _history.removeLast();
      if (last == _CanvasActionKind.point && _points.isNotEmpty) {
        _points.removeLast();
      } else if (last == _CanvasActionKind.stroke && _strokes.isNotEmpty) {
        _strokes.removeLast();
      }
      _overrideCentroid = null;
      _overrideSpread = null;
    });
  }

  void _clearCanvas() {
    setState(() {
      _points.clear();
      _strokes.clear();
      _history.clear();
      _overrideCentroid = null;
      _overrideSpread = null;
    });
  }

  void _resetAll() {
    setState(() {
      _points.clear();
      _strokes.clear();
      _history.clear();
      _selectedTags.clear();
      _noteCtrl.clear();
      _overrideCentroid = null;
      _overrideSpread = null;
      _offsetMinutes = 0;
    });
  }

  Future<void> _save(ValenceAppController ctrl) async {
    final fMsg = ctrl.messages.feelings;
    if (!_hasSelection) {
      ctrl.toast.show(fMsg.emptyCanvasToast, tone: VlToastTone.warning);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final entry = await ctrl.feelings.addFeeling(
        timeH: _targetTimeH,
        valence: _effectiveValence,
        arousal: _effectiveArousal,
        spread: _effectiveSpread,
        points: List.of(_points),
        strokes: List.of(_strokes),
        tags: _selectedTags.toList(growable: false),
        note: _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      _resetAll();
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
      listenable: Listenable.merge([ctrl.locale, ctrl.engine]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        final liveSnap = ctrl.engine.snapshotAt(_targetTimeH);
        final activeSubs = FrozenPkSnapshot.fromLive(
          liveSnap,
        ).substances.where((s) => s.isActive).toList();
        final zone = classifyVlQuadrantZone(
          _effectiveValence,
          _effectiveArousal,
        );
        final accent = vlQuadrantColor(_effectiveValence, _effectiveArousal, t);
        final canvasHeight = widget.expanded ? 280.0 : 204.0;
        final tagIds = widget.expanded
            ? FeelingTagCatalog.allTags
            : FeelingTagCatalog.quickTags;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top readout & canvas toolbar
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _hasSelection ? accent : t.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _hasSelection
                        ? '${fMsg.zoneLabel(zone)}  ·  '
                              '${fMsg.valenceLabel} ${_signed(_effectiveValence)}  '
                              '${fMsg.arousalLabel} ${_signed(_effectiveArousal)}  '
                              '${fMsg.spreadLabel} ${(_effectiveSpread * 100).round()}%'
                        : fMsg.quickLogTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _hasSelection ? t.textPrimary : t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_hasSelection) ...[
                  VlIconButton(
                    icon: 'reset',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.undoBtn,
                    onPressed: _undo,
                  ),
                  const SizedBox(width: 2),
                  VlIconButton(
                    icon: 'trash',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.clearBtn,
                    onPressed: _clearCanvas,
                  ),
                ],
                if (widget.onToggleExpanded != null) ...[
                  const SizedBox(width: 2),
                  VlIconButton(
                    key: const ValueKey('feeling-canvas-expand-btn'),
                    icon: widget.expanded ? 'collapse' : 'expand',
                    size: VlIconButtonSize.sm,
                    tooltip: widget.expanded
                        ? fMsg.collapseHalfTooltip
                        : fMsg.expandFullTooltip,
                    onPressed: widget.onToggleExpanded,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),

            // Seamless morphing 2D Affect Circumplex Canvas
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: canvasHeight,
              child: VlQuadrantCanvas(
                key: const ValueKey('feeling-quadrant-canvas'),
                points: _points,
                strokes: _strokes,
                overrideCentroid: _overrideCentroid,
                overrideSpread: _overrideSpread,
                labels: VlQuadrantLabels(
                  topRight: fMsg.quadTopRight,
                  bottomRight: fMsg.quadBottomRight,
                  topLeft: fMsg.quadTopLeft,
                  bottomLeft: fMsg.quadBottomLeft,
                  emptyHint: fMsg.canvasEmptyHint,
                ),
                onPointAdded: _addPoint,
                onStrokeAdded: _addStroke,
              ),
            ),
            const SizedBox(height: 8),

            // Compact live PK/PD context pill strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: t.bgActivity,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.dividerHairline),
              ),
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
            const SizedBox(height: 10),

            // Quick (or full) somatic/mood tag chips
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tagId in tagIds)
                  VlTag(
                    size: VlTagSize.sm,
                    clickable: true,
                    active: _selectedTags.contains(tagId),
                    tone: _selectedTags.contains(tagId)
                        ? VlTone.primary
                        : VlTone.neutral,
                    onTap: () => setState(() {
                      if (_selectedTags.contains(tagId)) {
                        _selectedTags.remove(tagId);
                      } else {
                        _selectedTags.add(tagId);
                      }
                    }),
                    child: Text(fMsg.tagLabel(tagId)),
                  ),
              ],
            ),

            // Full-screen unfolded controls (sliders + timestamp + note)
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: widget.expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            fMsg.fineTuneHeading,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          VlSlider(
                            label: fMsg.valenceLabel,
                            value: (_effectiveValence * 100).roundToDouble(),
                            min: -100,
                            max: 100,
                            step: 5,
                            unit: '%',
                            tone: _effectiveValence >= 0
                                ? VlTone.success
                                : VlTone.danger,
                            onChanged: (v) => setState(() {
                              _overrideCentroid = VlQuadrantPoint(
                                v / 100.0,
                                _effectiveArousal,
                              );
                            }),
                          ),
                          const SizedBox(height: 4),
                          VlSlider(
                            label: fMsg.arousalLabel,
                            value: (_effectiveArousal * 100).roundToDouble(),
                            min: -100,
                            max: 100,
                            step: 5,
                            unit: '%',
                            tone: VlTone.primary,
                            onChanged: (v) => setState(() {
                              _overrideCentroid = VlQuadrantPoint(
                                _effectiveValence,
                                v / 100.0,
                              );
                            }),
                          ),
                          const SizedBox(height: 4),
                          VlSlider(
                            label: fMsg.spreadLabel,
                            value: (_effectiveSpread * 100).roundToDouble(),
                            min: 0,
                            max: 100,
                            step: 5,
                            unit: '%',
                            tone: VlTone.warning,
                            onChanged: (v) => setState(() {
                              _overrideCentroid ??= VlQuadrantPoint(
                                _effectiveValence,
                                _effectiveArousal,
                              );
                              _overrideSpread = v / 100.0;
                            }),
                          ),
                          const SizedBox(height: 12),

                          // Quick backdate time chips (responsive Wrap avoids overflow on narrow phones/sidebars)
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  VlIcon('clock', size: 13, color: t.textMuted),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${fMsg.timeLabel}: ${_formatClock(_targetTimeH)}',
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  for (final offset in const [-120, -30, 0])
                                    VlTag(
                                      size: VlTagSize.sm,
                                      clickable: true,
                                      active: _offsetMinutes == offset,
                                      onTap: () => setState(
                                        () => _offsetMinutes = offset,
                                      ),
                                      child: Text(
                                        offset == 0
                                            ? 'Now'
                                            : (offset % 60 == 0
                                                  ? '${offset ~/ 60}h'
                                                  : '${offset}m'),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          VlTextarea(
                            key: const ValueKey('feeling-note-textarea'),
                            controller: _noteCtrl,
                            label: fMsg.noteLabel,
                            placeholder: fMsg.notePlaceholder,
                            minLines: 2,
                            maxLines: 5,
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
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

String _formatClock(double timeH) {
  final dt = DateTime.fromMillisecondsSinceEpoch((timeH * 3600000.0).round());
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.month}/${dt.day} $hh:$mm';
}
