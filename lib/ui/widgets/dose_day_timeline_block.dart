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

/// Domain adapter rendering a single day's medication records through the
/// standardized [VlDayTimelineGroup] component from `valance_ui`.
class DoseDayTimelineBlock extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return VlDayTimelineGroup<DisplayDose>(
      dateLabel: dateLabel,
      onTapGroup: onOpenDayDetail,
      onEntryAction: onEditDose,
      entryActionIcon: 'edit',
      entryActionTooltip: editTooltip,
      isFirstGroup: isFirstGroup,
      isLastGroup: isLastGroup,
      active: active,
      surfaceColor: surfaceColor,
      entries: [
        for (final e in entries)
          VlDayTimelineEntry<DisplayDose>(
            item: e.dose,
            timeText: e.timeText,
            dotColor: e.dotColor,
            title: e.title,
            subtitle: e.subtitle,
            isActive: e.isEditing,
          ),
      ],
    );
  }
}
