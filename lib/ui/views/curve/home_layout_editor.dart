import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_preferences_store.dart';

class HomeLayoutEditBar extends StatelessWidget {
  const HomeLayoutEditBar({
    super.key,
    required this.loc,
    required this.breakpointLabel,
    required this.hiddenCards,
    required this.cardTitle,
    required this.onAddCard,
    required this.onReset,
    required this.onDone,
  });

  final VlLocale loc;
  final String breakpointLabel;
  final List<HomeCardId> hiddenCards;
  final String Function(HomeCardId id) cardTitle;
  final ValueChanged<HomeCardId> onAddCard;
  final VoidCallback onReset;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    final dash = getTvpMessages(loc).dashboard;
    final title = dash.customizeLayoutTitle;
    final resetLabel = dash.resetDefaultLabel;
    final doneLabel = dash.doneLabel;
    final addLabel = dash.addCardsLabel;

    return Container(
      key: const ValueKey('home-layout-edit-bar'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          left: BorderSide(color: t.primary.base, width: 3),
          top: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VlIcon('layout', size: 14, color: t.primary.text),
                  const SizedBox(width: 7),
                  Text(
                    title,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: t.primary.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      breakpointLabel,
                      style: TextStyle(
                        color: t.primary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VlButton(
                    key: const ValueKey('home-layout-reset-btn'),
                    size: VlButtonSize.sm,
                    variant: VlButtonVariant.ghost,
                    icon: 'reset',
                    onPressed: onReset,
                    child: Text(resetLabel),
                  ),
                  const SizedBox(width: 6),
                  VlButton(
                    key: const ValueKey('home-layout-done-btn'),
                    size: VlButtonSize.sm,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'check',
                    onPressed: onDone,
                    child: Text(doneLabel),
                  ),
                ],
              ),
            ],
          ),
          if (hiddenCards.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(height: 1, thickness: 1, color: t.dividerHairline),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  addLabel,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final id in hiddenCards)
                  InkWell(
                    key: ValueKey('home-layout-add-${id.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onAddCard(id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: t.secondary.soft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VlIcon('plus', size: 11, color: t.secondary.text),
                          const SizedBox(width: 4),
                          Text(
                            cardTitle(id),
                            style: TextStyle(
                              color: t.secondary.text,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class EditableDashboardTile extends StatelessWidget {
  const EditableDashboardTile({
    super.key,
    required this.id,
    required this.title,
    this.subtitle,
    required this.editing,
    required this.isDesktopDrag,
    required this.isMultiCol,
    required this.canMovePrev,
    required this.canMoveNext,
    required this.canResize,
    required this.canHide,
    required this.spanLabel,
    required this.onMovePrev,
    required this.onMoveNext,
    required this.onCycleSpan,
    required this.onHide,
    required this.onDropReorder,
    required this.child,
  });

  final HomeCardId id;
  final String title;
  final String? subtitle;
  final bool editing;
  final bool isDesktopDrag;
  final bool isMultiCol;
  final bool canMovePrev;
  final bool canMoveNext;
  final bool canResize;
  final bool canHide;
  final String spanLabel;
  final VoidCallback onMovePrev;
  final VoidCallback onMoveNext;
  final VoidCallback onCycleSpan;
  final VoidCallback onHide;
  final ValueChanged<HomeCardId> onDropReorder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!editing) return child;
    final t = context.vl;
    final scale = context.vlScale;

    Widget buildHeader() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: t.primary.soft.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(color: t.primary.base.withValues(alpha: 0.28)),
        ),
      ),
      child: Row(
        children: [
          VlIcon('tiles', size: 13, color: t.primary.text),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              subtitle != null ? '$title · $subtitle' : title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.primary.text,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          VlIconButton(
            key: ValueKey('home-card-prev-${id.id}'),
            icon: isMultiCol ? 'arrow-left' : 'arrow-up',
            size: VlIconButtonSize.sm,
            tone: VlIconButtonTone.neutral,
            disabled: !canMovePrev,
            onPressed: onMovePrev,
          ),
          const SizedBox(width: 2),
          VlIconButton(
            key: ValueKey('home-card-next-${id.id}'),
            icon: isMultiCol ? 'arrow-right' : 'arrow-down',
            size: VlIconButtonSize.sm,
            tone: VlIconButtonTone.neutral,
            disabled: !canMoveNext,
            onPressed: onMoveNext,
          ),
          if (canResize) ...[
            const SizedBox(width: 4),
            InkWell(
              key: ValueKey('home-card-span-${id.id}'),
              borderRadius: BorderRadius.circular(10),
              onTap: onCycleSpan,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(
                    color: t.primary.base.withValues(alpha: 0.45),
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  spanLabel,
                  style: TextStyle(
                    color: t.primary.text,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
          if (canHide) ...[
            const SizedBox(width: 4),
            VlIconButton(
              key: ValueKey('home-card-hide-${id.id}'),
              icon: 'close',
              size: VlIconButtonSize.sm,
              tone: VlIconButtonTone.neutral,
              onPressed: onHide,
            ),
          ],
        ],
      ),
    );

    final dragFeedback = Material(
      color: Colors.transparent,
      child: Container(
        width: 220,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.94),
          border: Border.all(color: t.primary.base, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VlIcon('tiles', size: 14, color: t.primary.text),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return DragTarget<HomeCardId>(
      onWillAcceptWithDetails: (details) => details.data != id,
      onAcceptWithDetails: (details) => onDropReorder(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final framed = AnimatedContainer(
          duration: VlMotion.fast,
          curve: VlMotion.standard,
          decoration: BoxDecoration(
            border: Border.all(
              color: isHovered
                  ? t.primary.base
                  : t.primary.base.withValues(alpha: 0.42),
              width: isHovered ? 2.0 : 1.25,
            ),
            color: isHovered
                ? t.primary.soft.withValues(alpha: 0.22)
                : Colors.transparent,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              buildHeader(),
              IgnorePointer(
                ignoring: true,
                child: Opacity(opacity: 0.9, child: child),
              ),
            ],
          ),
        );

        if (isDesktopDrag) {
          return Draggable<HomeCardId>(
            data: id,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: dragFeedback,
            childWhenDragging: Opacity(opacity: 0.35, child: framed),
            child: framed,
          );
        }
        return LongPressDraggable<HomeCardId>(
          data: id,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: dragFeedback,
          childWhenDragging: Opacity(opacity: 0.35, child: framed),
          child: framed,
        );
      },
    );
  }
}

