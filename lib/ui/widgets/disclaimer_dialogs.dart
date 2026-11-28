import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../state/app_scope.dart';
import 'emergency_help_sheet.dart';

Future<bool> showGeneralDisclaimerDialog(
  BuildContext context,
  ValenceAppController ctrl, {
  required bool requireAcceptance,
}) async {
  final res = await showVlDialog<bool>(
    context: context,
    title: ctrl.messages.disclaimer.generalTitle,
    description: ctrl.messages.disclaimer.generalSubtitle,
    tone: VlDialogTone.primary,
    maxWidth: 500,
    closeOnBackdrop: !requireAcceptance,
    showCloseButton: !requireAcceptance,
    builder: (dlgCtx) {
      final t = dlgCtx.vl;
      final scale = dlgCtx.vlScale;
      final dMsg = ctrl.messages.disclaimer;

      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < dMsg.generalPoints.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border(
                    left: BorderSide(color: t.primary.base, width: 3),
                  ),
                ),
                child: Text(
                  dMsg.generalPoints[i],
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontSm,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
    footerBuilder: (dlgCtx) {
      final dMsg = ctrl.messages.disclaimer;
      if (requireAcceptance) {
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            VlButton(
              variant: VlButtonVariant.primary,
              shape: VlButtonShape.morph,
              icon: 'check',
              onPressed: () {
                ctrl.prefs.acceptDisclaimer();
                Navigator.of(dlgCtx).pop(true);
              },
              child: Text(dMsg.generalAcceptBtn),
            ),
          ],
        );
      }
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          VlButton(
            variant: VlButtonVariant.primary,
            shape: VlButtonShape.morph,
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(dMsg.generalCloseBtn),
          ),
        ],
      );
    },
  );
  return res == true;
}

Future<bool> showJournalDisclaimerDialog(
  BuildContext context,
  ValenceAppController ctrl, {
  required bool requireAcceptance,
}) async {
  final res = await showVlDialog<bool>(
    context: context,
    title: ctrl.messages.disclaimer.journalTitle,
    description: ctrl.messages.disclaimer.journalSubtitle,
    tone: VlDialogTone.danger,
    maxWidth: 500,
    closeOnBackdrop: !requireAcceptance,
    showCloseButton: !requireAcceptance,
    builder: (dlgCtx) {
      final t = dlgCtx.vl;
      final scale = dlgCtx.vlScale;
      final dMsg = ctrl.messages.disclaimer;
      const dangerColor = Color(0xFFDC2626);

      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < dMsg.journalPoints.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: const Border(
                    left: BorderSide(color: dangerColor, width: 3),
                  ),
                ),
                child: Text(
                  dMsg.journalPoints[i],
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontSm,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            const HighRiskMedicalPromptBar(compact: true),
          ],
        ),
      );
    },
    footerBuilder: (dlgCtx) {
      final dMsg = ctrl.messages.disclaimer;
      if (requireAcceptance) {
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            VlButton(
              variant: VlButtonVariant.neutral,
              shape: VlButtonShape.morph,
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(dMsg.journalCancelBtn),
            ),
            VlButton(
              variant: VlButtonVariant.danger,
              shape: VlButtonShape.morph,
              icon: 'warning',
              onPressed: () {
                ctrl.prefs.acceptJournalDisclaimer();
                Navigator.of(dlgCtx).pop(true);
              },
              child: Text(dMsg.journalConfirmBtn),
            ),
          ],
        );
      }
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          VlButton(
            variant: VlButtonVariant.primary,
            shape: VlButtonShape.morph,
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(dMsg.journalCloseBtn),
          ),
        ],
      );
    },
  );
  return res == true;
}
