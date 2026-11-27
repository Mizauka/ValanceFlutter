import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';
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
  late NotificationPermissionState _notificationState;
  String? _folderName;
  bool _folderGranted = false;
  bool _exporting = false;
  bool _importing = false;
  String _syncMessage = '';

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(text: '60');
    _notificationState = _bridge.notificationState;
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

        final activeHex = colorToHex(t.bgBase);

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.hideHeader)
                PanelHeader(title: sMsg.title, badge: 'PREFERENCES'),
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
                        meta: sMsg.languageSub,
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
                        meta: activeHex,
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
                          onChanged: (pref) =>
                              ctrl.theme.setThemePreference(pref),
                        ),
                      ),

                      // Accent Swap
                      _SettingSection(
                        label: sMsg.accentSwapLabel,
                        meta: ctrl.theme.accentScheme == VlAccentScheme.standard
                            ? sMsg.accentPairDefault
                            : sMsg.accentPairSwapped,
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
                          onChanged: (acc) => ctrl.theme.setAccentScheme(acc),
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
                        meta: sMsg.weightMeta,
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
                              shape: VlButtonShape.rect,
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
                          onChanged: ctrl.prefs.setShowJournalDrugs,
                        ),
                      ),

                      // PWA & Medication Reminder Notifications
                      _SettingSection(
                        label: sMsg.pwaTitle,
                        meta: !_bridge.supportsNotifications
                            ? sMsg.pwaNeedInstall
                            : switch (_notificationState) {
                                NotificationPermissionState.granted =>
                                  sMsg.pwaGranted,
                                NotificationPermissionState.denied =>
                                  sMsg.pwaDenied,
                                _ => sMsg.pwaOff,
                              },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: VlButton(
                                    variant: VlButtonVariant.primary,
                                    shape: VlButtonShape.rect,
                                    icon: 'bell',
                                    onPressed: () =>
                                        _requestNotifications(ctrl),
                                    child: Text(
                                      _notificationState ==
                                              NotificationPermissionState.granted
                                          ? sMsg.pwaEnabledBtn
                                          : sMsg.pwaEnableBtn,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: VlButton(
                                    variant: VlButtonVariant.secondary,
                                    shape: VlButtonShape.rect,
                                    onPressed: () => _testNotification(ctrl),
                                    child: Text(sMsg.pwaTestBtn),
                                  ),
                                ),
                              ],
                            ),
                            if (_bridge.canInstallPwa) ...[
                              const SizedBox(height: 6),
                              VlButton(
                                variant: VlButtonVariant.neutral,
                                shape: VlButtonShape.rect,
                                icon: 'download',
                                onPressed: () => _installPwa(ctrl),
                                child: Text(sMsg.pwaInstallBtn),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              _bridge.isStandalone
                                  ? sMsg.pwaStandaloneHint
                                  : _bridge.isIOS
                                  ? sMsg.pwaIosHint
                                  : sMsg.pwaDesktopHint,
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Local Directory Sync (desktop / Chromium)
                      if (_bridge.supportsFolderSync)
                        _SettingSection(
                          label: sMsg.dirSyncLabel,
                          meta: _folderName != null
                              ? (_folderGranted
                                    ? sMsg.dirGranted
                                    : sMsg.dirPending)
                              : 'OPFS',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VlButton(
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.rect,
                                icon: 'folder-open',
                                onPressed: () => _pickFolder(ctrl),
                                child: Text(sMsg.dirPickBtn),
                              ),
                              if (_folderName != null && !_folderGranted) ...[
                                const SizedBox(height: 6),
                                VlButton(
                                  variant: VlButtonVariant.neutral,
                                  shape: VlButtonShape.rect,
                                  onPressed: () => _pickFolder(ctrl, reauth: true),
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
                        meta: sMsg.backupMeta,
                        child: Row(
                          children: [
                            Expanded(
                              child: VlButton(
                                variant: VlButtonVariant.primary,
                                shape: VlButtonShape.rect,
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
                                shape: VlButtonShape.rect,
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
                                      shape: VlButtonShape.rect,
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
                                      shape: VlButtonShape.rect,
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
                                shape: VlButtonShape.rect,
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
                          meta: sMsg.splitMeta,
                          child: VlButton(
                            variant: VlButtonVariant.secondary,
                            shape: VlButtonShape.rect,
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
                        meta: sMsg.creditsMeta,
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
                              shape: VlButtonShape.rect,
                              block: true,
                              icon: 'book',
                              onPressed: () =>
                                  ctrl.workbench.openCreditsTab(loc),
                              child: Text(sMsg.viewCreditsBtn),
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
        ctrl.toast.show(
          sMsg.exportCopiedToast,
          tone: VlToastTone.success,
        );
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

  Future<void> _importText(
    ValenceAppController ctrl,
    String text,
  ) async {
    final sMsg = ctrl.messages.settings;
    try {
      final stats = await ctrl.engine.importAllDataJson(text);
      if (!mounted) return;
      setState(() => _syncMessage =
          sMsg.toasts.importedStats(stats.doses, stats.drugs, stats.labs));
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

  Future<void> _requestNotifications(ValenceAppController ctrl) async {
    final tr = ctrl.messages.settings.toasts;
    if (!_bridge.supportsNotifications) {
      ctrl.toast.show(tr.notifUnsupported, tone: VlToastTone.error);
      return;
    }
    final state = await _bridge.requestNotificationPermission();
    if (!mounted) return;
    setState(() => _notificationState = state);
    if (state == NotificationPermissionState.granted) {
      ctrl.toast.show(tr.notifGranted, tone: VlToastTone.success);
    } else if (state == NotificationPermissionState.denied) {
      ctrl.toast.show(tr.notifDenied, tone: VlToastTone.error);
    }
  }

  Future<void> _testNotification(ValenceAppController ctrl) async {
    final tr = ctrl.messages.settings.toasts;
    var state = _notificationState;
    if (state != NotificationPermissionState.granted) {
      if (!_bridge.supportsNotifications) {
        ctrl.toast.show(tr.notifUnsupported, tone: VlToastTone.error);
        return;
      }
      state = await _bridge.requestNotificationPermission();
      if (!mounted) return;
      setState(() => _notificationState = state);
      if (state != NotificationPermissionState.granted) {
        ctrl.toast.show(tr.notifDenied, tone: VlToastTone.error);
        return;
      }
    }
    final ok = await _bridge.showNotification(
      title: tr.notifTestTitle,
      body: tr.notifTestBody,
      tag: 'valence-test-notification',
    );
    if (!mounted) return;
    ctrl.toast.show(
      ok ? tr.notifTestSent : tr.notifTestFailed,
      tone: ok ? VlToastTone.success : VlToastTone.error,
    );
  }

  Future<void> _installPwa(ValenceAppController ctrl) async {
    final ok = await _bridge.promptInstall();
    if (!mounted) return;
    ctrl.toast.show(
      ok
          ? ctrl.messages.settings.toasts.installAccepted
          : ctrl.messages.settings.toasts.notifTestFailed,
      tone: ok ? VlToastTone.success : VlToastTone.error,
    );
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
