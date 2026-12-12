import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
import '../../services/app_log.dart';
import '../../state/app_scope.dart';

/// Full-screen passphrase unlock view displayed whenever the encrypted Drift
/// database is protected by App Passphrase Lock (§10.7).
class VaultLockScreen extends StatefulWidget {
  const VaultLockScreen({super.key, required this.controller});

  final ValenceAppController controller;

  @override
  State<VaultLockScreen> createState() => _VaultLockScreenState();
}

class _VaultLockScreenState extends State<VaultLockScreen> {
  final TextEditingController _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _unlocking = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitUnlock() async {
    if (_unlocking) return;
    final pass = _passCtrl.text;
    final vMsg = widget.controller.messages.vaultSecurity;
    if (pass.isEmpty) {
      setState(() => _error = vMsg.wrongPassphraseError);
      return;
    }
    setState(() {
      _unlocking = true;
      _error = null;
    });
    try {
      final ok = await widget.controller.unlockVault(pass);
      if (!mounted) return;
      if (ok) {
        _passCtrl.clear();
        setState(() => _unlocking = false);
      } else {
        setState(() {
          _unlocking = false;
          _error = vMsg.wrongPassphraseError;
        });
      }
    } on Object catch (e) {
      appLog('VaultLockScreen._submitUnlock failed: $e');
      if (!mounted) return;
      setState(() {
        _unlocking = false;
        _error = vMsg.operationFailedError;
      });
    }
  }

  Future<void> _confirmResetVault(BuildContext context) async {
    final vMsg = widget.controller.messages.vaultSecurity;
    final confirmed = await showVlDialog<bool>(
      context: context,
      title: vMsg.resetVaultDialogTitle,
      description: vMsg.resetVaultDialogDesc,
      maxWidth: 420,
      builder: (_) => const SizedBox.shrink(),
      footerBuilder: (dlgCtx) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(vMsg.cancelBtn),
          ),
          const SizedBox(width: 8),
          VlButton(
            key: const ValueKey('vault-reset-confirm-btn'),
            variant: VlButtonVariant.danger,
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(vMsg.resetVaultConfirmBtn),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _unlocking = true;
      _error = null;
    });
    try {
      await widget.controller.resetLockedVaultAndWipeData();
      if (!mounted) return;
      setState(() => _unlocking = false);
      widget.controller.toast.show(
        vMsg.resetVaultSuccessToast,
        tone: VlToastTone.info,
      );
    } on Object catch (e) {
      appLog('VaultLockScreen._confirmResetVault failed: $e');
      if (!mounted) return;
      setState(() {
        _unlocking = false;
        _error = vMsg.operationFailedError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final vMsg = widget.controller.messages.vaultSecurity;

    return ColoredBox(
      color: t.bgBase,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                key: const ValueKey('vault-lock-screen'),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: t.primary.soft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: VlIcon(
                          'lock',
                          size: 24,
                          color: t.primary.base,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      vMsg.lockScreenTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontLg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      vMsg.lockScreenSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: scale.fontSm,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    VlInput(
                      key: const ValueKey('vault-unlock-input'),
                      controller: _passCtrl,
                      obscureText: _obscure,
                      autofocus: true,
                      disabled: _unlocking,
                      placeholder: vMsg.passphrasePlaceholder,
                      error: _error,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitUnlock(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      suffix: VlIconButton(
                        icon: _obscure ? 'eye' : 'eye-off',
                        size: VlIconButtonSize.sm,
                        surface: VlIconButtonSurface.transparent,
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    const SizedBox(height: 14),
                    VlButton(
                      key: const ValueKey('vault-unlock-submit-btn'),
                      variant: VlButtonVariant.primary,
                      shape: VlButtonShape.morph,
                      block: true,
                      loading: _unlocking,
                      disabled: _unlocking,
                      icon: 'unlock',
                      onPressed: _submitUnlock,
                      child: Text(
                        _unlocking ? vMsg.unlockingBtn : vMsg.unlockBtn,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: VlButton(
                        key: const ValueKey('vault-forgot-btn'),
                        variant: VlButtonVariant.ghost,
                        size: VlButtonSize.sm,
                        disabled: _unlocking,
                        onPressed: () => _confirmResetVault(context),
                        child: Text(
                          vMsg.forgotPassphraseBtn,
                          style: TextStyle(color: t.textMuted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
