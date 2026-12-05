import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

/// Opens the desktop Ctrl/Cmd+K global command & substance quick-search modal.
Future<void> showValenceCommandPalette(
  BuildContext context,
  ValenceAppController ctrl,
) {
  unawaited(ctrl.preloadDeferredJournalData());
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (dlgCtx) => _ValenceCommandPaletteDialog(controller: ctrl),
  );
}

class _PaletteCommand {
  const _PaletteCommand({
    required this.id,
    required this.icon,
    required this.title,
    required this.searchTerms,
    this.shortcut,
    required this.onRun,
  });

  final String id;
  final String icon;
  final String title;
  final String searchTerms;
  final String? shortcut;
  final VoidCallback onRun;
}

class _ValenceCommandPaletteDialog extends StatefulWidget {
  const _ValenceCommandPaletteDialog({required this.controller});

  final ValenceAppController controller;

  @override
  State<_ValenceCommandPaletteDialog> createState() =>
      _ValenceCommandPaletteDialogState();
}

class _ValenceCommandPaletteDialogState
    extends State<_ValenceCommandPaletteDialog> {
  final TextEditingController _queryCtrl = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  int _selectedIdx = 0;

  @override
  void initState() {
    super.initState();
    _queryCtrl.addListener(_onQueryChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  void _onQueryChanged() {
    setState(() => _selectedIdx = 0);
  }

  @override
  void dispose() {
    _queryCtrl.removeListener(_onQueryChanged);
    _queryCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  List<_PaletteCommand> _buildQuickActions(
    ValenceAppController ctrl,
    VlLocale loc,
    WorkflowMessages wf,
  ) {
    final wb = ctrl.workbench;
    return [
      _PaletteCommand(
        id: 'log-dose',
        icon: 'plus',
        title: wf.cmdLogDose,
        searchTerms: 'dose log add 记药 用药 记录 服用',
        shortcut: 'Ctrl+N',
        onRun: () => wb.openAddDoseTab(locale: loc),
      ),
      _PaletteCommand(
        id: 'new-plan',
        icon: 'calendar',
        title: wf.cmdNewPlan,
        searchTerms: 'plan schedule 方案 计划 プラン',
        onRun: () => wb.startNewPlan(loc),
      ),
      _PaletteCommand(
        id: 'add-lab',
        icon: 'flask',
        title: wf.cmdAddLab,
        searchTerms: 'lab blood calibration 血检 化验 校准 検査',
        onRun: () => wb.openLabSheet(locale: loc),
      ),
      _PaletteCommand(
        id: 'ddi-lookup',
        icon: 'shield-alert',
        title: wf.cmdCheckDdi,
        searchTerms: 'ddi interaction risk 相互作用 联用 交互作用',
        onRun: () => wb.openDdiLookupTab(loc),
      ),
      _PaletteCommand(
        id: 'settings',
        icon: 'settings',
        title: wf.cmdOpenSettings,
        searchTerms: 'settings backup theme 设置 备份 設定',
        onRun: () => wb.openSettingsPage(loc),
      ),
    ];
  }

  void _runAndClose(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final wf = ctrl.messages.workflow;
        final q = _queryCtrl.text.trim().toLowerCase();

        final allActions = _buildQuickActions(ctrl, loc, wf);
        final actions = q.isEmpty
            ? allActions
            : [
                for (final a in allActions)
                  if (a.title.toLowerCase().contains(q) ||
                      a.searchTerms.toLowerCase().contains(q))
                    a,
              ];

        final drugs = <DrugRecord>[];
        for (final d in ctrl.engine.allDrugs) {
          if (!ctrl.isDrugVisible(d)) continue;
          if (q.isNotEmpty && !ctrl.engine.matchesDrugQuery(d, q)) continue;
          drugs.add(d);
          if (drugs.length >= (q.isEmpty ? 12 : 40)) break;
        }

        final totalCount = actions.length + drugs.length;
        final clampedIdx = totalCount == 0
            ? 0
            : _selectedIdx.clamp(0, totalCount - 1);

        void activateSelected() {
          if (totalCount == 0) return;
          if (clampedIdx < actions.length) {
            _runAndClose(actions[clampedIdx].onRun);
          } else {
            final drug = drugs[clampedIdx - actions.length];
            _runAndClose(() => ctrl.workbench.openDrugDetailTab(drug, loc));
          }
        }

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
            const SingleActivator(LogicalKeyboardKey.arrowDown): () {
              if (totalCount == 0) return;
              setState(() => _selectedIdx = (clampedIdx + 1) % totalCount);
            },
            const SingleActivator(LogicalKeyboardKey.arrowUp): () {
              if (totalCount == 0) return;
              setState(
                () => _selectedIdx =
                    (clampedIdx - 1 + totalCount) % totalCount,
              );
            },
            const SingleActivator(LogicalKeyboardKey.enter): activateSelected,
          },
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 48,
            ),
            child: Semantics(
              label: wf.commandPaletteTitle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 560,
                  maxHeight: 520,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: t.bgElevated,
                    border: Border.all(color: t.dividerStrong),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                        child: VlInput(
                          key: const ValueKey('command-palette-input'),
                          controller: _queryCtrl,
                          focusNode: _inputFocus,
                          prefixIcon: 'search',
                          placeholder: wf.commandPlaceholder,
                          clearable: true,
                          onSubmitted: (_) => activateSelected(),
                        ),
                      ),
                      const VlDivider(),
                      Flexible(
                        child: totalCount == 0
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 28,
                                ),
                                child: Text(
                                  wf.commandNoResults,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontSm,
                                  ),
                                ),
                              )
                            : ListView(
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                children: [
                                  if (actions.isNotEmpty) ...[
                                    _SectionLabel(wf.commandActionsSection),
                                    for (var i = 0; i < actions.length; i++)
                                      _ActionRow(
                                        command: actions[i],
                                        selected: i == clampedIdx,
                                        onTap: () =>
                                            _runAndClose(actions[i].onRun),
                                      ),
                                  ],
                                  if (drugs.isNotEmpty) ...[
                                    _SectionLabel(wf.commandSubstancesSection),
                                    for (var i = 0; i < drugs.length; i++)
                                      _DrugRow(
                                        drug: drugs[i],
                                        locale: loc,
                                        wf: wf,
                                        selected:
                                            actions.length + i == clampedIdx,
                                        onInspect: () => _runAndClose(
                                          () => ctrl.workbench
                                              .openDrugDetailTab(drugs[i], loc),
                                        ),
                                        onLogDose: () => _runAndClose(
                                          () => ctrl.workbench.openAddDoseTab(
                                            presetDrugId: drugs[i].drugId,
                                            locale: loc,
                                          ),
                                        ),
                                        onCheckDdi:
                                            drugs[i].ddiClass != null &&
                                                drugs[i].ddiClass!.isNotEmpty
                                            ? () => _runAndClose(
                                                () => ctrl.workbench
                                                    .openDdiLookupTab(loc),
                                              )
                                            : null,
                                      ),
                                  ],
                                ],
                              ),
                      ),
                      const VlDivider(),
                      Container(
                        color: t.bgSurface,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          wf.commandFooterHint,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontXs,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Text(
        title,
        style: TextStyle(
          color: t.textMuted,
          fontSize: scale.fontXs,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.command,
    required this.selected,
    required this.onTap,
  });

  final _PaletteCommand command;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return InkWell(
      key: ValueKey('cmd-action-${command.id}'),
      onTap: onTap,
      child: Container(
        color: selected ? t.primary.soft : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            VlIcon(
              command.icon,
              size: 14,
              color: selected ? t.primary.text : t.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                command.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (command.shortcut != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: t.bgChip,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Text(
                  command.shortcut!,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DrugRow extends StatelessWidget {
  const _DrugRow({
    required this.drug,
    required this.locale,
    required this.wf,
    required this.selected,
    required this.onInspect,
    required this.onLogDose,
    this.onCheckDdi,
  });

  final DrugRecord drug;
  final VlLocale locale;
  final WorkflowMessages wf;
  final bool selected;
  final VoidCallback onInspect;
  final VoidCallback onLogDose;
  final VoidCallback? onCheckDdi;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final primary = getDrugPrimaryName(drug, locale);
    final secondary = getDrugSecondaryName(drug, locale);
    return InkWell(
      key: ValueKey('cmd-drug-${drug.drugId}'),
      onTap: onInspect,
      child: Container(
        color: selected ? t.primary.soft : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            VlIcon(
              'flask',
              size: 14,
              color: selected ? t.primary.text : t.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    primary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (secondary.isNotEmpty)
                    Text(
                      secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            VlButton(
              key: ValueKey('cmd-drug-log-${drug.drugId}'),
              size: VlButtonSize.sm,
              variant: VlButtonVariant.primary,
              shape: VlButtonShape.morph,
              icon: 'plus',
              onPressed: onLogDose,
              child: Text(wf.cmdLogDoseAction),
            ),
            if (onCheckDdi != null) ...[
              const SizedBox(width: 6),
              VlButton(
                size: VlButtonSize.sm,
                variant: VlButtonVariant.neutral,
                shape: VlButtonShape.morph,
                onPressed: onCheckDdi,
                child: Text(wf.cmdCheckDdiAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
