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
    await showVlDialog<void>(
      context: context,
      title: vMsg.enableDialogTitle,
      description: vMsg.enableDialogDesc,
      maxWidth: 420,
      builder: (_) => _EnableLockDialogBody(ctrl: ctrl, vMsg: vMsg),
    );
  }

  Future<void> _showChangePassphraseDialog(BuildContext context) async {
    final vMsg = ctrl.messages.vaultSecurity;
    await showVlDialog<void>(
      context: context,
      title: vMsg.changeDialogTitle,
      description: vMsg.changeDialogDesc,
      maxWidth: 420,
      builder: (_) => _ChangePassphraseDialogBody(ctrl: ctrl, vMsg: vMsg),
    );
  }

  Future<void> _showDisableLockDialog(BuildContext context) async {
    final vMsg = ctrl.messages.vaultSecurity;
    await showVlDialog<void>(
      context: context,
      title: vMsg.disableDialogTitle,
      description: vMsg.disableDialogDesc,
      maxWidth: 420,
      builder: (_) => _DisableLockDialogBody(ctrl: ctrl, vMsg: vMsg),
    );
  }
}

/// Dialog body owning its [TextEditingController] lifecycle until the dialog
/// route finishes its exit transition and unmounts cleanly.
class _EnableLockDialogBody extends StatefulWidget {
  const _EnableLockDialogBody({required this.ctrl, required this.vMsg});

  final ValenceAppController ctrl;
  final VaultSecurityMessages vMsg;

  @override
  State<_EnableLockDialogBody> createState() => _EnableLockDialogBodyState();
}

class _EnableLockDialogBodyState extends State<_EnableLockDialogBody> {
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final a = _newCtrl.text;
    final b = _confirmCtrl.text;
    if (a.length < EncryptionKeyService.minPassphraseLength) {
      setState(() => _err = widget.vMsg.passphraseTooShortError);
      return;
    }
    if (a != b) {
      setState(() => _err = widget.vMsg.passphraseMismatchError);
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await widget.ctrl.enablePassphraseLock(a);
      if (mounted) Navigator.of(context).pop();
      widget.ctrl.toast.show(
        widget.vMsg.enableSuccessToast,
        tone: VlToastTone.success,
      );
    } on Object catch (e) {
      appLog('VaultSecuritySection.enablePassphraseLock failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _err = widget.vMsg.operationFailedError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vMsg = widget.vMsg;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            key: const ValueKey('vault-enable-new-input'),
            controller: _newCtrl,
            label: vMsg.newPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
          ),
          const SizedBox(height: 10),
          VlInput(
            key: const ValueKey('vault-enable-confirm-input'),
            controller: _confirmCtrl,
            label: vMsg.confirmPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
            error: _err,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              VlButton(
                variant: VlButtonVariant.neutral,
                disabled: _busy,
                onPressed: () => Navigator.of(context).pop(),
                child: Text(vMsg.cancelBtn),
              ),
              const SizedBox(width: 8),
              VlButton(
                key: const ValueKey('vault-enable-confirm-btn'),
                variant: VlButtonVariant.primary,
                loading: _busy,
                disabled: _busy,
                onPressed: _submit,
                child: Text(vMsg.confirmBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChangePassphraseDialogBody extends StatefulWidget {
  const _ChangePassphraseDialogBody({required this.ctrl, required this.vMsg});

  final ValenceAppController ctrl;
  final VaultSecurityMessages vMsg;

  @override
  State<_ChangePassphraseDialogBody> createState() =>
      _ChangePassphraseDialogBodyState();
}

class _ChangePassphraseDialogBodyState
    extends State<_ChangePassphraseDialogBody> {
  final TextEditingController _curCtrl = TextEditingController();
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _curCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final cur = _curCtrl.text;
    final next = _newCtrl.text;
    final conf = _confirmCtrl.text;
    if (next.length < EncryptionKeyService.minPassphraseLength) {
      setState(() => _err = widget.vMsg.passphraseTooShortError);
      return;
    }
    if (next != conf) {
      setState(() => _err = widget.vMsg.passphraseMismatchError);
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final ok = await widget.ctrl.changePassphrase(
        currentPassphrase: cur,
        newPassphrase: next,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _busy = false;
          _err = widget.vMsg.wrongPassphraseError;
        });
        return;
      }
      Navigator.of(context).pop();
      widget.ctrl.toast.show(
        widget.vMsg.changeSuccessToast,
        tone: VlToastTone.success,
      );
    } on Object catch (e) {
      appLog('VaultSecuritySection.changePassphrase failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _err = widget.vMsg.operationFailedError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vMsg = widget.vMsg;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            key: const ValueKey('vault-change-current-input'),
            controller: _curCtrl,
            label: vMsg.currentPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
          ),
          const SizedBox(height: 10),
          VlInput(
            key: const ValueKey('vault-change-new-input'),
            controller: _newCtrl,
            label: vMsg.newPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
          ),
          const SizedBox(height: 10),
          VlInput(
            key: const ValueKey('vault-change-confirm-input'),
            controller: _confirmCtrl,
            label: vMsg.confirmPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
            error: _err,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              VlButton(
                variant: VlButtonVariant.neutral,
                disabled: _busy,
                onPressed: () => Navigator.of(context).pop(),
                child: Text(vMsg.cancelBtn),
              ),
              const SizedBox(width: 8),
              VlButton(
                key: const ValueKey('vault-change-confirm-btn'),
                variant: VlButtonVariant.primary,
                loading: _busy,
                disabled: _busy,
                onPressed: _submit,
                child: Text(vMsg.confirmBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DisableLockDialogBody extends StatefulWidget {
  const _DisableLockDialogBody({required this.ctrl, required this.vMsg});

  final ValenceAppController ctrl;
  final VaultSecurityMessages vMsg;

  @override
  State<_DisableLockDialogBody> createState() => _DisableLockDialogBodyState();
}

class _DisableLockDialogBodyState extends State<_DisableLockDialogBody> {
  final TextEditingController _curCtrl = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _curCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final ok = await widget.ctrl.disablePassphraseLock(_curCtrl.text);
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _busy = false;
          _err = widget.vMsg.wrongPassphraseError;
        });
        return;
      }
      Navigator.of(context).pop();
      widget.ctrl.toast.show(
        widget.vMsg.disableSuccessToast,
        tone: VlToastTone.success,
      );
    } on Object catch (e) {
      appLog('VaultSecuritySection.disablePassphraseLock failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _err = widget.vMsg.operationFailedError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vMsg = widget.vMsg;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VlInput(
            key: const ValueKey('vault-disable-current-input'),
            controller: _curCtrl,
            label: vMsg.currentPassphraseLabel,
            placeholder: vMsg.passphrasePlaceholder,
            obscureText: true,
            disabled: _busy,
            error: _err,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              VlButton(
                variant: VlButtonVariant.neutral,
                disabled: _busy,
                onPressed: () => Navigator.of(context).pop(),
                child: Text(vMsg.cancelBtn),
              ),
              const SizedBox(width: 8),
              VlButton(
                key: const ValueKey('vault-disable-confirm-btn'),
                variant: VlButtonVariant.primary,
                loading: _busy,
                disabled: _busy,
                onPressed: _submit,
                child: Text(vMsg.confirmBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
