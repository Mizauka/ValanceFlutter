import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';
import '../widgets/android_keep_alive_dialog.dart';
import '../widgets/disclaimer_dialogs.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';

class SettingsPanel extends StatefulWidget {
  const SettingsPanel({super.key, this.hideHeader = false});

  final bool hideHeader;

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
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader) PanelHeader(title: sMsg.title),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    4,
                    scale.panePad,
                    scale.isPhone ? 120 : 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Language
                      _SettingSection(
                        first: true,
                        label: sMsg.languageLabel,
                        child: VlSegmentedControl<VlLocalePreference>(
                          value: ctrl.locale.preference,
                          variant: VlSegmentVariant.morphGrid,
                          columns: 2,
                          options: [
                            for (final o in ctrl.locale.localeOptions)
                              VlSegmentOption(value: o.value, label: o.label),
                          ],
                          onChanged: (pref) => ctrl.locale.setLocale(pref),
                        ),
                      ),

                      // Theme Mode
                      _SettingSection(
                        label: sMsg.themeModeLabel,
                        child: VlSegmentedControl<VlThemePreference>(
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
                      ),

                      // Accent Swap
                      _SettingSection(
                        label: sMsg.accentSwapLabel,
                        child: VlSegmentedControl<VlAccentScheme>(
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
                          onSelectWithOrigin: (acc, origin) =>
                              ctrl.theme.setAccentScheme(acc, origin: origin),
                          onChanged: (_) {},
                        ),
                      ),

                      // Palette Picker (Monet & Pride)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: t.dividerHairline),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 13),
                            child: VlPalettePicker(
                              themeController: ctrl.theme,
                              locale: loc,
                              compact: true,
                            ),
                          ),
                        ),
                      ),

                      // Weight (kg)
                      _SettingSection(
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

                      // Journal Library Visibility Toggle
                      _SettingSection(
                        label: sMsg.journalLibraryLabel,
                        child: VlSwitch(
                          value: ctrl.prefs.showJournalDrugs,
                          label: sMsg.showJournalLabel,
                          onChanged: (next) async {
                            if (!next) {
                              ctrl.prefs.setShowJournalDrugs(false);
                              return;
                            }
                            final ok = await showJournalDisclaimerDialog(
                              context,
                              ctrl,
                              requireAcceptance: true,
                            );
                            if (ok) {
                              ctrl.prefs.setShowJournalDrugs(true);
                            }
                          },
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
                                    onPressed: () => _testNotification(ctrl),
                                    child: Text(sMsg.notifTestBtn),
                                  ),
                                ],
                              ),
                              if (_bridge.supportsTrayResidency) ...[
                                const SizedBox(height: 10),
                                VlSwitch(
                                  value: ctrl.prefs.minimizeToTray,
                                  label: sMsg.windowsTrayLabel,
                                  onChanged: (next) {
                                    ctrl.prefs.setMinimizeToTray(next);
                                    _bridge.setMinimizeToTray(next);
                                  },
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  sMsg.windowsTrayHint,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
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
                                    fontSize: scale.fontXs,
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

                      // Local Directory Sync (native desktop)
                      if (_bridge.supportsFolderSync)
                        _SettingSection(
                          label: sMsg.dirSyncLabel,
                          meta: _folderName != null
                              ? (_folderGranted
                                    ? sMsg.dirGranted
                                    : sMsg.dirPending)
                              : 'Native',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.morph,
                                icon: 'folder-open',
                                onPressed: () => _pickFolder(ctrl),
                                child: Text(sMsg.dirPickBtn),
                              ),
                              if (_folderName != null && !_folderGranted) ...[
                                const SizedBox(height: 6),
                                VlButton(
                                  variant: VlButtonVariant.neutral,
                                  shape: VlButtonShape.morph,
                                  onPressed: () =>
                                      _pickFolder(ctrl, reauth: true),
                                  child: Text(sMsg.dirReauthBtn),
                                ),
                              ],
                              if (_folderName != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  sMsg.dirPathPrefix(_folderName!),
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                      // JSON Data Backup
                      _SettingSection(
                        label: sMsg.backupLabel,
                        child: Row(
                          children: [
                            Expanded(
                              child: VlButton(
                                variant: VlButtonVariant.primary,
                                shape: VlButtonShape.morph,
                                icon: 'download',
                                disabled: _exporting,
                                onPressed: () => _doExport(context, ctrl),
                                child: Text(
                                  _exporting ? sMsg.exporting : sMsg.exportBtn,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: VlButton(
                                variant: VlButtonVariant.neutral,
                                shape: VlButtonShape.morph,
                                icon: 'upload',
                                disabled: _importing,
                                onPressed: () =>
                                    _openImportDialog(context, ctrl),
                                child: Text(
                                  _importing ? sMsg.importing : sMsg.importBtn,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_syncMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _syncMessage,
                            style: TextStyle(
                              color: t.primary.text,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),

                      // Clear All Doses
                      _SettingSection(
                        label: sMsg.clearAllLabel,
                        meta: sMsg.clearAllCount(ctrl.engine.doses.length),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_confirmClearAll)
                              Row(
                                children: [
                                  Expanded(
                                    child: VlButton(
                                      variant: VlButtonVariant.neutral,
                                      shape: VlButtonShape.morph,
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
                                fontSize: scale.fontXs,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Reset Split Layout (Desktop & Dual)
                      if (!ctrl.workbench.isMobile)
                        _SettingSection(
                          label: ctrl.workbench.isDual
                              ? sMsg.splitDualLabel
                              : sMsg.splitDesktopLabel,
                          child: VlButton(
                            variant: VlButtonVariant.secondary,
                            shape: VlButtonShape.morph,
                            block: true,
                            icon: 'reset',
                            onPressed: ctrl.workbench.resetSplitLayout,
                            child: Text(
                              ctrl.workbench.isDual
                                  ? sMsg.resetDualBtn
                                  : sMsg.resetDesktopBtn,
                            ),
                          ),
                        ),

                      // Credits Summary
                      _SettingSection(
                        label: sMsg.creditsLabel,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: t.bgActivity,
                                border: Border(
                                  left: BorderSide(
                                    color: t.secondary.base,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sMsg.creditsDataRow,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    sMsg.creditsDataVal,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: scale.fontXs,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    sMsg.creditsStackRow,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    sMsg.creditsStackVal,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: scale.fontXs,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            VlButton(
                              variant: VlButtonVariant.secondary,
                              shape: VlButtonShape.morph,
                              block: true,
                              icon: 'book',
                              onPressed: () =>
                                  ctrl.workbench.openCreditsTab(loc),
                              child: Text(sMsg.viewCreditsBtn),
                            ),
                          ],
                        ),
                      ),

                      // Disclaimers & Emergency Safety
                      _SettingSection(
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
      final jsonStr = ctrl.engine.exportAllDataJson();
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
    } catch (_) {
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
    try {
      final stats = await ctrl.engine.importAllDataJson(text);
      if (!mounted) return;
      setState(
        () => _syncMessage = sMsg.toasts.importedStats(
          stats.doses,
          stats.drugs,
          stats.labs,
        ),
      );
      ctrl.toast.show(
        sMsg.toasts.importedStats(stats.doses, stats.drugs, stats.labs),
        tone: VlToastTone.success,
      );
    } catch (e) {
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
    final textCtrl = TextEditingController();
    await showVlDialog<void>(
      context: context,
      title: sMsg.importPasteTitle,
      description: sMsg.importPasteHint,
      builder: (_) => VlTextarea(
        controller: textCtrl,
        minLines: 6,
        maxLines: 10,
        placeholder: '{"meta": {"version": 2}, "events": [...]}',
      ),
      footerBuilder: (dlgCtx) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(sMsg.cancelBtn),
          ),
          const SizedBox(width: 8),
          VlButton(
            variant: VlButtonVariant.primary,
            onPressed: () async {
              if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
              await _importText(ctrl, textCtrl.text);
            },
            child: Text(sMsg.importBtn),
          ),
        ],
      ),
    );
    textCtrl.dispose();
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
    } catch (e) {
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

class _SettingSection extends StatelessWidget {
  const _SettingSection({
    this.first = false,
    required this.label,
    this.meta,
    required this.child,
  });

  final bool first;
  final String label;
  final String? meta;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: EdgeInsets.only(top: first ? 6 : 13, bottom: 13),
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: t.dividerHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (meta != null)
                Flexible(
                  child: Text(
                    meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontSm,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
