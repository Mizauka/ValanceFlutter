import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../i18n/i18n.dart';
import '../services/window_bridge.dart';
import '../state/app_scope.dart';
import '../state/workbench_store.dart';
import 'panels/dose_history_panel.dart';
import 'panels/drug_library_panel.dart';
import 'panels/plan_list_panel.dart';
import 'panels/right_panel.dart';
import 'panels/settings_panel.dart';
import 'panels/substance_colors_panel.dart';
import 'views/credits_view.dart';
import 'views/curve_workspace.dart';
import 'views/custom_drug_view.dart';
import 'views/dose_edit_view.dart';
import 'views/dose_form_view.dart';
import 'views/drug_detail_view.dart';
import 'views/help_view.dart';
import 'views/lab_form_view.dart';
import 'views/plan_editor_view.dart';
import 'widgets/disclaimer_dialogs.dart';

class ValenceShell extends StatefulWidget {
  const ValenceShell({super.key});

  @override
  State<ValenceShell> createState() => _ValenceShellState();
}

class _ValenceShellState extends State<ValenceShell> {
  double? _syncedViewportW;
  bool _sheetFull = false;
  MobileSheetState? _lastMobileSheet;
  MobileSheetKind? _lastSheetKind;
  bool _startupDisclaimerPrompted = false;
  Timer? _ddiTicker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = ValenceScope.of(context);
    _ddiTicker ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) {
        if (mounted) ctrl.engine.refreshActiveDdiWarnings();
      },
    );
    if (!_startupDisclaimerPrompted && !ctrl.prefs.disclaimerAccepted) {
      _startupDisclaimerPrompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ctrl.prefs.disclaimerAccepted) return;
        unawaited(
          showGeneralDisclaimerDialog(
            context,
            ctrl,
            requireAcceptance: true,
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _ddiTicker?.cancel();
    super.dispose();
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }

  void _syncViewport(WorkbenchStore wb, double width) {
    if (_syncedViewportW != null && (_syncedViewportW! - width).abs() <= 0.5) {
      return;
    }
    _syncedViewportW = width;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      wb.updateViewportWidth(width);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          _syncViewport(ctrl.workbench, w);

          final scale = VlScaleMetrics.fromWidth(w);
          final tier = scale.tier;
          final isMobile = tier == ViewportTier.phone;
          final isDual = tier == ViewportTier.dual;

          final imeBottom = MediaQuery.viewInsetsOf(context).bottom;
          final keyboardOpen = isMobile && imeBottom > 0;

          return RepaintBoundary(
            child: VlScaleScope(
              scale: scale,
              child: ListenableBuilder(
                listenable: ctrl.workbench,
                builder: (context, _) {
                  final wb = ctrl.workbench;
                  final activeSheet = wb.mobileSheet;
                  if (activeSheet != null) {
                    _lastMobileSheet = activeSheet;
                    if (activeSheet.kind != _lastSheetKind) {
                      _lastSheetKind = activeSheet.kind;
                      _sheetFull = false;
                    }
                  } else {
                    _lastSheetKind = null;
                  }

                  final leftShown = isDual
                      ? wb.dualSide == DualActiveSide.left
                      : wb.leftVisible;
                  final rightShown = isDual
                      ? wb.dualSide == DualActiveSide.right
                      : wb.rightVisible;

                  final shell = Stack(
                    fit: StackFit.expand,
                    children: [
                      VlWorkbenchShell(
                        isMobile: isMobile,
                        mobileDrawerOpen: wb.mobileDrawerOpen,
                        mobileDrawerDisabled:
                            wb.mobileSheet != null ||
                            wb.mobileDockDetent != VlDockDetent.docked,
                        onMobileDrawerChanged: (open) {
                          if (!open) _dismissKeyboard();
                          wb.setMobileDrawerOpen(open);
                        },
                        dualMode: isDual,
                        leftVisible: leftShown,
                        rightVisible: rightShown,
                        leftWidth: wb.leftWidth,
                        rightWidth: wb.rightWidth,
                        dualSideRatio: wb.dualSideRatio,
                        onLeftWidthChanged: wb.setLeftWidth,
                        onRightWidthChanged: wb.setRightWidth,
                        onDualSideRatioChanged: wb.setDualSideRatio,
                        titlebar: _ShellTitleBar(
                          isMobile: isMobile,
                          isDual: isDual,
                          leftShown: leftShown,
                          rightShown: rightShown,
                        ),
                        activity: isMobile
                            ? null
                            : _ShellActivityBar(
                                mobile: false,
                                activeVisible: leftShown,
                              ),
                        left: isMobile
                            ? null
                            : VlTransitionSwitcher(
                                activeKey: wb.activitySection.name,
                                preset: VlTransitionPreset.slideFadeV,
                                direction: wb.activityDirection,
                                child: _buildLeftSidebar(ctrl),
                              ),
                        center: isMobile
                            ? _buildMobileCenter(context, ctrl, imeBottom)
                            : _buildDesktopCenter(context, ctrl),
                        right: isMobile ? null : const RightPanel(),
                        statusbar: isMobile ? null : const _ShellStatusBar(),
                        mobileDrawer: isMobile
                            ? _buildMobileDrawer(context, ctrl, imeBottom)
                            : null,
                        mobileDock: isMobile
                            ? _buildMobileDock(context, ctrl)
                            : null,
                        mobileOverlay: isMobile
                            ? _buildMobileSheet(context, ctrl)
                            : null,
                      ),
                      VlToastOverlay(
                        controller: ctrl.toast,
                        bottomOffset: isMobile
                            ? (imeBottom > 0
                                  ? imeBottom + 16
                                  : VlDockSheet.dockedClearance(
                                      context,
                                      extraGap: 10.0,
                                    ))
                            : 38,
                      ),
                    ],
                  );

                  final hasMobileOverlay =
                      isMobile &&
                      (wb.mobileSheet != null ||
                          wb.mobileDrawerOpen ||
                          wb.mobileDockDetent != VlDockDetent.docked);
                  final body = CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        control: true,
                      ): wb.toggleLeftPanel,
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        control: true,
                        shift: true,
                      ): wb.toggleRightPanel,
                      const SingleActivator(LogicalKeyboardKey.escape): () {
                        if (!isMobile) return;
                        if (MediaQuery.viewInsetsOf(context).bottom > 0) {
                          _dismissKeyboard();
                          return;
                        }
                        _dismissKeyboard();
                        if (wb.mobileSheet != null) {
                          wb.closeMobileSheet();
                        } else if (wb.mobileDockDetent != VlDockDetent.docked) {
                          wb.setMobileDockDetent(VlDockDetent.docked);
                        } else if (wb.mobileDrawerOpen) {
                          wb.setMobileDrawerOpen(false);
                        }
                      },
                    },
                    child: shell,
                  );
                  return PopScope(
                    canPop: !(hasMobileOverlay || keyboardOpen),
                    onPopInvokedWithResult: (didPop, _) {
                      if (didPop || !isMobile) return;
                      if (MediaQuery.viewInsetsOf(context).bottom > 0) {
                        _dismissKeyboard();
                        return;
                      }
                      _dismissKeyboard();
                      if (wb.mobileSheet != null) {
                        wb.closeMobileSheet();
                      } else if (wb.mobileDockDetent != VlDockDetent.docked) {
                        wb.setMobileDockDetent(VlDockDetent.docked);
                      } else if (wb.mobileDrawerOpen) {
                        wb.setMobileDrawerOpen(false);
                      }
                    },
                    child: body,
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLeftSidebar(ValenceAppController ctrl) {
    final wb = ctrl.workbench;
    final loc = ctrl.locale.locale;
    switch (wb.activitySection) {
      case ActivitySection.history:
        return const DoseHistoryPanel();
      case ActivitySection.library:
        return const DrugLibraryPanel();
      case ActivitySection.plans:
        return PlanListPanel(
          onStartNewPlan: () => wb.startNewPlan(loc),
          onEditPlan: (p) => wb.startEditPlan(p, loc),
        );
      case ActivitySection.colors:
        return const SubstanceColorsPanel();
      case ActivitySection.help:
        return const HelpView(inSidebar: true);
      case ActivitySection.credits:
        return const CreditsView(inSidebar: true);
      case ActivitySection.settings:
        return const SettingsPanel();
    }
  }

  Widget _buildDesktopCenter(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final wb = ctrl.workbench;
    final tabs = wb.openTabs;
    final activeId = wb.activeTabId;

    return Container(
      color: t.bgBase,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([ctrl.locale, ctrl.engine]),
            builder: (context, _) {
              final msg = ctrl.messages;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VlTabBar(
                    tabs: [
                      for (final tab in tabs)
                        VlTabItem(
                          id: tab.id,
                          title: _localizedTabTitle(tab, ctrl),
                          subtitle: tab.subtitle,
                          icon: _tabIcon(tab.kind),
                          secondaryTone:
                              tab.kind == WorkspaceTabKind.drugDetail ||
                              tab.kind == WorkspaceTabKind.planEditor,
                          pinned: tab.pinned,
                        ),
                    ],
                    activeId: activeId,
                    onSelect: wb.selectTab,
                    onClose: wb.closeTab,
                    actions: tabs.length > 1
                        ? Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: VlButton(
                              size: VlButtonSize.xs,
                              variant: VlButtonVariant.neutral,
                              shape: VlButtonShape.pill,
                              onPressed: () => wb.closeOtherTabs(activeId),
                              child: Text(msg.tabBar.cleanTabs),
                            ),
                          )
                        : null,
                  ),
                  if (ctrl.engine.error != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: t.danger.soft,
                        border: Border(
                          bottom: BorderSide(color: t.danger.base),
                        ),
                      ),
                      child: Text(
                        '${msg.errors.engineInitPrefix}${ctrl.engine.error}',
                        style: TextStyle(
                          color: t.danger.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final tab in tabs)
                  _AnimatedTabLayer(
                    key: ValueKey('ws-tab-${tab.id}'),
                    active: tab.id == activeId,
                    child: VlScrollArea(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: _buildWorkspaceBody(
                            ctrl,
                            tab,
                            isMobile: false,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceBody(
    ValenceAppController ctrl,
    WorkspaceTab active, {
    required bool isMobile,
  }) {
    final wb = ctrl.workbench;
    switch (active.kind) {
      case WorkspaceTabKind.curve:
        return const CurveWorkspace();
      case WorkspaceTabKind.addDose:
        return const DoseFormView();
      case WorkspaceTabKind.drugDetail:
        return DrugDetailView(
          key: ValueKey(active.id),
          drugId: active.drugId ?? '',
        );
      case WorkspaceTabKind.planEditor:
        final plan = wb.editingPlan ?? _fallbackEmptyPlan();
        return PlanEditorView(
          key: ValueKey('plan-${plan.id}'),
          inSheet: isMobile,
          initialPlan: plan,
          isEditingExisting: wb.editingPlanIsExisting,
          onDone: () {
            if (isMobile) {
              wb.closeMobileSheet();
            } else {
              wb.closeTab('plan-editor');
            }
          },
        );
      case WorkspaceTabKind.credits:
        return const CreditsView();
      case WorkspaceTabKind.help:
        return const HelpView();
      case WorkspaceTabKind.customDrug:
        return const CustomDrugView();
    }
  }

  Plan _fallbackEmptyPlan() {
    final nowIso = DateTime.now().toIso8601String();
    return Plan(
      id: generateUuid(),
      name: '',
      description: '',
      createdAt: nowIso,
      updatedAt: nowIso,
      drugId: '',
      drugName: '',
      route: 'oral',
      doseUnit: 'mg',
      weekdays: const [1, 2, 3, 4, 5, 6, 7],
      slots: const [],
      reminderEnabled: false,
    );
  }

  Widget _buildMobileDrawer(
    BuildContext context,
    ValenceAppController ctrl,
    double imeBottom,
  ) {
    final t = context.vl;
    final wb = ctrl.workbench;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final drawerIme = math.max(0.0, imeBottom - safeBottom);

    Widget content;
    switch (wb.mobileDrawerSection) {
      case MobileDrawerSection.library:
        content = const DrugLibraryPanel();
      case MobileDrawerSection.colors:
        content = const SubstanceColorsPanel();
      case MobileDrawerSection.credits:
        content = const CreditsView(inSidebar: true);
      case MobileDrawerSection.settings:
        content = const SettingsPanel();
    }

    return ColoredBox(
      color: t.bgSurface,
      child: SafeArea(
        bottom: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _ShellActivityBar(mobile: true, activeVisible: true),
            Expanded(
              child: Container(
                color: t.bgSurface,
                child: Padding(
                  padding: EdgeInsets.only(bottom: drawerIme),
                  child: VlTransitionSwitcher(
                    activeKey: wb.mobileDrawerSection.name,
                    preset: VlTransitionPreset.slideFadeV,
                    direction: wb.mobileDrawerDirection,
                    child: content,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileCenter(
    BuildContext context,
    ValenceAppController ctrl,
    double imeBottom,
  ) {
    final t = context.vl;
    final wb = ctrl.workbench;
    final centerIme =
        (wb.mobileSheet == null &&
            wb.mobileDockDetent == VlDockDetent.docked &&
            !wb.mobileDrawerOpen)
        ? imeBottom
        : 0.0;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.locale, ctrl.engine]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final dockBottomPad = VlDockSheet.dockedClearance(context);

        final pager = VlSnapPager(
          activeId: wb.mobileTab.name,
          fade: true,
          pages: [
            VlSnapPage(
              id: MobileTab.curve.name,
              child: VlScrollArea(
                padding: EdgeInsets.fromLTRB(12, 12, 12, dockBottomPad),
                child: const CurveWorkspace(),
              ),
            ),
            VlSnapPage(
              id: MobileTab.records.name,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        bottom: BorderSide(color: t.dividerHairline),
                      ),
                    ),
                    child: VlSegmentedControl<MobileRecordsSubTab>(
                      value: wb.mobileRecordsSubTab,
                      fullWidth: true,
                      surface: VlSegmentSurface.activity,
                      options: [
                        VlSegmentOption(
                          value: MobileRecordsSubTab.history,
                          label: msg.nav.mobileSubTabs.history,
                        ),
                        VlSegmentOption(
                          value: MobileRecordsSubTab.plans,
                          label: msg.nav.mobileSubTabs.plans,
                        ),
                      ],
                      onChanged: wb.setMobileRecordsSubTab,
                    ),
                  ),
                  Expanded(
                    child: VlSnapPager(
                      activeId: wb.mobileRecordsSubTab.name,
                      pages: [
                        VlSnapPage(
                          id: MobileRecordsSubTab.history.name,
                          child: const DoseHistoryPanel(hideHeader: true),
                        ),
                        VlSnapPage(
                          id: MobileRecordsSubTab.plans.name,
                          child: PlanListPanel(
                            hideHeader: true,
                            onStartNewPlan: () => wb.startNewPlan(loc),
                            onEditPlan: (p) => wb.startEditPlan(p, loc),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            VlSnapPage(
              id: MobileTab.calibration.name,
              child: const RightPanel(hideHeader: true, calibrationOnly: true),
            ),
            VlSnapPage(
              id: MobileTab.help.name,
              child: VlScrollArea(
                padding: EdgeInsets.fromLTRB(12, 12, 12, dockBottomPad),
                child: const HelpView(),
              ),
            ),
          ],
        );

        final body = ctrl.engine.error == null
            ? pager
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: t.danger.soft,
                      border: Border(bottom: BorderSide(color: t.danger.base)),
                    ),
                    child: Text(
                      '${msg.errors.engineInitPrefix}${ctrl.engine.error}',
                      style: TextStyle(
                        color: t.danger.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(child: pager),
                ],
              );

        return Padding(
          padding: EdgeInsets.only(bottom: centerIme),
          child: body,
        );
      },
    );
  }

  Widget _buildMobileDock(BuildContext context, ValenceAppController ctrl) {
    final wb = ctrl.workbench;
    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final (expandText, fullText, collapseText) = switch (loc) {
          VlLocale.en => ('Expand', 'Full', 'Collapse'),
          VlLocale.zhTW => ('展開', '全螢幕', '收起'),
          VlLocale.ja => ('展開', '全画面', '閉じる'),
          VlLocale.zhCN => ('展开', '全屏', '收起'),
        };

        return VlDockSheet(
          detent: wb.mobileDockDetent,
          onDetentChanged: (next) {
            if (next == VlDockDetent.docked) _dismissKeyboard();
            wb.setMobileDockDetent(next);
          },
          title: msg.doseForm.dockSheetTitle,
          badge: 'DOSE',
          actionIcon: 'plus',
          expandPillText: expandText,
          fullPillText: fullText,
          collapsePillText: collapseText,
          halfRatio: 0.60,
          fullRatio: 0.92,
          navBar: VlBottomDock(
            embedded: true,
            items: [
              VlDockItem(
                id: MobileTab.curve.name,
                icon: 'curve',
                label: msg.nav.mobileDock.curve,
              ),
              VlDockItem(
                id: MobileTab.records.name,
                icon: 'clock',
                label: msg.nav.mobileDock.records,
              ),
              VlDockItem(
                id: MobileTab.calibration.name,
                icon: 'biotech',
                label: msg.nav.mobileDock.calibration,
              ),
              VlDockItem(
                id: MobileTab.help.name,
                icon: 'help-circle',
                label: msg.nav.mobileDock.help,
              ),
            ],
            activeId: wb.mobileTab.name,
            onSelect: (id) {
              _dismissKeyboard();
              for (final t in MobileTab.values) {
                if (t.name == id) {
                  wb.setMobileTab(t);
                  break;
                }
              }
            },
          ),
          child: const VlScrollArea(
            padding: EdgeInsets.fromLTRB(12, 12, 12, 18),
            child: DoseFormView(inSheet: true),
          ),
        );
      },
    );
  }

  Widget _buildMobileSheet(BuildContext context, ValenceAppController ctrl) {
    final wb = ctrl.workbench;
    final sheet = wb.mobileSheet ?? _lastMobileSheet;
    if (sheet == null) return const SizedBox.shrink();

    void closeSheet() {
      _dismissKeyboard();
      wb.closeMobileSheet();
    }

    final msg = ctrl.messages;
    final loc = ctrl.locale.locale;

    String sheetTitle;
    switch (sheet.kind) {
      case MobileSheetKind.addDose:
        sheetTitle = msg.tabs.addDose;
      case MobileSheetKind.editDose:
        sheetTitle = msg.tabs.editDose;
      case MobileSheetKind.editLab:
        sheetTitle = wb.editingLab != null ? msg.tabs.editLab : msg.tabs.addLab;
      case MobileSheetKind.drugDetail:
        sheetTitle = resolveDisplayDrugName(
          sheet.drugId ?? '',
          sheet.title,
          ctrl.engine.allDrugs,
          loc,
        );
      case MobileSheetKind.credits:
        sheetTitle = msg.tabs.creditsMobileTitle;
      case MobileSheetKind.customDrug:
        sheetTitle = wb.editingCustomDrug != null
            ? msg.tabs.customDrugEdit(
                getDrugPrimaryName(wb.editingCustomDrug!, loc),
              )
            : msg.tabs.customDrugNew;
      case MobileSheetKind.planEditor:
        sheetTitle = sheet.title;
    }

    Widget body;
    switch (sheet.kind) {
      case MobileSheetKind.addDose:
        body = const DoseFormView(inSheet: true);
      case MobileSheetKind.editDose:
        body = const DoseEditView(inSheet: true);
      case MobileSheetKind.editLab:
        body = const LabFormView();
      case MobileSheetKind.drugDetail:
        body = DrugDetailView(
          key: ValueKey('sheet-drug-${sheet.drugId ?? ''}'),
          drugId: sheet.drugId ?? '',
        );
      case MobileSheetKind.planEditor:
        final plan = wb.editingPlan ?? _fallbackEmptyPlan();
        body = PlanEditorView(
          key: ValueKey('sheet-plan-${plan.id}'),
          inSheet: true,
          initialPlan: plan,
          isEditingExisting: wb.editingPlanIsExisting,
          onDone: closeSheet,
        );
      case MobileSheetKind.credits:
        body = const CreditsView(inSheet: true);
      case MobileSheetKind.customDrug:
        body = const CustomDrugView(inSheet: true);
    }

    return VlSheet(
      open: wb.mobileSheet != null,
      title: sheetTitle,
      halfRatio: 0.56,
      fullRatio: 0.90,
      expandable: true,
      full: _sheetFull,
      onToggleDetent: () => setState(() => _sheetFull = !_sheetFull),
      onClose: closeSheet,
      onClosed: () {
        if (mounted && wb.mobileSheet == null) {
          setState(() => _lastMobileSheet = null);
        }
      },
      child: VlScrollArea(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        child: body,
      ),
    );
  }
}

class _AnimatedTabLayer extends StatefulWidget {
  const _AnimatedTabLayer({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<_AnimatedTabLayer> createState() => _AnimatedTabLayerState();
}

class _AnimatedTabLayerState extends State<_AnimatedTabLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _parked = false;

  @override
  void initState() {
    super.initState();
    _parked = !widget.active;
    _anim =
        AnimationController(
          vsync: this,
          duration: VlMotion.fadeTabDuration,
          reverseDuration: const Duration(milliseconds: 160),
          value: widget.active ? 1.0 : 0.0,
        )..addStatusListener((status) {
          if (status == AnimationStatus.dismissed &&
              !widget.active &&
              mounted) {
            setState(() => _parked = true);
          }
        });
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      setState(() => _parked = false);
      _anim.forward();
    } else if (!widget.active && oldWidget.active) {
      _anim.reverse();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_parked) {
      return Offstage(
        offstage: true,
        child: TickerMode(enabled: false, child: widget.child),
      );
    }

    return IgnorePointer(
      ignoring: !widget.active,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) {
          final v = VlMotion.fadeTabCurve.transform(_anim.value);
          return Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.scale(scale: 0.996 + 0.004 * v, child: child),
          );
        },
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class _ShellTitleBar extends StatelessWidget {
  const _ShellTitleBar({
    required this.isMobile,
    required this.isDual,
    required this.leftShown,
    required this.rightShown,
  });

  final bool isMobile;
  final bool isDual;
  final bool leftShown;
  final bool rightShown;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final tb = msg.titleBar;
        final loc = ctrl.locale.locale;
        final wb = ctrl.workbench;
        final eng = ctrl.engine;

        String centerText;
        if (isMobile) {
          switch (wb.mobileTab) {
            case MobileTab.curve:
              final hasPk = eng.rawResults.isNotEmpty;
              final hasEff = eng.hasEffectDoses;
              if (hasEff && !hasPk) {
                centerText = tb.mobile.curveEffect;
              } else if (hasEff && hasPk) {
                centerText = tb.mobile.curveBoth;
              } else {
                centerText = tb.mobile.curvePk;
              }
            case MobileTab.records:
              centerText = wb.mobileRecordsSubTab == MobileRecordsSubTab.plans
                  ? tb.mobile.recordsPlans
                  : tb.mobile.recordsHistory;
            case MobileTab.calibration:
              centerText = tb.mobile.calibration;
            case MobileTab.help:
              centerText = tb.mobile.help;
          }
        } else {
          final active = wb.activeTab;
          if (active.kind != WorkspaceTabKind.curve) {
            centerText =
                '${active.subtitle ?? 'VALENCE'} / ${_localizedTabTitle(active, ctrl)}';
          } else if (eng.summaries.isNotEmpty) {
            final first = eng.summaries.first;
            final val = first.calibratedCurrent ?? first.current;
            DrugRecord? matched;
            for (final d in eng.allDrugs) {
              if (d.name == first.name || d.groupId == first.groupId) {
                matched = d;
                break;
              }
            }
            final drugName = getDrugPrimaryName(
              DrugRecord(
                drugId: matched?.drugId ?? '',
                name: first.name,
                zhName: first.zhName,
                modelType: matched?.modelType ?? ModelType.oneCompartment,
                groupId: first.groupId,
                doseUnit: matched?.doseUnit ?? 'mg',
                routes: matched?.routes ?? const [],
                displayUnit: first.unit,
                molecularWeight: matched?.molecularWeight ?? 0,
                depotModel: matched?.depotModel ?? false,
                parameters: matched?.parameters ?? const {},
                source: matched?.source ?? DrugSource.custom,
              ),
              loc,
            );
            centerText =
                '$drugName ${formatConcentration(val, first.unit)} · ${tb.desktop.recordsSuffix(eng.doses.length)}';
          } else if (eng.effectSummaries.isNotEmpty) {
            final first = eng.effectSummaries.first;
            final drugName = getDrugPrimaryName(
              DrugRecord(
                drugId: first.drugId,
                name: first.name,
                zhName: first.zhName,
                modelType: ModelType.oneCompartment,
                groupId: '',
                doseUnit: 'mg',
                routes: const [],
                displayUnit: '',
                molecularWeight: 0,
                depotModel: false,
                parameters: const {},
                source: DrugSource.journal,
              ),
              loc,
            );
            final phaseLabel = getLocalizedEffectPhaseLabel(first.phase, loc);
            final pct = (first.currentIntensity * 100).round();
            centerText =
                '$drugName $phaseLabel $pct% · ${tb.desktop.recordsSuffix(eng.doses.length)}';
          } else {
            centerText = tb.desktop.fallbackRecords(eng.doses.length);
          }
        }

        Widget rightWidget;
        if (isMobile) {
          late final String actionLabel;
          late final VoidCallback onAction;
          if (wb.mobileTab == MobileTab.records &&
              wb.mobileRecordsSubTab == MobileRecordsSubTab.plans) {
            actionLabel = tb.quickActions.newPlan;
            onAction = () => wb.startNewPlan(loc);
          } else if (wb.mobileTab == MobileTab.calibration) {
            actionLabel = tb.quickActions.addLab;
            onAction = () => wb.openLabSheet(locale: loc);
          } else {
            actionLabel = tb.quickActions.logDose;
            onAction = () => wb.openAddDoseTab(locale: loc);
          }
          rightWidget = MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onAction,
              child: Container(
                height: scale.titlebarPillHeight,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: ShapeDecoration(
                  color: t.primary.base,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VlIcon('plus', size: 12, color: t.primary.ink),
                    const SizedBox(width: 5),
                    Text(
                      actionLabel,
                      style: TextStyle(
                        color: t.primary.ink,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          rightWidget = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VlIconButton(
                icon: 'panel-left',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.primary,
                active: leftShown,
                onPressed: wb.toggleLeftPanel,
              ),
              const SizedBox(width: 6),
              VlIconButton(
                icon: 'panel-right',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.secondary,
                active: rightShown,
                onPressed: wb.toggleRightPanel,
              ),
              if (WindowBridge.isSupported) ...[
                const SizedBox(width: 8),
                Container(width: 1, height: 18, color: t.dividerHairline),
                const SizedBox(width: 8),
                const _WindowControls(),
              ],
            ],
          );
        }

        Widget bar = VlTitleBar(
          mode: isMobile
              ? VlTitleBarMode.mobile
              : (isDual ? VlTitleBarMode.tablet : VlTitleBarMode.desktop),
          brandName: 'VALENCE',
          brandTag: 'PK WORKBENCH',
          centerText: centerText,
          centerActive:
              isMobile || eng.summaries.isNotEmpty || eng.hasEffectDoses,
          leftActive: isMobile ? wb.mobileDrawerOpen : leftShown,
          rightActive: rightShown,
          showRightToggle: !isMobile,
          leftTitle: isMobile ? tb.leftTitleMobile : tb.leftTitleDesktop,
          rightTitle: tb.rightTitleDesktop,
          onToggleLeft: isMobile
              ? () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  unawaited(
                    SystemChannels.textInput.invokeMethod<void>(
                      'TextInput.hide',
                    ),
                  );
                  wb.toggleMobileDrawer();
                }
              : wb.toggleLeftPanel,
          onToggleRight: wb.toggleRightPanel,
          right: rightWidget,
          rightPadding: !isMobile && WindowBridge.isSupported ? 7.0 : null,
        );
        if (!WindowBridge.isSupported) return bar;
        if (isMobile) {
          bar = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_MobileWindowBar(), bar],
          );
        }
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (_) => WindowBridge.startDragging(),
          onDoubleTap: () => WindowBridge.toggleMaximize(),
          child: bar,
        );
      },
    );
  }
}

class _WindowControls extends StatefulWidget {
  const _WindowControls();

  @override
  State<_WindowControls> createState() => _WindowControlsState();
}

class _WindowControlsState extends State<_WindowControls>
    with WidgetsBindingObserver {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _refresh();
  }

  Future<void> _refresh() async {
    final maximized = await WindowBridge.isMaximized();
    if (mounted && maximized != _maximized) {
      setState(() => _maximized = maximized);
    }
  }

  Future<void> _toggleMaximize() async {
    await WindowBridge.toggleMaximize();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return VlWindowControls(
      maximized: _maximized,
      onMinimize: WindowBridge.minimize,
      onToggleMaximize: _toggleMaximize,
      onClose: WindowBridge.close,
    );
  }
}

class _MobileWindowBar extends StatelessWidget {
  const _MobileWindowBar();

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      height: 42,
      padding: EdgeInsets.only(left: scale.panePad, right: 7),
      decoration: BoxDecoration(
        color: t.bgTitlebar,
        border: Border(bottom: BorderSide(color: t.dividerHairline)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: t.primary.base,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'VALENCE',
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const Spacer(),
          const _WindowControls(),
        ],
      ),
    );
  }
}

class _ShellActivityBar extends StatelessWidget {
  const _ShellActivityBar({required this.mobile, required this.activeVisible});

  final bool mobile;
  final bool activeVisible;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.workbench, ctrl.locale]),
      builder: (context, _) {
        final nav = ctrl.messages.nav.activity;
        final wb = ctrl.workbench;

        final topItems = mobile
            ? <VlActivityItem>[
                VlActivityItem(
                  id: ActivitySection.library.name,
                  icon: 'flask',
                  label: nav.library,
                ),
                VlActivityItem(
                  id: ActivitySection.colors.name,
                  icon: 'palette',
                  label: nav.colors,
                ),
              ]
            : <VlActivityItem>[
                VlActivityItem(
                  id: ActivitySection.history.name,
                  icon: 'clock',
                  label: nav.history,
                ),
                VlActivityItem(
                  id: ActivitySection.library.name,
                  icon: 'flask',
                  label: nav.library,
                ),
                VlActivityItem(
                  id: ActivitySection.plans.name,
                  icon: 'calendar',
                  label: nav.plans,
                ),
                VlActivityItem(
                  id: ActivitySection.colors.name,
                  icon: 'palette',
                  label: nav.colors,
                ),
                VlActivityItem(
                  id: ActivitySection.help.name,
                  icon: 'help-circle',
                  label: nav.help,
                ),
              ];

        final bottomItems = <VlActivityItem>[
          VlActivityItem(
            id: ActivitySection.credits.name,
            icon: 'heart',
            label: nav.credits,
          ),
          VlActivityItem(
            id: ActivitySection.settings.name,
            icon: 'settings',
            label: nav.settings,
          ),
        ];

        final activeId = mobile
            ? wb.mobileDrawerSection.name
            : wb.activitySection.name;

        return VlActivityBar(
          items: topItems,
          bottomItems: bottomItems,
          activeId: activeId,
          activeVisible: activeVisible,
          mobile: mobile,
          onSelect: (item) {
            if (mobile) {
              for (final v in MobileDrawerSection.values) {
                if (v.name == item.id) {
                  wb.setMobileDrawerSection(v);
                  break;
                }
              }
            } else {
              for (final v in ActivitySection.values) {
                if (v.name == item.id) {
                  wb.setActivitySection(v);
                  break;
                }
              }
            }
          },
        );
      },
    );
  }
}

class _ShellStatusBar extends StatelessWidget {
  const _ShellStatusBar();

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 960;
        return ListenableBuilder(
          listenable: Listenable.merge([ctrl.engine, ctrl.theme, ctrl.locale]),
          builder: (context, _) {
            final t = context.vl;
            final msg = ctrl.messages;
            final sb = msg.statusBar;
            final eng = ctrl.engine;

            final calModelLabel =
                eng.calibrationModel == CalibrationModelType.ouKalman
                ? sb.ouKalman
                : sb.ratio;

            final seriesText = eng.hasEffectDoses && eng.rawResults.isNotEmpty
                ? sb.pkAndEff(eng.rawResults.length, eng.effectSeries.length)
                : (eng.hasEffectDoses
                      ? sb.effOnly(eng.effectSeries.length)
                      : sb.pkOnly(eng.rawResults.length));

            final activeHex = colorToHex(t.bgBase);
            final hexLabel = ctrl.theme.resolvedTheme == VlResolvedTheme.light
                ? sb.lightHex(activeHex)
                : sb.darkHex(activeHex);
            final themeStatusLabel =
                ctrl.theme.themePreference == VlThemePreference.system
                ? '${sb.followSystem} · $hexLabel'
                : hexLabel;

            return VlStatusBar(
              brand: 'VALENCE',
              left: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 1,
                  ),
                  decoration: ShapeDecoration(
                    color: t.secondary.soft,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    calModelLabel,
                    style: TextStyle(
                      color: t.secondary.text,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  seriesText,
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (!compact)
                  Text(
                    sb.dosesAndLabs(eng.doses.length, eng.labResults.length),
                    style: TextStyle(
                      color: t.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
              right: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 1,
                  ),
                  decoration: ShapeDecoration(
                    color: t.primary.soft,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    sb.weightChip(eng.weight),
                    style: TextStyle(
                      color: t.primary.text,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (!compact)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: t.primary.base,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        themeStatusLabel,
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

String _localizedTabTitle(WorkspaceTab tab, ValenceAppController ctrl) {
  final msg = ctrl.messages;
  final loc = ctrl.locale.locale;
  switch (tab.kind) {
    case WorkspaceTabKind.curve:
      return msg.tabs.curve;
    case WorkspaceTabKind.addDose:
      return msg.tabs.addDose;
    case WorkspaceTabKind.credits:
      return msg.tabs.creditsTitle;
    case WorkspaceTabKind.help:
      return msg.tabs.helpTitle;
    case WorkspaceTabKind.drugDetail:
      return resolveDisplayDrugName(
        tab.drugId ?? '',
        tab.title,
        ctrl.engine.allDrugs,
        loc,
      );
    case WorkspaceTabKind.planEditor:
    case WorkspaceTabKind.customDrug:
      return tab.title;
  }
}

String _tabIcon(WorkspaceTabKind kind) {
  switch (kind) {
    case WorkspaceTabKind.curve:
      return 'curve';
    case WorkspaceTabKind.addDose:
      return 'plus';
    case WorkspaceTabKind.drugDetail:
      return 'flask';
    case WorkspaceTabKind.planEditor:
      return 'calendar';
    case WorkspaceTabKind.customDrug:
      return 'edit';
    case WorkspaceTabKind.credits:
      return 'book';
    case WorkspaceTabKind.help:
      return 'help-circle';
  }
}
