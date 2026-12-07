import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

export '../../i18n/domains/library_safety_messages.dart'
    show JournalCategoryCopy;

JournalCategoryCopy journalCategoryCopyFor(
  VlLocale locale,
  JournalGroup group,
) => getTvpMessages(locale).librarySafety.categoryCopy(group);

Future<bool> confirmJournalGroupDisclaimer(
  BuildContext context,
  ValenceAppController ctrl,
  JournalGroup group,
) async {
  final ls = ctrl.messages.librarySafety;
  final copy = ls.categoryCopy(group);
  final acceptLabel = ls.understandContinueBtn;
  final cancelLabel = ls.cancelBtn;
  final result = await showVlDialog<bool>(
    context: context,
    title: copy.label,
    tone: group == JournalGroup.blackZone
        ? VlDialogTone.danger
        : VlDialogTone.primary,
    builder: (dialogContext) {
      final t = dialogContext.vl;
      final scale = dialogContext.vlScale;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              copy.subtitle,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontBase,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            for (final point in copy.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: VlIcon(
                        'warning',
                        size: 16,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        point,
                        style: TextStyle(
                          height: 1.55,
                          fontSize: scale.fontBase,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
    footerBuilder: (dialogContext) => Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        VlButton(
          variant: VlButtonVariant.neutral,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        VlButton(
          variant: group == JournalGroup.blackZone
              ? VlButtonVariant.danger
              : VlButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(acceptLabel),
        ),
      ],
    ),
  );
  if (result == true) ctrl.prefs.acceptJournalGroupDisclaimer(group);
  return result == true;
}

class JournalLibrarySettings extends StatefulWidget {
  const JournalLibrarySettings({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  State<JournalLibrarySettings> createState() => _JournalLibrarySettingsState();
}

class _JournalLibrarySettingsState extends State<JournalLibrarySettings> {
  Future<void> _toggle(JournalGroup group, bool value) async {
    final prefs = widget.ctrl.prefs;
    if (!value) {
      prefs.setJournalGroupEnabled(group, false);
      return;
    }
    final accepted =
        prefs.isJournalGroupAccepted(group) ||
        await confirmJournalGroupDisclaimer(context, widget.ctrl, group);
    if (!accepted) return;
    final loaded = await widget.ctrl.engine.ensureJournalGroupLoaded(group);
    if (!loaded) {
      if (mounted) {
        widget.ctrl.toast.show(
          widget.ctrl.messages.errors.unknownError,
          tone: VlToastTone.error,
        );
      }
      return;
    }
    prefs.setJournalGroupEnabled(group, true);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final prefs = ctrl.prefs;
    final t = context.vl;
    final scale = context.vlScale;
    final copyLocale = ctrl.locale.locale;
    final visibleGroups = <JournalGroup>[
      JournalGroup.common,
      JournalGroup.prescription,
      JournalGroup.chinaClass2,
      JournalGroup.chinaClass1,
      if (prefs.blackZoneUnlocked) JournalGroup.blackZone,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '分类按现行法规参考分组；日常使用形态与药品原料/单方制剂的管制可能不同，不构成法律或医疗建议。每个分类需要单独确认风险声明。',
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < visibleGroups.length; i++)
          _GroupRow(
            group: visibleGroups[i],
            copy: journalCategoryCopyFor(copyLocale, visibleGroups[i]),
            enabled: prefs.isJournalGroupEnabled(visibleGroups[i]),
            last: i == visibleGroups.length - 1,
            danger: visibleGroups[i] == JournalGroup.blackZone,
            onChanged: (value) => _toggle(visibleGroups[i], value),
            onDisclaimer: () =>
                confirmJournalGroupDisclaimer(context, ctrl, visibleGroups[i]),
          ),
      ],
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.group,
    required this.copy,
    required this.enabled,
    required this.onChanged,
    required this.onDisclaimer,
    this.danger = false,
    this.last = false,
  });

  final JournalGroup group;
  final JournalCategoryCopy copy;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final VoidCallback onDisclaimer;
  final bool danger;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.label,
                      style: TextStyle(
                        color: danger ? t.danger.text : t.textPrimary,
                        fontSize: scale.fontBase,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  VlSwitch(
                    value: enabled,
                    tone: danger ? VlTone.danger : VlTone.primary,
                    onChanged: onChanged,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                copy.subtitle,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontSm,
                  height: 1.4,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: VlButton(
                  size: VlButtonSize.md,
                  variant: VlButtonVariant.ghost,
                  icon: 'alert-circle',
                  onPressed: onDisclaimer,
                  child: Text(
                    ValenceScope.of(
                      context,
                    ).messages.onboardingInventory.viewDisclaimerBtn,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!last) Container(height: 1, color: t.dividerHairline),
      ],
    );
  }
}
