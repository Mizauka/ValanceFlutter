import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../domain/feeling_models.dart';

/// Shared grouped tag selector used by both [FeelingComposer] and
/// [FeelingInspectorView].
///
/// Surfaces 4 quadrant-relevant tags (+ any already selected tags) when
/// collapsed, and expands cleanly via `VlCollapse` into three flat groups:
/// - Everyday context & triggers (`FeelingTagCatalog.contextTags`)
/// - Somatic & affective states (`FeelingTagCatalog.somaticTags`)
/// - Persisted user-defined custom tags (`AppPreferencesStore.customFeelingTags`)
///   plus a `+ Custom` quick-add dialog.
class FeelingTagPicker extends StatelessWidget {
  const FeelingTagPicker({
    super.key,
    required this.zone,
    required this.selectedTags,
    required this.showAll,
    required this.onToggleShowAll,
    required this.onToggleTag,
    required this.onEnsureTagSelected,
    this.onRemoveCustomTag,
    this.moreChipKey = 'feeling-tags-more-chip',
  });

  final VlQuadrantZone zone;
  final Set<String> selectedTags;
  final bool showAll;
  final VoidCallback onToggleShowAll;
  final ValueChanged<String> onToggleTag;
  final ValueChanged<String> onEnsureTagSelected;
  final ValueChanged<String>? onRemoveCustomTag;
  final String moreChipKey;

  Future<void> _openAddCustomTagDialog(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final fMsg = ctrl.messages.feelings;
    var draftText = '';
    final added = await showVlDialog<String>(
      context: context,
      title: fMsg.addCustomTagDialogTitle,
      maxWidth: 420,
      builder: (dlgCtx) => _CustomTagDialogInput(
        placeholder: fMsg.addCustomTagPlaceholder,
        onChanged: (v) => draftText = v,
        onSubmitted: (raw) {
          final trimmed = raw.trim();
          if (trimmed.isNotEmpty) Navigator.of(dlgCtx).pop(trimmed);
        },
      ),
      footerBuilder: (dlgCtx) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(ctrl.messages.disclaimer.generalCloseBtn),
          ),
          const SizedBox(width: 8),
          VlButton(
            key: const ValueKey('feeling-custom-tag-confirm-btn'),
            variant: VlButtonVariant.primary,
            onPressed: () {
              final trimmed = draftText.trim();
              if (trimmed.isNotEmpty) {
                Navigator.of(dlgCtx).pop(trimmed);
              }
            },
            child: Text(fMsg.addCustomTagConfirmBtn),
          ),
        ],
      ),
    );
    if (added == null || added.isEmpty) return;
    final persisted = ctrl.prefs.addCustomFeelingTag(added);
    if (persisted != null) {
      onEnsureTagSelected(persisted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final fMsg = ctrl.messages.feelings;
        final isMoodOnly = ctrl.prefs.isFeelingsOnlyMode;
        final contextualTags = FeelingTagCatalog.contextualTagsFor(
          zone,
          moodOnly: isMoodOnly,
        );
        final contextualSet = contextualTags.toSet();
        final primaryTags = showAll
            ? contextualTags
            : {
                ...contextualTags,
                ...selectedTags,
              }.toList(growable: false);

        final extraContextTags = [
          for (final id in FeelingTagCatalog.contextTags)
            if (!contextualSet.contains(id)) id,
        ];
        final extraSomaticTags = [
          for (final id in FeelingTagCatalog.somaticTags)
            if (!contextualSet.contains(id)) id,
        ];
        final customTags = [
          ...ctrl.prefs.customFeelingTags,
          for (final tag in selectedTags)
            if (!FeelingTagCatalog.isSomaticTag(tag) &&
                !FeelingTagCatalog.isContextTag(tag) &&
                !ctrl.prefs.customFeelingTags.contains(tag))
              tag,
        ];

        Widget buildTagChip(String tagId, {bool custom = false}) {
          final isSelected = selectedTags.contains(tagId);
          return VlTag(
            key: custom ? ValueKey('feeling-custom-tag-$tagId') : null,
            size: VlTagSize.sm,
            clickable: true,
            closable: custom && ctrl.prefs.customFeelingTags.contains(tagId),
            active: isSelected,
            tone: isSelected ? VlTone.primary : VlTone.neutral,
            onTap: () => onToggleTag(tagId),
            onClose: custom && ctrl.prefs.customFeelingTags.contains(tagId)
                ? () {
                    ctrl.prefs.removeCustomFeelingTag(tagId);
                    onRemoveCustomTag?.call(tagId);
                  }
                : null,
            child: Text(fMsg.tagLabel(tagId)),
          );
        }

        Widget buildGroup(String heading, List<Widget> chips) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              heading,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 6,
              runSpacing: 6,
              children: chips,
            ),
          ],
        );

        final contextGroup = buildGroup(
          fMsg.tagGroupContext,
          [for (final id in extraContextTags) buildTagChip(id)],
        );
        final somaticGroup = buildGroup(
          fMsg.tagGroupSomatic,
          [for (final id in extraSomaticTags) buildTagChip(id)],
        );
        final customGroup = buildGroup(
          fMsg.tagGroupCustom,
          [
            for (final tag in customTags) buildTagChip(tag, custom: true),
            VlTag(
              key: const ValueKey('feeling-add-custom-tag-chip'),
              size: VlTagSize.sm,
              clickable: true,
              tone: VlTone.secondary,
              onTap: () => _openAddCustomTagDialog(context, ctrl),
              child: Text('+ ${fMsg.addCustomTagBtn}'),
            ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tagId in primaryTags) buildTagChip(tagId),
                VlTag(
                  key: ValueKey(moreChipKey),
                  size: VlTagSize.sm,
                  clickable: true,
                  tone: VlTone.neutral,
                  onTap: onToggleShowAll,
                  child: Text(
                    showAll ? fMsg.collapseAdvice : '+ ${fMsg.moreTagsBtn}',
                  ),
                ),
              ],
            ),
            VlCollapse(
              open: showAll,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isMoodOnly) ...[
                        contextGroup,
                        const SizedBox(height: 10),
                        somaticGroup,
                      ] else ...[
                        somaticGroup,
                        const SizedBox(height: 10),
                        contextGroup,
                      ],
                      const SizedBox(height: 10),
                      customGroup,
                    ],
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

class _CustomTagDialogInput extends StatefulWidget {
  const _CustomTagDialogInput({
    required this.placeholder,
    required this.onChanged,
    required this.onSubmitted,
  });

  final String placeholder;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  State<_CustomTagDialogInput> createState() => _CustomTagDialogInputState();
}

class _CustomTagDialogInputState extends State<_CustomTagDialogInput> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VlInput(
    key: const ValueKey('feeling-custom-tag-input'),
    controller: _ctrl,
    autofocus: true,
    placeholder: widget.placeholder,
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
  );
}
