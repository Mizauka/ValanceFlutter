import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
import '../../services/app_log.dart';
import '../../state/app_scope.dart';

export '../../i18n/domains/emergency_hotlines_i18n.dart'
    show HotlineEntry, HotlineRegion, buildLocalizedHotlineRegions;

class HighRiskMedicalPromptBar extends StatelessWidget {
  const HighRiskMedicalPromptBar({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final eMsg = ctrl.messages.emergency;
    const dangerColor = Color(0xFFDC2626);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showEmergencyHelpSheet(context),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 11,
          vertical: compact ? 7 : 9,
        ),
        color: dangerColor.withValues(alpha: 0.12),
        child: Row(
          children: [
            const VlIcon('phone', size: 14, color: dangerColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eMsg.promptTitle,
                    style: TextStyle(
                      color: dangerColor,
                      fontSize: compact ? scale.fontXs : scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    eMsg.promptSub,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const VlIcon('chevron-right', size: 13, color: dangerColor),
          ],
        ),
      ),
    );
  }
}

Future<void> showEmergencyHelpSheet(BuildContext context) async {
  final ctrl = ValenceScope.of(context);
  if (ModalRoute.of(context) is PopupRoute) {
    Navigator.of(context).pop();
  }
  ctrl.workbench.openEmergencyHotlines(ctrl.locale.locale);
}

class EmergencyHotlinesView extends StatelessWidget {
  const EmergencyHotlinesView({super.key, this.inSheet = false});

  final bool inSheet;

  Future<void> _dialOrCopy(BuildContext context, String rawNumber) async {
    final ctrl = ValenceScope.of(context);
    final eMsg = ctrl.messages.emergency;
    final cleaned = rawNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: cleaned);
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      appLog('EmergencyHotlinesView._dialOrCopy failed: $e');
      launched = false;
    }
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: rawNumber));
      ctrl.toast.show(eMsg.copiedToast(rawNumber), tone: VlToastTone.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final eMsg = ctrl.messages.emergency;
    final regions = buildLocalizedHotlineRegions(ctrl.locale.locale);
    const dangerColor = Color(0xFFDC2626);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VlCalloutBanner(
          accentColor: dangerColor,
          backgroundAlpha: 0.09,
          icon: 'warning',
          title: eMsg.promptTitle,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 0, 11, 10),
              child: Text(
                eMsg.sheetBanner,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (var rIdx = 0; rIdx < regions.length; rIdx++) ...[
          if (rIdx > 0) const SizedBox(height: 14),
          ColoredBox(
            color: t.bgSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  color: t.bgActivity,
                  child: Row(
                    children: [
                      Container(width: 3, height: 12, color: t.primary.base),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          regions[rIdx].name,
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
                for (var i = 0; i < regions[rIdx].entries.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, thickness: 1, color: t.dividerHairline),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                regions[rIdx].entries[i].label,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontSm,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                regions[rIdx].entries[i].note,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        VlButton(
                          variant: regions[rIdx].entries[i].isEmergency
                              ? VlButtonVariant.danger
                              : VlButtonVariant.primary,
                          active: regions[rIdx].entries[i].isEmergency,
                          shape: VlButtonShape.pill,
                          size: VlButtonSize.md,
                          icon: 'phone',
                          onPressed: () =>
                              _dialOrCopy(context, regions[rIdx].entries[i].number),
                          child: Text(
                            regions[rIdx].entries[i].number,
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
