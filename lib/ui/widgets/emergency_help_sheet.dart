import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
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
    } catch (_) {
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

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: dangerColor.withValues(alpha: 0.09),
            border: const Border(
              left: BorderSide(color: dangerColor, width: 3),
            ),
          ),
          child: Text(
            eMsg.sheetBanner,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontSm,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final region in regions) ...[
          Container(
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border.all(color: t.dividerHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  color: t.bgActivity,
                  child: Row(
                    children: [
                      Container(width: 3, height: 12, color: t.primary.base),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          region.name,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < region.entries.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, thickness: 1, color: t.dividerHairline),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                region.entries[i].label,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontSm,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                region.entries[i].note,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () =>
                              _dialOrCopy(context, region.entries[i].number),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: region.entries[i].isEmergency
                                  ? dangerColor
                                  : t.primary.base,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const VlIcon(
                                  'phone',
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  region.entries[i].number,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: scale.fontXs,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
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
          const SizedBox(height: 10),
        ],
      ],
    );

    if (inSheet) {
      return VlScrollArea(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        child: body,
      );
    }
    return body;
  }
}
