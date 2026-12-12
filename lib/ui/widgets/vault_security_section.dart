import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
import '../../services/app_log.dart';
import '../../services/database/encryption_key_service.dart';
import '../../state/app_scope.dart';

/// Settings control block displaying Drift + `sqlite3mc` database encryption
/// status, managing the optional App Passphrase Lock (§10.7), and toggling
/// background privacy blur.
class VaultSecuritySection extends StatelessWidget {
  const VaultSecuritySection({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.lockStatusListenable,
        ctrl.prefs,
      ]),
      builder: (context, _) {
        final status = ctrl.lockStatus;
        final vMsg = ctrl.messages.vaultSecurity;
        final passLockOn = status != VaultLockStatus.unlockedAuto;
        final cipher = ctrl.activeCipherName ?? 'sqlite3mc';

        return Column(
          key: const ValueKey('settings-vault-security-section'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      VlIcon(
                        passLockOn ? 'lock' : 'check-circle',
                        size: 16,
                        color: passLockOn ? t.primary.base : t.success.base,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          passLockOn
                              ? vMsg.passphraseLockActiveStatus
                              : vMsg.autoKeyStatus,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontBase,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        color: t.success.soft,
                        child: Text(
                          vMsg.encryptedBadge,
                          style: TextStyle(
                            color: t.success.text,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    vMsg.cipherLine(cipher),
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    passLockOn ? vMsg.passphraseLockHint : vMsg.autoKeyHint,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontSm,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: VlSwitch(
                key: const ValueKey('vault-blur-in-background-switch'),
                value: ctrl.prefs.blurInBackground,
                onChanged: ctrl.prefs.setBlurInBackground,
                label: vMsg.blurInBackgroundLabel,
                description: vMsg.blurInBackgroundHint,
              ),
            ),
            const SizedBox(height: 10),
            if (!passLockOn)
              VlButton(
                key: const ValueKey('vault-enable-lock-btn'),
                variant: VlButtonVariant.secondary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'lock',
                onPressed: () => _showEnableLockDialog(context),
                child: Text(vMsg.enableLockBtn),
              )
            else ...[
              VlButton(
                key: const ValueKey('vault-lock-now-btn'),
                variant: VlButtonVariant.primary,
                shape: VlButtonShape.morph,
                block: true,
                icon: 'lock',
                onPressed: () async {
                  try {
                    await ctrl.lockVaultNow();
                    ctrl.toast.show(vMsg.lockedToast, tone: VlToastTone.info);
                  } on Object catch (e) {
                    appLog('VaultSecuritySection.lockVaultNow failed: $e');
                    ctrl.toast.show(
                      vMsg.operationFailedError,
                      tone: VlToastTone.error,
                    );
                  }
                },
                child: Text(vMsg.lockNowBtn),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: VlButton(
                      key: const ValueKey('vault-change-passphrase-btn'),
                      variant: VlButtonVariant.secondary,
                      shape: VlButtonShape.morph,
                      onPressed: () => _showChangePassphraseDialog(context),
                      child: Text(vMsg.changePassphraseBtn),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: VlButton(
                      key: const ValueKey('vault-disable-lock-btn'),
                      variant: VlButtonVariant.outline,
                      shape: VlButtonShape.morph,
                      onPressed: () => _showDisableLockDialog(context),
                      child: Text(vMsg.disableLockBtn),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _showEnableLockDialog(BuildContext context) async {
    final vMsg = ctrl.messages.vaultSecurity;
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? err;
    var busy = false;

    await showVlDialog<void>(
      context: context,
      title: vMsg.enableDialogTitle,
      description: vMsg.enableDialogDesc,
      maxWidth: 420,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                key: const ValueKey('vault-enable-new-input'),
                controller: newCtrl,
                label: vMsg.newPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
              ),
              const SizedBox(height: 10),
              VlInput(
                key: const ValueKey('vault-enable-confirm-input'),
                controller: confirmCtrl,
                label: vMsg.confirmPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
                error: err,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  VlButton(
                    variant: VlButtonVariant.neutral,
                    disabled: busy,
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(vMsg.cancelBtn),
                  ),
                  const SizedBox(width: 8),
                  VlButton(
                    key: const ValueKey('vault-enable-confirm-btn'),
                    variant: VlButtonVariant.primary,
                    loading: busy,
                    disabled: busy,
                    onPressed: () async {
                      final a = newCtrl.text;
                      final b = confirmCtrl.text;
                      if (a.length < EncryptionKeyService.minPassphraseLength) {
                        setDlgState(() => err = vMsg.passphraseTooShortError);
                        return;
                      }
                      if (a != b) {
                        setDlgState(() => err = vMsg.passphraseMismatchError);
                        return;
                      }
                      setDlgState(() {
                        busy = true;
                        err = null;
                      });
                      try {
                        await ctrl.enablePassphraseLock(a);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        ctrl.toast.show(
                          vMsg.enableSuccessToast,
                          tone: VlToastTone.success,
                        );
                      } on Object catch (e) {
                        appLog(
                          'VaultSecuritySection.enablePassphraseLock failed: $e',
                        );
                        if (ctx.mounted) {
                          setDlgState(() {
                            busy = false;
                            err = vMsg.operationFailedError;
                          });
                        }
                      }
                    },
                    child: Text(vMsg.confirmBtn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  Future<void> _showChangePassphraseDialog(BuildContext context) async {
    final vMsg = ctrl.messages.vaultSecurity;
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? err;
    var busy = false;

    await showVlDialog<void>(
      context: context,
      title: vMsg.changeDialogTitle,
      description: vMsg.changeDialogDesc,
      maxWidth: 420,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                key: const ValueKey('vault-change-current-input'),
                controller: curCtrl,
                label: vMsg.currentPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
              ),
              const SizedBox(height: 10),
              VlInput(
                key: const ValueKey('vault-change-new-input'),
                controller: newCtrl,
                label: vMsg.newPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
              ),
              const SizedBox(height: 10),
              VlInput(
                key: const ValueKey('vault-change-confirm-input'),
                controller: confirmCtrl,
                label: vMsg.confirmPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
                error: err,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  VlButton(
                    variant: VlButtonVariant.neutral,
                    disabled: busy,
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(vMsg.cancelBtn),
                  ),
                  const SizedBox(width: 8),
                  VlButton(
                    key: const ValueKey('vault-change-confirm-btn'),
                    variant: VlButtonVariant.primary,
                    loading: busy,
                    disabled: busy,
                    onPressed: () async {
                      final cur = curCtrl.text;
                      final next = newCtrl.text;
                      final conf = confirmCtrl.text;
                      if (next.length <
                          EncryptionKeyService.minPassphraseLength) {
                        setDlgState(() => err = vMsg.passphraseTooShortError);
                        return;
                      }
                      if (next != conf) {
                        setDlgState(() => err = vMsg.passphraseMismatchError);
                        return;
                      }
                      setDlgState(() {
                        busy = true;
                        err = null;
                      });
                      try {
                        final ok = await ctrl.changePassphrase(
                          currentPassphrase: cur,
                          newPassphrase: next,
                        );
                        if (!ctx.mounted) return;
                        if (!ok) {
                          setDlgState(() {
                            busy = false;
                            err = vMsg.wrongPassphraseError;
                          });
                          return;
                        }
                        Navigator.of(ctx).pop();
                        ctrl.toast.show(
                          vMsg.changeSuccessToast,
                          tone: VlToastTone.success,
                        );
                      } on Object catch (e) {
                        appLog(
                          'VaultSecuritySection.changePassphrase failed: $e',
                        );
                        if (ctx.mounted) {
                          setDlgState(() {
                            busy = false;
                            err = vMsg.operationFailedError;
                          });
                        }
                      }
                    },
                    child: Text(vMsg.confirmBtn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    curCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  Future<void> _showDisableLockDialog(BuildContext context) async {
    final vMsg = ctrl.messages.vaultSecurity;
    final curCtrl = TextEditingController();
    String? err;
    var busy = false;

    await showVlDialog<void>(
      context: context,
      title: vMsg.disableDialogTitle,
      description: vMsg.disableDialogDesc,
      maxWidth: 420,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VlInput(
                key: const ValueKey('vault-disable-current-input'),
                controller: curCtrl,
                label: vMsg.currentPassphraseLabel,
                placeholder: vMsg.passphrasePlaceholder,
                obscureText: true,
                disabled: busy,
                error: err,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  VlButton(
                    variant: VlButtonVariant.neutral,
                    disabled: busy,
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(vMsg.cancelBtn),
                  ),
                  const SizedBox(width: 8),
                  VlButton(
                    key: const ValueKey('vault-disable-confirm-btn'),
                    variant: VlButtonVariant.primary,
                    loading: busy,
                    disabled: busy,
                    onPressed: () async {
                      setDlgState(() {
                        busy = true;
                        err = null;
                      });
                      try {
                        final ok = await ctrl.disablePassphraseLock(
                          curCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (!ok) {
                          setDlgState(() {
                            busy = false;
                            err = vMsg.wrongPassphraseError;
                          });
                          return;
                        }
                        Navigator.of(ctx).pop();
                        ctrl.toast.show(
                          vMsg.disableSuccessToast,
                          tone: VlToastTone.success,
                        );
                      } on Object catch (e) {
                        appLog(
                          'VaultSecuritySection.disablePassphraseLock failed: $e',
                        );
                        if (ctx.mounted) {
                          setDlgState(() {
                            busy = false;
                            err = vMsg.operationFailedError;
                          });
                        }
                      }
                    },
                    child: Text(vMsg.confirmBtn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    curCtrl.dispose();
  }
}
