import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart' show JournalGroup;
import '../../i18n/i18n.dart';
import '../../services/app_log.dart';
import '../../services/platform_bridge.dart';
import '../../state/app_preferences_store.dart'
    show
        MobileDockStylePreference,
        MobileHomeStyle,
        UsageFocus,
        VlFontScalePreference;
import '../../state/app_scope.dart';
import '../../state/engine_persistence.dart'
    show UnsupportedBackupVersionException;
import '../widgets/android_keep_alive_dialog.dart';
import '../widgets/disclaimer_dialogs.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import '../widgets/journal_library_settings.dart';
import '../widgets/vault_security_section.dart';

class SettingsPanel extends StatefulWidget {
  const SettingsPanel({
    super.key,
    this.hideHeader = false,
    this.inPushPage = false,
  });

  final bool hideHeader;
  final bool inPushPage;

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  late TextEditingController _weightCtrl;
  bool _confirmClearAll = false;
  double _lastEngineWeight = -1;
  final PlatformBridge _bridge = PlatformBridge.instance;
  String? _folderName;
  bool _folderGranted = false;
  bool _exporting = false;
  bool _importing = false;
  String _syncMessage = '';
  int _aboutTapCount = 0;
  DateTime? _lastAboutTap;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(text: '60');
    _folderName = _bridge.savedFolderName;
    _folderGranted = _bridge.folderPermissionGranted;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = ValenceScope.of(context);
    final w = ctrl.engine.weight;
    if ((w - _lastEngineWeight).abs() > 1e-6) {
      _lastEngineWeight = w;
      _weightCtrl.text = w == w.roundToDouble() ? '${w.round()}' : '$w';
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.theme,
        ctrl.locale,
        ctrl.prefs,
        ctrl.engine,
        ctrl.workbench,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final sMsg = msg.settings;
        final loc = ctrl.locale.locale;
        final wNow = ctrl.engine.weight;
        if ((wNow - _lastEngineWeight).abs() > 1e-6) {
          _lastEngineWeight = wNow;
          final txt = wNow == wNow.roundToDouble()
              ? '${wNow.round()}'
              : '$wNow';
          if (_weightCtrl.text != txt) {
            _weightCtrl.text = txt;
          }
        }

        return Container(
          color: widget.inPushPage ? t.bgBase : t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader) PanelHeader(title: sMsg.title),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    0,
                    scale.panePad,
                    widget.inPushPage
                        ? 24 + MediaQuery.paddingOf(context).bottom
                        : (scale.isPhone ? 120 : 24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Weight (kg)
                      _SettingSection(
                        first: true,
                        defaultOpen: true,
                        label: sMsg.weightLabel,
                        child: Row(
                          children: [
                            Expanded(
                              child: VlInput(
                                controller: _weightCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onSubmitted: (_) => _saveWeight(ctrl),
                              ),
                            ),
                            const SizedBox(width: 6),
                            VlButton(
                              variant: VlButtonVariant.primary,
                              shape: VlButtonShape.morph,
                              onPressed: () => _saveWeight(ctrl),
                              child: Text(sMsg.weightSave),
                            ),
                          ],
                        ),
                      ),

                      // Appearance: language, mode, accent pairing and presets
                      _SettingSection(
                        defaultOpen: true,
                        label: '外观 / Appearance',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _SettingsFieldLabel(sMsg.languageLabel),
                            VlSelect<VlLocalePreference>(
                              value: ctrl.locale.preference,
                              options: [
                                for (final o in ctrl.locale.localeOptions)
                                  VlSelectOption(
                                    value: o.value,
                                    label: o.label,
                                  ),
                              ],
                              onChanged: (pref) => ctrl.locale.setLocale(pref),
                            ),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(sMsg.fontScaleLabel),
                            VlSelect<VlFontScalePreference>(
                              value: ctrl.prefs.fontScalePreference,
                              options: [
                                const VlSelectOption(
                                  value: VlFontScalePreference.percent75,
                                  label: '75%',
                                ),
                                const VlSelectOption(
                                  value: VlFontScalePreference.percent100,
                                  label: '100%',
                                ),
                                const VlSelectOption(
                                  value: VlFontScalePreference.percent125,
                                  label: '125%',
                                ),
                                const VlSelectOption(
                                  value: VlFontScalePreference.percent150,
                                  label: '150%',
                                ),
                                VlSelectOption(
                                  value: VlFontScalePreference.system,
                                  label: sMsg.fontScaleSystem,
                                ),
                              ],
                              onChanged: (value) =>
                                  ctrl.prefs.setFontScalePreference(value),
                            ),
                            const SizedBox(height: 12),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(sMsg.themeModeLabel),
                            VlSegmentedControl<VlThemePreference>(
                              value: ctrl.theme.themePreference,
                              variant: VlSegmentVariant.morphGrid,
                              columns: 3,
                              options: [
                                VlSegmentOption(
                                  value: VlThemePreference.system,
                                  label: sMsg.themeSystem,
                                ),
                                VlSegmentOption(
                                  value: VlThemePreference.light,
                                  label: sMsg.themeLight,
                                ),
                                VlSegmentOption(
                                  value: VlThemePreference.dark,
                                  label: sMsg.themeDark,
                                ),
                              ],
                              onSelectWithOrigin: (pref, origin) => ctrl.theme
                                  .setThemePreference(pref, origin: origin),
                              onChanged: (_) {},
                            ),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(sMsg.accentSwapLabel),
                            VlSegmentedControl<VlAccentScheme>(
                              value: ctrl.theme.accentScheme,
                              variant: VlSegmentVariant.morphGrid,
                              columns: 2,
                              options: [
                                VlSegmentOption(
                                  value: VlAccentScheme.standard,
                                  label: sMsg.accentDefault,
                                ),
                                VlSegmentOption(
                                  value: VlAccentScheme.swapped,
                                  label: sMsg.accentSwapped,
                                ),
                              ],
                              onSelectWithOrigin: (acc, origin) => ctrl.theme
                                  .setAccentScheme(acc, origin: origin),
                              onChanged: (_) {},
                            ),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(
                              msg.onboardingInventory.usageFocusLabel,
                            ),
                            VlSegmentedControl<UsageFocus>(
                              key: const ValueKey('settings-usage-focus-seg'),
                              value: ctrl.prefs.usageFocus,
                              size: VlSegmentSize.md,
                              variant: VlSegmentVariant.morphGrid,
                              columns: 2,
                              options: [
                                VlSegmentOption(
                                  value: UsageFocus.comprehensive,
                                  label: msg
                                      .onboardingInventory
                                      .usageFocusShortComprehensive,
                                ),
                                VlSegmentOption(
                                  value: UsageFocus.feelingsOnly,
                                  label: msg
                                      .onboardingInventory
                                      .usageFocusShortFeelingsOnly,
                                ),
                              ],
                              onChanged: ctrl.prefs.setUsageFocus,
                            ),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(
                              msg.timelineHome.mobileHomeStyleLabel,
                            ),
                            VlSegmentedControl<MobileHomeStyle>(
                              key: const ValueKey(
                                'settings-mobile-home-style-seg',
                              ),
                              value: ctrl.prefs.mobileHomeStyle,
                              variant: VlSegmentVariant.morphGrid,
                              columns: 2,
                              options: [
                                VlSegmentOption(
                                  value: MobileHomeStyle.timeline,
                                  label:
                                      msg.timelineHome.mobileHomeStyleTimeline,
                                ),
                                VlSegmentOption(
                                  value: MobileHomeStyle.dashboard,
                                  label:
                                      msg.timelineHome.mobileHomeStyleDashboard,
                                ),
                              ],
                              onChanged: (style) =>
                                  ctrl.prefs.setMobileHomeStyle(style),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              msg.timelineHome.mobileHomeStyleHint,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _SettingsFieldLabel(
                              msg.timelineHome.mobileDockStyleLabel,
                            ),
                            VlSegmentedControl<MobileDockStylePreference>(
                              key: const ValueKey(
                                'settings-mobile-dock-style-seg',
                              ),
                              value: ctrl.prefs.mobileDockStyle,
                              size: VlSegmentSize.md,
                              variant: VlSegmentVariant.morphGrid,
                              columns: 3,
                              options: [
                                VlSegmentOption(
                                  value: MobileDockStylePreference.auto,
                                  label: msg.timelineHome.mobileDockStyleAuto,
                                ),
                                VlSegmentOption(
                                  value: MobileDockStylePreference.floating,
                                  label:
                                      msg.timelineHome.mobileDockStyleFloating,
                                ),
                                VlSegmentOption(
                                  value: MobileDockStylePreference.flush,
                                  label: msg.timelineHome.mobileDockStyleFlush,
                                ),
                              ],
                              onChanged: ctrl.prefs.setMobileDockStyle,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              msg.timelineHome.mobileDockStyleHint,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (!ctrl.workbench.isMobile) ...[
                              _SettingsFieldLabel(
                                ctrl.workbench.isDual
                                    ? sMsg.splitDualLabel
                                    : sMsg.splitDesktopLabel,
                              ),
                              VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.morph,
                                block: true,
                                size: VlButtonSize.md,
                                icon: 'reset',
                                onPressed: ctrl.workbench.resetSplitLayout,
                                child: Text(
                                  ctrl.workbench.isDual
                                      ? sMsg.resetDualBtn
                                      : sMsg.resetDesktopBtn,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Color Palette (independent collapsible section, collapsed by default)
                      _SettingSection(
                        label: ctrl.messages.librarySafety.colorPaletteLabel,
                        defaultOpen: false,
                        child: VlPalettePicker(
                          themeController: ctrl.theme,
                          locale: loc,
                          compact: true,
                        ),
                      ),

                      // Journal Library categories, disclaimers and custom sets
                      _SettingSection(
                        label: sMsg.journalLibraryLabel,
                        defaultOpen: true,
                        child: JournalLibrarySettings(ctrl: ctrl),
                      ),

                      // Charts & Pharmacodynamic Effect Curve Settings
                      _SettingSection(
                        label: ctrl
                            .messages
                            .librarySafety
                            .chartsEffectSectionLabel,
                        defaultOpen: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ctrl
                                        .messages
                                        .librarySafety
                                        .showEffectCurveTitle,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.isPhone
                                          ? scale.fontBase
                                          : scale.fontSm,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                VlSwitch(
                                  key: const ValueKey(
                                    'settings-show-effect-curve-switch',
                                  ),
                                  value: ctrl.prefs.showEffectCurve,
                                  onChanged: ctrl.prefs.setShowEffectCurve,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ctrl.messages.librarySafety.showEffectCurveDesc,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.isPhone ? scale.fontSm : 12,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ctrl
                                        .messages
                                        .librarySafety
                                        .toleranceAttenuationTitle,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.isPhone
                                          ? scale.fontBase
                                          : scale.fontSm,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                VlSwitch(
                                  key: const ValueKey(
                                    'settings-tolerance-attenuation-switch',
                                  ),
                                  value: ctrl.prefs.toleranceAttenuationEnabled,
                                  onChanged: ctrl.prefs
                                      .setToleranceAttenuationEnabled,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ctrl
                                  .messages
                                  .librarySafety
                                  .toleranceAttenuationDesc,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.isPhone ? scale.fontSm : 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Native Notifications & Background Residency
                      if (_bridge.supportsNotifications)
                        _SettingSection(
                          label: sMsg.notifTitle,
                          meta: _notifStatusLabel(sMsg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: VlButton(
                                      size: VlButtonSize.md,
                                      variant:
                                          _bridge.notificationState ==
                                              NotificationPermissionState
                                                  .granted
                                          ? VlButtonVariant.secondary
                                          : VlButtonVariant.primary,
                                      shape: VlButtonShape.morph,
                                      icon: 'bell',
                                      onPressed: () =>
                                          _enableNotifications(context, ctrl),
                                      child: Text(
                                        _bridge.notificationState ==
                                                NotificationPermissionState
                                                    .granted
                                            ? sMsg.notifEnabledBtn
                                            : sMsg.notifEnableBtn,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  VlButton(
                                    variant: VlButtonVariant.neutral,
                                    shape: VlButtonShape.morph,
                                    size: VlButtonSize.md,
                                    onPressed: () => _testNotification(ctrl),
                                    child: Text(sMsg.notifTestBtn),
                                  ),
                                ],
                              ),
                              if (_bridge.supportsTrayResidency) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        sMsg.windowsTrayLabel,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: scale.isPhone
                                              ? scale.fontBase
                                              : scale.fontSm,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    VlSwitch(
                                      value: ctrl.prefs.minimizeToTray,
                                      onChanged: (next) {
                                        ctrl.prefs.setMinimizeToTray(next);
                                        _bridge.setMinimizeToTray(next);
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  sMsg.windowsTrayHint,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.isPhone ? scale.fontSm : 12,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                              if (_bridge.needsAndroidKeepAliveNotice) ...[
                                const SizedBox(height: 8),
                                Text(
                                  sMsg.androidKeepAliveDesc,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontSm,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                VlButton(
                                  variant: VlButtonVariant.outline,
                                  shape: VlButtonShape.morph,
                                  icon: 'settings',
                                  onPressed: () =>
                                      _bridge.openBatterySettings(),
                                  child: Text(sMsg.androidBatterySettingsBtn),
                                ),
                              ],
                            ],
                          ),
                        ),

                      // Data management
                      _SettingSection(
                        label: ctrl.messages.librarySafety.dataManagementLabel,
                        meta: sMsg.clearAllCount(ctrl.engine.doses.length),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_bridge.supportsFolderSync) ...[
                              _SettingsFieldLabel(sMsg.dirSyncLabel),
                              const SizedBox(height: 6),
                              VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.morph,
                                size: VlButtonSize.md,
                                icon: 'folder-open',
                                onPressed: () => _pickFolder(ctrl),
                                child: Text(sMsg.dirPickBtn),
                              ),
                              if (_folderName != null && !_folderGranted) ...[
                                const SizedBox(height: 6),
                                VlButton(
                                  variant: VlButtonVariant.neutral,
                                  shape: VlButtonShape.morph,
                                  size: VlButtonSize.md,
                                  onPressed: () =>
                                      _pickFolder(ctrl, reauth: true),
                                  child: Text(sMsg.dirReauthBtn),
                                ),
                              ],
                              if (_folderName != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '${_folderGranted ? sMsg.dirGranted : sMsg.dirPending} · '
                                  '${sMsg.dirPathPrefix(_folderName!)}',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontSm,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: VlButton(
                                    variant: VlButtonVariant.primary,
                                    shape: VlButtonShape.morph,
                                    size: VlButtonSize.md,
                                    icon: 'download',
                                    disabled: _exporting,
                                    onPressed: () => _doExport(context, ctrl),
                                    child: Text(
                                      _exporting
                                          ? sMsg.exporting
                                          : sMsg.exportBtn,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: VlButton(
                                    variant: VlButtonVariant.neutral,
                                    shape: VlButtonShape.morph,
                                    size: VlButtonSize.md,
                                    icon: 'upload',
                                    disabled: _importing,
                                    onPressed: () =>
                                        _openImportDialog(context, ctrl),
                                    child: Text(
                                      _importing
                                          ? sMsg.importing
                                          : sMsg.importBtn,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_syncMessage.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                _syncMessage,
                                style: TextStyle(
                                  color: t.primary.text,
                                  fontSize: scale.fontSm,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (_confirmClearAll)
                              Row(
                                children: [
                                  Expanded(
                                    child: VlButton(
                                      variant: VlButtonVariant.neutral,
                                      shape: VlButtonShape.morph,
                                      size: VlButtonSize.md,
                                      onPressed: () => setState(
                                        () => _confirmClearAll = false,
                                      ),
                                      child: Text(sMsg.cancelBtn),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: VlButton(
                                      variant: VlButtonVariant.danger,
                                      shape: VlButtonShape.morph,
                                      size: VlButtonSize.md,
                                      icon: 'trash',
                                      disabled: ctrl.engine.doses.isEmpty,
                                      onPressed: () => _handleClearAll(ctrl),
                                      child: Text(sMsg.confirmClearBtn),
                                    ),
                                  ),
                                ],
                              )
                            else
                              VlButton(
                                variant: VlButtonVariant.danger,
                                shape: VlButtonShape.morph,
                                size: VlButtonSize.md,
                                block: true,
                                icon: 'trash',
                                disabled: ctrl.engine.doses.isEmpty,
                                onPressed: () =>
                                    setState(() => _confirmClearAll = true),
                                child: Text(sMsg.deleteAllBtn),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              sMsg.clearAllWarn,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontSm,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Database Encryption & App Passphrase Lock (§10.7)
                      _SettingSection(
                        defaultOpen: true,
                        label: msg.vaultSecurity.sectionTitle,
                        meta: msg.vaultSecurity.encryptedBadge,
                        child: VaultSecuritySection(ctrl: ctrl),
                      ),
                      // Disclaimers & Emergency Safety
                      _SettingSection(
                        defaultOpen: true,
                        label: sMsg.disclaimersLabel,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            VlButton(
                              variant: VlButtonVariant.secondary,
                              shape: VlButtonShape.morph,
                              block: true,
                              icon: 'info',
                              onPressed: () => showGeneralDisclaimerDialog(
                                context,
                                ctrl,
                                requireAcceptance: false,
                              ),
                              child: Text(sMsg.viewGeneralDisclaimerBtn),
                            ),
                            const SizedBox(height: 6),
                            VlButton(
                              variant: VlButtonVariant.outline,
                              shape: VlButtonShape.morph,
                              block: true,
                              icon: 'warning',
                              onPressed: () => showJournalDisclaimerDialog(
                                context,
                                ctrl,
                                requireAcceptance: false,
                              ),
                              child: Text(sMsg.viewJournalDisclaimerBtn),
                            ),
                            const SizedBox(height: 6),
                            VlButton(
                              variant: VlButtonVariant.secondary,
                              shape: VlButtonShape.morph,
                              block: true,
                              icon: 'sliders',
                              onPressed: ctrl.prefs.resetOnboardingForReplay,
                              child: Text(
                                msg.onboardingInventory.replayOnboardingBtn,
                              ),
                            ),
                            const SizedBox(height: 6),
                            VlButton(
                              variant: VlButtonVariant.danger,
                              shape: VlButtonShape.morph,
                              block: true,
                              icon: 'phone',
                              onPressed: () => showEmergencyHelpSheet(context),
                              child: Text(sMsg.viewEmergencyHotlinesBtn),
                            ),
                          ],
                        ),
                      ),

                      // About, licensing and the hidden advanced unlock
                      _SettingSection(
                        label: '关于与许可 / About',
                        defaultOpen: true,
                        child: _buildAbout(context, ctrl),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAbout(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _onAboutTap(context, ctrl),
          child: Row(
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: Image.asset(
                  'assets/branding/app_icon.png',
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'The Valence Project',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '开源客户端 · Open-source client',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontSm,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '客户端许可：GNU General Public License v3.0（GPL-3.0）。\n'
          '药物数据许可：Creative Commons Attribution-ShareAlike 4.0（CC BY-SA 4.0）。',
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 8),
        if (widget.inPushPage) ...[
          VlButton(
            key: const ValueKey('settings-open-credits-btn'),
            variant: VlButtonVariant.secondary,
            shape: VlButtonShape.morph,
            block: true,
            icon: 'heart',
            onPressed: () =>
                ctrl.workbench.openCreditsTab(ctrl.locale.locale),
            child: Text(ctrl.messages.librarySafety.detailedCreditsBtnLabel),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            VlButton(
              variant: VlButtonVariant.ghost,
              icon: 'code',
              onPressed: () => _showLicense(context),
              child: const Text('GPL-3.0'),
            ),
          ],
        ),
        if (ctrl.prefs.blackZoneUnlocked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '未定义。',
              style: TextStyle(
                color: t.danger.text,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _onAboutTap(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final now = DateTime.now();
    if (_lastAboutTap == null ||
        now.difference(_lastAboutTap!) > const Duration(seconds: 2)) {
      _aboutTapCount = 0;
    }
    _lastAboutTap = now;
    _aboutTapCount++;
    if (_aboutTapCount < 10) return;
    _aboutTapCount = 0;
    _lastAboutTap = null;
    ctrl.prefs.unlockAdvancedSettings();
    if (!ctrl.prefs.isJournalGroupEnabled(JournalGroup.blackZone)) {
      await confirmJournalGroupDisclaimer(
        context,
        ctrl,
        JournalGroup.blackZone,
      );
    }
  }

  Future<void> _showLicense(BuildContext context) {
    return showVlDialog<void>(
      context: context,
      title: 'GNU General Public License v3.0',
      description: '本客户端以 GPL-3.0 开源；药物数据集以 CC BY-SA 4.0 授权。',
      maxWidth: 620,
      builder: (_) => const SingleChildScrollView(
        child: Text(
          'This program is free software: you can redistribute it and/or modify '
          'it under the terms of the GNU General Public License as published by '
          'the Free Software Foundation, either version 3 of the License, or '
          '(at your option) any later version.\n\n'
          'This program is distributed in the hope that it will be useful, but '
          'WITHOUT ANY WARRANTY; without even the implied warranty of '
          'MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU '
          'General Public License for more details.\n\n'
          'Drug data is licensed under CC BY-SA 4.0. Attribution and upstream '
          'sources are listed in the Credits view.',
          style: TextStyle(height: 1.55, fontSize: 18),
        ),
      ),
      footerBuilder: (dlgCtx) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          VlButton(
            variant: VlButtonVariant.primary,
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  String _notifStatusLabel(SettingsMessages sMsg) {
    switch (_bridge.notificationState) {
      case NotificationPermissionState.granted:
        return sMsg.notifGranted;
      case NotificationPermissionState.denied:
        return sMsg.notifDenied;
      case NotificationPermissionState.prompt:
      case NotificationPermissionState.unsupported:
        return sMsg.notifOff;
    }
  }

  Future<void> _enableNotifications(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final tr = ctrl.messages.settings.toasts;
    final state = await _bridge.requestNotificationPermission();
    if (!mounted) return;
    setState(() {});
    if (state == NotificationPermissionState.granted) {
      unawaited(ctrl.syncScheduledReminders());
      ctrl.toast.show(tr.notifGranted, tone: VlToastTone.success);
      if (_bridge.needsAndroidKeepAliveNotice && context.mounted) {
        await showAndroidKeepAliveDialog(context, ctrl);
      }
    } else if (state == NotificationPermissionState.denied) {
      ctrl.toast.show(tr.notifDenied, tone: VlToastTone.warning);
    } else {
      ctrl.toast.show(tr.notifUnsupported, tone: VlToastTone.warning);
    }
  }

  Future<void> _testNotification(ValenceAppController ctrl) async {
    final tr = ctrl.messages.settings.toasts;
    final ok = await _bridge.showNotification(
      title: tr.notifTestTitle,
      body: tr.notifTestBody,
      tag: 'valence-test',
    );
    if (!mounted) return;
    ctrl.toast.show(
      ok ? tr.notifTestSent : tr.notifTestFailed,
      tone: ok ? VlToastTone.success : VlToastTone.warning,
    );
  }

  Future<void> _saveWeight(ValenceAppController ctrl) async {
    final tr = ctrl.messages.settings.toasts;
    final v = double.tryParse(_weightCtrl.text.trim());
    if (v != null && v.isFinite && v >= 10 && v <= 400) {
      await ctrl.engine.setWeight(v);
      ctrl.toast.show(tr.weightUpdated(v), tone: VlToastTone.success);
    } else {
      final cur = ctrl.engine.weight;
      _weightCtrl.text = cur == cur.roundToDouble() ? '${cur.round()}' : '$cur';
      ctrl.toast.show(tr.weightInvalid, tone: VlToastTone.error);
    }
  }

  Future<void> _doExport(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final sMsg = ctrl.messages.settings;
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final jsonStr = await ctrl.exportFullBackupJsonAsync();
      final filename =
          'valence-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json';
      final saved = await _bridge.saveTextFile(filename, jsonStr);
      if (!mounted) return;
      if (saved) {
        ctrl.toast.show(sMsg.toasts.exported, tone: VlToastTone.success);
      } else {
        await Clipboard.setData(ClipboardData(text: jsonStr));
        ctrl.toast.show(sMsg.exportCopiedToast, tone: VlToastTone.success);
      }
    } on Object catch (e) {
      appLog('SettingsPanel._handleExport failed: $e');
      ctrl.toast.show(sMsg.toasts.exportFailed, tone: VlToastTone.error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openImportDialog(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    if (_importing) return;
    if (_bridge.supportsFilePicker) {
      setState(() => _importing = true);
      try {
        final text = await _bridge.pickBackup();
        if (!mounted) return;
        if (text != null) await _importText(ctrl, text);
      } finally {
        if (mounted) setState(() => _importing = false);
      }
      return;
    }
    await _showPasteDialog(context, ctrl);
  }

  Future<void> _importText(ValenceAppController ctrl, String text) async {
    final sMsg = ctrl.messages.settings;
    final cMsg = ctrl.messages.clinical;
    try {
      final stats = await ctrl.importFullBackupJson(text);
      if (!mounted) return;
      final baseSummary = sMsg.toasts.importedStats(
        stats.doses,
        stats.drugs,
        stats.labs,
      );
      final diagSuffix = cMsg.importDiagnosticsSuffix(
        stats.repairedDrugs,
        stats.skippedDrugs,
        stats.skippedDoses,
      );
      final summary = '$baseSummary$diagSuffix';
      setState(() => _syncMessage = summary);
      ctrl.toast.show(
        summary,
        tone: (stats.skippedDrugs > 0 || stats.skippedDoses > 0)
            ? VlToastTone.warning
            : VlToastTone.success,
      );
    } on UnsupportedBackupVersionException catch (e) {
      if (!mounted) return;
      final msg = cMsg.unsupportedBackupVersionError(
        e.foundVersion,
        e.maxSupportedVersion,
      );
      setState(() => _syncMessage = msg);
      ctrl.toast.show(msg, tone: VlToastTone.error);
    } on Object catch (e) {
      if (!mounted) return;
      ctrl.toast.show(
        sMsg.toasts.importFailed(e.toString()),
        tone: VlToastTone.error,
      );
    }
  }

  Future<void> _showPasteDialog(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final sMsg = ctrl.messages.settings;
    final pasted = await showVlDialog<String>(
      context: context,
      title: sMsg.importPasteTitle,
      description: sMsg.importPasteHint,
      builder: (_) => _PasteBackupDialogBody(
        cancelLabel: sMsg.cancelBtn,
        importLabel: sMsg.importBtn,
      ),
    );
    if (pasted != null) {
      await _importText(ctrl, pasted);
    }
  }

  Future<void> _pickFolder(
    ValenceAppController ctrl, {
    bool reauth = false,
  }) async {
    final tr = ctrl.messages.settings.toasts;
    setState(() => _syncMessage = tr.syncPicking);
    try {
      final name = reauth
          ? (await _bridge.reauthorizeFolder() ?? await _bridge.pickFolder())
          : await _bridge.pickFolder();
      if (!mounted) return;
      if (name == null) {
        setState(() => _syncMessage = '');
        return;
      }
      await _bridge.writeFolderFiles(ctrl.engine.exportFolderFiles());
      if (!mounted) return;
      setState(() {
        _folderName = name;
        _folderGranted = true;
        _syncMessage = tr.syncedTo(name);
      });
      ctrl.toast.show(
        reauth ? tr.reauthSuccess : _syncMessage,
        tone: VlToastTone.success,
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _syncMessage = tr.syncFailed(e.toString()));
      ctrl.toast.show(
        reauth ? tr.reauthFailed : _syncMessage,
        tone: VlToastTone.error,
      );
    }
  }

  Future<void> _handleClearAll(ValenceAppController ctrl) async {
    final tr = ctrl.messages.settings.toasts;
    final count = await ctrl.engine.clearAllDoses();
    ctrl.workbench.clearEditingDose();
    setState(() => _confirmClearAll = false);
    ctrl.toast.show(
      count > 0 ? tr.clearedCount(count) : tr.noDosesToClear,
      tone: VlToastTone.success,
    );
  }
}

class _PasteBackupDialogBody extends StatefulWidget {
  const _PasteBackupDialogBody({
    required this.cancelLabel,
    required this.importLabel,
  });

  final String cancelLabel;
  final String importLabel;

  @override
  State<_PasteBackupDialogBody> createState() => _PasteBackupDialogBodyState();
}

class _PasteBackupDialogBodyState extends State<_PasteBackupDialogBody> {
  final TextEditingController _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VlTextarea(
          controller: _textCtrl,
          minLines: 6,
          maxLines: 10,
          placeholder: '{"meta": {"version": 2}, "events": [...]}',
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            VlButton(
              variant: VlButtonVariant.neutral,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(widget.cancelLabel),
            ),
            const SizedBox(width: 8),
            VlButton(
              variant: VlButtonVariant.primary,
              onPressed: () => Navigator.of(context).pop(_textCtrl.text),
              child: Text(widget.importLabel),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsFieldLabel extends VlFieldLabel {
  const _SettingsFieldLabel(super.label);
}

class _SettingSection extends StatelessWidget {
  const _SettingSection({
    this.first = false,
    this.defaultOpen = false,
    required this.label,
    this.meta,
    required this.child,
  });

  final bool first;
  final bool defaultOpen;
  final String label;
  final String? meta;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scale = context.vlScale;
    return VlFolderSection(
      label: label,
      meta: meta,
      defaultOpen: first || defaultOpen,
      topPadding: first ? 4.0 : 0.0,
      headerHeight: scale.isPhone ? 50.0 : 46.0,
      headerHorizontalPadding: 12.0,
      bodyPadding: const EdgeInsets.fromLTRB(20, 12, 16, 14),
      showDivider: true,
      child: child,
    );
  }
}
