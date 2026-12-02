import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../state/engine_store.dart';

class DoseDayTimelineEntry {
  const DoseDayTimelineEntry({
    required this.dose,
    required this.timeText,
    required this.dotColor,
    required this.title,
    required this.subtitle,
    this.isEditing = false,
  });

  final DisplayDose dose;
  final String timeText;
  final Color dotColor;
  final String title;
  final String subtitle;
  final bool isEditing;
}

/// Borderless interactive single-day timeline block containing a date header
/// and all dose entries recorded on that day, keeping the vertical timeline
/// rail unbroken across adjacent days.
///
/// Clicking anywhere on the block opens that day's detail view; only clicking
/// an entry's standard-size edit button opens the dose editor.
class DoseDayTimelineBlock extends StatefulWidget {
  const DoseDayTimelineBlock({
    super.key,
    required this.dateLabel,
    required this.entries,
    required this.onOpenDayDetail,
    required this.onEditDose,
    this.isFirstGroup = true,
    this.isLastGroup = true,
    this.active = false,
    this.surfaceColor,
    this.editTooltip,
  });

  final String dateLabel;
  final List<DoseDayTimelineEntry> entries;
  final VoidCallback onOpenDayDetail;
  final ValueChanged<DisplayDose> onEditDose;
  final bool isFirstGroup;
  final bool isLastGroup;
  final bool active;
  final Color? surfaceColor;
  final String? editTooltip;

  @override
  State<DoseDayTimelineBlock> createState() => _DoseDayTimelineBlockState();
}

class _DoseDayTimelineBlockState extends State<DoseDayTimelineBlock> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final baseBg = widget.surfaceColor ?? t.bgHover.withValues(alpha: 0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) {
        if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: AnimatedContainer(
        duration: VlMotion.fast,
        curve: VlMotion.standard,
        clipBehavior: Clip.antiAlias,
        color: widget.active
            ? t.primary.soft.withValues(alpha: 0.42)
            : _hover
            ? t.bgHover.withValues(alpha: 0.46)
            : baseBg,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            splashFactory: InkRipple.splashFactory,
            splashColor: t.primary.base.withValues(alpha: 0.14),
            highlightColor: t.primary.base.withValues(alpha: 0.06),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onTap: widget.onOpenDayDetail,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 16,
                          child: Column(
                            children: [
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: widget.isFirstGroup
                                      ? Colors.transparent
                                      : t.dividerStrong,
                                ),
                              ),
                              Container(
                                width: 8,
                                height: 8,
                                color: t.primary.base,
                              ),
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color:
                                      (widget.entries.isEmpty &&
                                          widget.isLastGroup)
                                      ? Colors.transparent
                                      : t.dividerStrong,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: widget.isFirstGroup ? 6 : 12,
                              bottom: 4,
                              right: 4,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.dateLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.fontSm,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                Text(
                                  '${widget.entries.length}',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                VlIcon(
                                  'chevron-right',
                                  size: 12,
                                  color: _hover || widget.active
                                      ? t.primary.text
                                      : t.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < widget.entries.length; i++)
                    _buildEntryRow(
                      context: context,
                      entry: widget.entries[i],
                      isLastEntry: i == widget.entries.length - 1,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryRow({
    required BuildContext context,
    required DoseDayTimelineEntry entry,
    required bool isLastEntry,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final terminateRail = isLastEntry && widget.isLastGroup;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                Expanded(child: Container(width: 2, color: t.dividerStrong)),
                Container(
                  width: entry.isEditing ? 10 : 8,
                  height: entry.isEditing ? 10 : 8,
                  decoration: BoxDecoration(
                    color: entry.dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: terminateRail ? Colors.transparent : t.dividerStrong,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              color: entry.isEditing
                  ? t.primary.soft
                  : t.primary.soft.withValues(alpha: 0),
              padding: EdgeInsets.only(
                top: 6,
                bottom: isLastEntry ? 8 : 6,
                right: 2,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: scale.isPhone ? 56 : 48,
                    child: Text(
                      entry.timeText,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: t.secondary.text,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontMd,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (entry.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            entry.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  VlIconButton(
                    size: VlIconButtonSize.md,
                    icon: 'edit',
                    tone: entry.isEditing
                        ? VlIconButtonTone.primary
                        : VlIconButtonTone.neutral,
                    morphOnHover: true,
                    tooltip: widget.editTooltip,
                    onPressed: () => widget.onEditDose(entry.dose),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
