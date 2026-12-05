import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/date_time_utils.dart';
import '../../../state/substance_colors_store.dart';
import '../../../ui/widgets/flat_ui.dart';
import '../domain/feeling_correlator.dart';
import '../domain/feeling_models.dart';

enum _InspectorCanvasAction { point, stroke }

/// Full inspector & editor for an existing [FeelingEntry], accessible from the
/// timeline inspect action on both mobile (`VlPushPage`) and desktop (workspace
/// tab).
///
/// Lets the user inspect & edit the 4-quadrant marks/coordinates, review active
/// pharmacology at the recorded timestamp, view & supplement somatic tags and
/// freeform notes, adjust timestamp, or delete with two-step confirmation.
class FeelingInspectorView extends StatefulWidget {
  const FeelingInspectorView({
    super.key,
    required this.feelingId,
    this.inSheet = false,
    this.onClose,
  });

  final String feelingId;
  final bool inSheet;
  final VoidCallback? onClose;

  @override
  State<FeelingInspectorView> createState() => _FeelingInspectorViewState();
}

class _FeelingInspectorViewState extends State<FeelingInspectorView> {
  String? _syncedId;
  final List<VlQuadrantPoint> _points = [];
  final List<VlQuadrantStroke> _strokes = [];
  final List<_InspectorCanvasAction> _history = [];
  final Set<String> _selectedTags = {};
  final TextEditingController _noteCtrl = TextEditingController();

  VlQuadrantPoint? _overrideCentroid;
  double? _overrideSpread;
  DateTime _dateTime = DateTime.now();
  bool _showAllTags = false;
  bool _confirmDelete = false;
  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _syncFromEntry(FeelingEntry entry) {
    _syncedId = entry.id;
    _points
      ..clear()
      ..addAll(entry.points);
    _strokes
      ..clear()
      ..addAll(entry.strokes);
    _history
      ..clear()
      ..addAll(List.filled(_points.length, _InspectorCanvasAction.point))
      ..addAll(List.filled(_strokes.length, _InspectorCanvasAction.stroke));
    _selectedTags
      ..clear()
      ..addAll(entry.tags);
    _noteCtrl.text = entry.note;
    _dateTime = entry.timestamp;
    _showAllTags = false;
    _confirmDelete = false;

    final raw = computeVlQuadrantMetrics(points: _points, strokes: _strokes);
    if (!raw.isNotEmpty ||
        (raw.valence - entry.valence).abs() > 0.01 ||
        (raw.arousal - entry.arousal).abs() > 0.01) {
      _overrideCentroid = VlQuadrantPoint(entry.valence, entry.arousal);
    } else {
      _overrideCentroid = null;
    }
    if (!raw.isNotEmpty || (raw.spread - entry.spread).abs() > 0.01) {
      _overrideSpread = entry.spread;
    } else {
      _overrideSpread = null;
    }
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

  void _addPoint(VlQuadrantPoint pt) {
    setState(() {
      _points.add(pt);
      _history.add(_InspectorCanvasAction.point);
      _overrideCentroid = null;
      _overrideSpread = null;
      _confirmDelete = false;
    });
  }

  void _addStroke(VlQuadrantStroke stroke) {
    setState(() {
      _strokes.add(stroke);
      _history.add(_InspectorCanvasAction.stroke);
      _overrideCentroid = null;
      _overrideSpread = null;
      _confirmDelete = false;
    });
  }

  void _undoCanvas() {
    setState(() {
      _confirmDelete = false;
      if (_history.isEmpty) {
        _overrideCentroid = null;
        _overrideSpread = null;
        return;
      }
      final last = _history.removeLast();
      if (last == _InspectorCanvasAction.point && _points.isNotEmpty) {
        _points.removeLast();
      } else if (last == _InspectorCanvasAction.stroke && _strokes.isNotEmpty) {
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
      _confirmDelete = false;
    });
  }

  void _setValence(double v) {
    setState(() {
      _overrideCentroid = VlQuadrantPoint(
        v.clamp(-1.0, 1.0),
        _effectiveArousal,
      );
      _confirmDelete = false;
    });
  }

  void _setArousal(double a) {
    setState(() {
      _overrideCentroid = VlQuadrantPoint(
        _effectiveValence,
        a.clamp(-1.0, 1.0),
      );
      _confirmDelete = false;
    });
  }

  void _setSpread(double s) {
    setState(() {
      _overrideCentroid ??= VlQuadrantPoint(
        _effectiveValence,
        _effectiveArousal,
      );
      _overrideSpread = s.clamp(0.0, 1.0);
      _confirmDelete = false;
    });
  }

  void _toggleTag(String tagId) {
    setState(() {
      if (!_selectedTags.remove(tagId)) {
        _selectedTags.add(tagId);
      }
      _confirmDelete = false;
    });
  }

  void _finishClose(ValenceAppController ctrl) {
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    if (widget.inSheet) {
      ctrl.workbench.closeMobileSheet();
    } else {
      ctrl.workbench.closeTab('feeling:${widget.feelingId}');
    }
  }

  Future<void> _save(ValenceAppController ctrl, FeelingEntry entry) async {
    final fMsg = ctrl.messages.feelings;
    if (!_hasSelection) {
      ctrl.toast.show(fMsg.emptyCanvasToast, tone: VlToastTone.warning);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = entry.copyWith(
        timeH: dateTimeToEpochHours(_dateTime),
        valence: _effectiveValence,
        arousal: _effectiveArousal,
        spread: _effectiveSpread,
        points: List.unmodifiable(_points),
        strokes: List.unmodifiable(_strokes),
        tags: List.unmodifiable(_selectedTags),
        note: _noteCtrl.text.trim(),
      );
      await ctrl.feelings.updateFeeling(updated);
      if (!mounted) return;
      ctrl.toast.show(fMsg.updatedToast, tone: VlToastTone.success);
      _finishClose(ctrl);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(ValenceAppController ctrl, FeelingEntry entry) async {
    if (!_confirmDelete) {
      setState(() => _confirmDelete = true);
      return;
    }
    await ctrl.feelings.deleteFeeling(entry.id);
    if (!mounted) return;
    ctrl.toast.show(ctrl.messages.feelings.deletedToast, tone: VlToastTone.info);
    _finishClose(ctrl);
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
        ctrl.colors,
        ctrl.locale,
      ]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final loc = ctrl.locale.locale;
        final entry = ctrl.feelings.getById(widget.feelingId);
        if (entry == null) {
          return const SizedBox.shrink();
        }
        if (_syncedId != entry.id) {
          _syncFromEntry(entry);
        }

        final zone = classifyVlQuadrantZone(
          _effectiveValence,
          _effectiveArousal,
        );
        final accent = vlQuadrantColor(
          _effectiveValence,
          _effectiveArousal,
          t,
        );

        final targetTimeH = dateTimeToEpochHours(_dateTime);
        final liveSnap = ctrl.feelings.liveSnapshotAt(targetTimeH);
        final liveSubstances = FrozenPkSnapshot.fromLive(liveSnap)
            .substances
            .where((s) => s.isActive)
            .toList(growable: false);
        final hasLiveSignal =
            liveSubstances.isNotEmpty ||
            liveSnap.recentDosesWithin24h.isNotEmpty;
        final usedLive =
            ctrl.engine.doses.isNotEmpty &&
            (hasLiveSignal || entry.frozenSnapshot == null);
        final activeSubstances = usedLive
            ? liveSubstances
            : (entry.frozenSnapshot?.substances
                      .where((s) => s.isActive)
                      .toList(growable: false) ??
                  const <FrozenSubstanceState>[]);

        final contextualTags = FeelingTagCatalog.contextualTagsFor(zone);
        final contextualSet = contextualTags.toSet();
        final primaryTags = _showAllTags
            ? contextualTags
            : {
                ..._selectedTags,
                ...contextualTags,
              }.toList(growable: false);
        final extraTags = [
          for (final id in FeelingTagCatalog.allTags)
            if (!contextualSet.contains(id)) id,
        ];

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: fMsg.inspectFeelingTitle),
              const SizedBox(height: 12),
            ],

            // Quadrant state summary + quick canvas reset controls
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  color: _hasSelection ? accent : t.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _hasSelection
                        ? '${fMsg.zoneLabel(zone)}  ·  '
                              'V ${_signed(_effectiveValence)}  '
                              'A ${_signed(_effectiveArousal)}  ·  '
                              '${(_effectiveSpread * 100).round()}%'
                        : fMsg.quickLogTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _hasSelection ? t.textPrimary : t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (_hasSelection) ...[
                  const SizedBox(width: 8),
                  VlIconButton(
                    key: const ValueKey('feeling-inspector-undo-btn'),
                    icon: 'undo',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.undoBtn,
                    onPressed: _undoCanvas,
                  ),
                  const SizedBox(width: 6),
                  VlIconButton(
                    key: const ValueKey('feeling-inspector-clear-btn'),
                    icon: 'trash',
                    size: VlIconButtonSize.sm,
                    tooltip: fMsg.clearBtn,
                    onPressed: _clearCanvas,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),

            // Interactive 1:1 4-quadrant Affect Circumplex canvas
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: VlQuadrantCanvas(
                    key: const ValueKey('feeling-inspector-canvas'),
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
              ),
            ),
            const SizedBox(height: 12),

            // Recorded pharmacology context at this timestamp
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.bgActivity,
                border: Border(left: BorderSide(color: accent, width: 3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fMsg.activeContextPrefix.trim(),
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: scale.fontXs,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      VlTag(
                        size: VlTagSize.sm,
                        tone: usedLive ? VlTone.secondary : VlTone.neutral,
                        child: Text(
                          usedLive
                              ? fMsg.liveSyncedBadge
                              : fMsg.frozenSnapshotBadge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (activeSubstances.isEmpty)
                    Text(
                      fMsg.noActiveSubstanceLabel,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontSm,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final sub in activeSubstances)
                          _SubstanceContextChip(
                            sub: sub,
                            ctrl: ctrl,
                            loc: loc,
                            fMsg: fMsg,
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Coordinate fine-tuning sliders
            FlatSectionHeader(title: fMsg.fineTuneHeading),
            const SizedBox(height: 8),
            VlSlider(
              label: fMsg.valenceLabel,
              value: (_effectiveValence * 100).roundToDouble(),
              min: -100,
              max: 100,
              step: 5,
              unit: '%',
              tone: _effectiveValence >= 0 ? VlTone.success : VlTone.danger,
              onChanged: (v) => _setValence(v / 100.0),
            ),
            const SizedBox(height: 6),
            VlSlider(
              label: fMsg.arousalLabel,
              value: (_effectiveArousal * 100).roundToDouble(),
              min: -100,
              max: 100,
              step: 5,
              unit: '%',
              tone: VlTone.primary,
              onChanged: (v) => _setArousal(v / 100.0),
            ),
            const SizedBox(height: 6),
            VlSlider(
              label: fMsg.spreadLabel,
              value: (_effectiveSpread * 100).roundToDouble(),
              min: 0,
              max: 100,
              step: 5,
              unit: '%',
              tone: VlTone.warning,
              onChanged: (v) => _setSpread(v / 100.0),
            ),
            const SizedBox(height: 14),

            // Somatic & state tags
            FlatSectionHeader(title: fMsg.tagsHeading),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tagId in primaryTags)
                  VlTag(
                    size: VlTagSize.sm,
                    clickable: true,
                    active: _selectedTags.contains(tagId),
                    tone: _selectedTags.contains(tagId)
                        ? VlTone.primary
                        : VlTone.neutral,
                    onTap: () => _toggleTag(tagId),
                    child: Text(fMsg.tagLabel(tagId)),
                  ),
                VlTag(
                  key: const ValueKey('feeling-inspector-more-tags'),
                  size: VlTagSize.sm,
                  clickable: true,
                  tone: VlTone.neutral,
                  onTap: () => setState(() => _showAllTags = !_showAllTags),
                  child: Text(
                    _showAllTags ? fMsg.collapseAdvice : '+ ${fMsg.moreTagsBtn}',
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
                          active: _selectedTags.contains(tagId),
                          tone: _selectedTags.contains(tagId)
                              ? VlTone.primary
                              : VlTone.neutral,
                          onTap: () => _toggleTag(tagId),
                          child: Text(fMsg.tagLabel(tagId)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Timestamp picker
            VlDateTimePicker(
              key: const ValueKey('feeling-inspector-datetime'),
              label: fMsg.timeLabel,
              value: _dateTime,
              onChanged: (dt) => setState(() {
                _dateTime = dt;
                _confirmDelete = false;
              }),
            ),
            const SizedBox(height: 12),

            // View & edit freeform note
            VlTextarea(
              key: const ValueKey('feeling-inspector-note'),
              controller: _noteCtrl,
              label: fMsg.noteLabel,
              placeholder: fMsg.emptyNoteHint,
              minLines: 4,
              maxLines: 12,
              onChanged: (_) {
                if (_confirmDelete) setState(() => _confirmDelete = false);
              },
            ),
            const SizedBox(height: 16),

            // Bottom action row: Delete (two-step) + Save/Update
            Row(
              children: [
                Expanded(
                  flex: 10,
                  child: VlButton(
                    key: const ValueKey('feeling-inspector-delete-btn'),
                    variant: VlButtonVariant.danger,
                    shape: VlButtonShape.morph,
                    icon: 'trash',
                    onPressed: () => _delete(ctrl, entry),
                    child: Text(
                      _confirmDelete ? fMsg.confirmDeleteBtn : fMsg.deleteBtn,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 14,
                  child: VlButton(
                    key: const ValueKey('feeling-inspector-save-btn'),
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.morph,
                    icon: 'check',
                    loading: _saving,
                    onPressed: () => _save(ctrl, entry),
                    child: Text(fMsg.updateBtn),
                  ),
                ),
              ],
            ),
          ],
        );

        if (widget.inSheet) return content;

        return VlScrollArea(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: content,
            ),
          ),
        );
      },
    );
  }
}

class _SubstanceContextChip extends StatelessWidget {
  const _SubstanceContextChip({
    required this.sub,
    required this.ctrl,
    required this.loc,
    required this.fMsg,
  });

  final FrozenSubstanceState sub;
  final ValenceAppController ctrl;
  final VlLocale loc;
  final FeelingsMessages fMsg;

  FeelingPhaseKind? _phaseKind() {
    if (sub.pdMode == PdMode.occupancy &&
        sub.phase != null &&
        sub.phase != EffectPhase.over &&
        sub.phase != EffectPhase.upcoming) {
      return FeelingPhaseKind.steadyState;
    }
    return switch (sub.phase) {
      EffectPhase.onset || EffectPhase.comeup => FeelingPhaseKind.onset,
      EffectPhase.peak => FeelingPhaseKind.peak,
      EffectPhase.offset || EffectPhase.after => FeelingPhaseKind.comedown,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final rec = ctrl.engine.getDrug(sub.drugId);
    final name = rec != null
        ? getDrugPrimaryName(rec, loc)
        : resolveDisplayDrugName(
            sub.drugId,
            sub.drugName,
            ctrl.engine.allDrugs,
            loc,
          );
    final colorKey = resolveSubstanceColorKey(
      groupId: rec?.groupId ?? sub.groupId,
      drugId: sub.drugId,
      name: sub.drugName,
    );
    final dotColor = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final phase = _phaseKind();
    final parts = <String>[
      name,
      if (phase != null) fMsg.phaseLabel(phase),
      if (sub.concentration > 1e-4 && sub.unit.isNotEmpty)
        '${sub.concentration >= 10 ? sub.concentration.toStringAsFixed(1) : sub.concentration.toStringAsFixed(2)} ${sub.unit}',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: t.bgBase,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              parts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);
