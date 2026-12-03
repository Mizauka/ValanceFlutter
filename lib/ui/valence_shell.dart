import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../i18n/i18n.dart';
import '../services/system_accent_bridge.dart';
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
import 'views/day_detail_view.dart';
import 'views/dose_edit_view.dart';
import 'views/dose_form_view.dart';
import 'views/drug_detail_view.dart';
import 'views/help_view.dart';
import 'views/lab_form_view.dart';
import 'views/plan_editor_view.dart';
import 'views/substance_stats_view.dart';
import 'views/tolerance_detail_view.dart';
import 'widgets/disclaimer_dialogs.dart';
import 'widgets/emergency_help_sheet.dart';

class ValenceShell extends StatefulWidget {
  const ValenceShell({super.key});

  @override
  State<ValenceShell> createState() => _ValenceShellState();
}

class _ValenceShellState extends State<ValenceShell>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final List<ValueNotifier<double>> _backPushLevels = [
    ValueNotifier<double>(0.0),
    ValueNotifier<double>(0.0),
  ];
  final ValueNotifier<double> _backDock = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _backDrawer = ValueNotifier<double>(0.0);
  final List<ValueNotifier<double>> _pushProgressLevels = [
    ValueNotifier<double>(0.0),
    ValueNotifier<double>(0.0),
    ValueNotifier<double>(0.0),
  ];
  ValueNotifier<double>? _backTarget;
  VoidCallback? _backCommit;
  late final AnimationController _backCancel;
  Timer? _backResetTimer;
  bool _backCanceling = false;
  double? _syncedViewportW;
  final List<MobileSheetState> _cachedMobileSheets = [];
  bool _startupDisclaimerPrompted = false;
  Timer? _ddiTicker;
  final VlExpandableHeaderController _mobileHeaderCtrl =
      VlExpandableHeaderController();
  final Map<MobileTab, double> _mobileTabScrollPixels = {};
  MobileTab? _lastMobileTab;
  MobileRecordsSubTab? _lastMobileSubTab;
  double _deviceCornerRadius = 0.0;
  DateTime? _lastPointerBackAt;

  ValueNotifier<double> _backForLevel(int level) {
    while (_backPushLevels.length <= level) {
      _backPushLevels.add(ValueNotifier<double>(0.0));
    }
    return _backPushLevels[level];
  }

  ValueNotifier<double> _progressForLevel(int level) {
    while (_pushProgressLevels.length <= level) {
      _pushProgressLevels.add(ValueNotifier<double>(0.0));
    }
    return _pushProgressLevels[level];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.pointerRouter.addGlobalRoute(
      _handleGlobalPointerEvent,
    );
    if (WindowBridge.isSupported) {
      WindowBridge.addBackListener(_onExternalBackTrigger);
    }
    _backCancel =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 220),
          )
          ..addListener(() {
            if (_backCanceling) {
              _backTarget?.value = _backCancel.value;
            }
          })
          ..addStatusListener((status) {
            if (status == AnimationStatus.dismissed && _backCanceling) {
              _resetBackPreview();
            }
          });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final r = await SystemAccentBridge.getDeviceCornerRadius();
      if (mounted && r > 0 && (r - _deviceCornerRadius).abs() > 0.1) {
        setState(() => _deviceCornerRadius = r);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = ValenceScope.of(context);
    _ddiTicker ??= Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) ctrl.engine.refreshActiveDdiWarnings();
    });
    if (!_startupDisclaimerPrompted && !ctrl.prefs.disclaimerAccepted) {
      _startupDisclaimerPrompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ctrl.prefs.disclaimerAccepted) return;
        unawaited(
          showGeneralDisclaimerDialog(context, ctrl, requireAcceptance: true),
        );
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.pointerRouter.removeGlobalRoute(
      _handleGlobalPointerEvent,
    );
    if (WindowBridge.isSupported) {
      WindowBridge.removeBackListener(_onExternalBackTrigger);
    }
    WidgetsBinding.instance.removeObserver(this);
    _backResetTimer?.cancel();
    _backCancel.dispose();
    for (final n in _backPushLevels) {
      n.dispose();
    }
    _backDock.dispose();
    _backDrawer.dispose();
    for (final n in _pushProgressLevels) {
      n.dispose();
    }
    _ddiTicker?.cancel();
    _mobileHeaderCtrl.dispose();
    super.dispose();
  }

  void _resetBackPreview() {
    _backResetTimer?.cancel();
    _backCancel.stop();
    _backCanceling = false;
    for (final n in _backPushLevels) {
      n.value = 0.0;
    }
    _backDock.value = 0.0;
    _backDrawer.value = 0.0;
    _backTarget = null;
    _backCommit = null;
  }

  /// Back target for the foldable/tablet split layout. Phone overlays are
  /// handled by the existing mobile sheet/drawer path below.
  VoidCallback? _nonMobileBackAction(WorkbenchStore wb) {
    if (wb.homeLayoutEditing) {
      return () => wb.setHomeLayoutEditing(false);
    }
    // Restore the previous navigation state first: the tab/section/panel the
    // user came from, rather than slamming the current sidebar shut.
    if (wb.canGoBack) return wb.goBack;
    final tab = wb.activeTab;
    if (tab.id != 'curve') {
      return () => wb.closeTab(tab.id, record: false);
    }
    if (!wb.isDual && wb.rightVisible) {
      return () => wb.toggleRightPanel(record: false);
    }
    return null;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (!mounted) return false;
    // A dialog or other pushed route owns the gesture. Let Navigator's
    // predictive-back transition handle it instead of closing a shell overlay.
    if (ModalRoute.of(context)?.isCurrent != true) return false;
    // Hardware/3-button back has no drag progress. Let PopScope dispatch it.
    if (backEvent.isButtonEvent) return false;
    final wb = ValenceScope.of(context).workbench;
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return false;
    if (!wb.isMobile) {
      final action = _nonMobileBackAction(wb);
      if (action == null) return false;
      _backResetTimer?.cancel();
      _backCancel.stop();
      _backCanceling = false;
      _backTarget = null;
      _backCommit = action;
      return true;
    }
    _backResetTimer?.cancel();
    _backCancel.stop();
    _backCanceling = false;
    if (wb.mobileSheetStack.isNotEmpty) {
      _backTarget = _backForLevel(wb.mobileSheetStack.length - 1);
      _backCommit = wb.closeMobileSheet;
    } else if (wb.mobileDockDetent != VlDockDetent.docked) {
      _backTarget = _backDock;
      _backCommit = () => wb.setMobileDockDetent(VlDockDetent.docked);
    } else if (wb.mobileDrawerOpen) {
      _backTarget = _backDrawer;
      _backCommit = () => wb.setMobileDrawerOpen(false);
    } else {
      return false;
    }
    _backTarget!.value = backEvent.progress;
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_backCanceling) return;
    _backTarget?.value = backEvent.progress;
  }

  @override
  void handleCommitBackGesture() {
    final commit = _backCommit;
    final target = _backTarget;
    if (commit == null) return;
    _backCommit = null;
    _backTarget = null;
    _backCanceling = false;
    _backCancel.stop();
    _dismissKeyboard();
    commit();
    // Foldable/tablet panels have no Flutter preview animation; their action
    // is complete as soon as it is invoked.
    if (target == null) return;
    // The overlay continues its normal close spring from the previewed
    // position. Keep the progress value until that spring has settled; resetting
    // it on the next frame would rewind the preview and cause a visible snap.
    _backResetTimer?.cancel();
    _backResetTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _resetBackPreview();
    });
  }

  @override
  void handleCancelBackGesture() {
    final target = _backTarget;
    _backCommit = null;
    if (target == null) return;

    // Android sends cancellation progress updates, but some devices stop at a
    // non-zero value. Animate the seek value back to 0 locally so the reverse
    // motion is always continuous.
    if (target.value <= 0.001) {
      _resetBackPreview();
      return;
    }
    _backCanceling = true;
    _backCancel.value = target.value.clamp(0.0, 1.0);
    _backCancel.animateBack(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }

  /// Executes the shell-level back navigation shared by Android back,
  /// Escape, and Windows mouse side-button / browser-back triggers.
  void _performShellBack(WorkbenchStore wb, {required bool isMobile}) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      _dismissKeyboard();
      return;
    }
    _dismissKeyboard();
    if (!isMobile) {
      _nonMobileBackAction(wb)?.call();
      return;
    }
    if (wb.mobileSheet != null) {
      wb.closeMobileSheet();
    } else if (wb.homeLayoutEditing) {
      wb.setHomeLayoutEditing(false);
    } else if (wb.mobileDockDetent != VlDockDetent.docked) {
      wb.setMobileDockDetent(VlDockDetent.docked);
    } else if (wb.mobileDrawerOpen) {
      wb.setMobileDrawerOpen(false);
    }
  }

  void _onExternalBackTrigger() {
    if (!mounted) return;
    final now = DateTime.now();
    // Deduplicate drivers that emit both WM_XBUTTONDOWN and WM_APPCOMMAND.
    if (_lastPointerBackAt != null &&
        now.difference(_lastPointerBackAt!) <
            const Duration(milliseconds: 80)) {
      return;
    }
    _lastPointerBackAt = now;

    // Close any top-level dialog / modal / pushed route first, matching Android.
    final rootNav = Navigator.maybeOf(context, rootNavigator: true);
    if (rootNav != null && rootNav.canPop()) {
      unawaited(rootNav.maybePop());
      return;
    }

    final wb = ValenceScope.of(context).workbench;
    _performShellBack(wb, isMobile: wb.isMobile);
  }

  void _handleGlobalPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent &&
        event.kind == PointerDeviceKind.mouse &&
        (event.buttons & kBackMouseButton) != 0) {
      _onExternalBackTrigger();
    }
  }

  void _syncViewport(WorkbenchStore wb, double width) {
    if (_syncedViewportW != null && (_syncedViewportW! - width).abs() <= 0.5) {
      return;
    }
    _syncedViewportW = width;
    if (!wb.syncViewportWidthQuietly(width)) {
      return;
    }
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
          final keyboardOpen = imeBottom > 0;

          return RepaintBoundary(
            child: VlScaleScope(
              scale: scale,
              child: ListenableBuilder(
                listenable: ctrl.workbench,
                builder: (context, _) {
                  final wb = ctrl.workbench;
                  final activeStack = wb.mobileSheetStack;
                  for (var i = 0; i < activeStack.length; i++) {
                    if (i < _cachedMobileSheets.length) {
                      _cachedMobileSheets[i] = activeStack[i];
                    } else {
                      _cachedMobileSheets.add(activeStack[i]);
                    }
                  }

                  final leftShown = isDual
                      ? wb.dualSide == DualActiveSide.left
                      : wb.leftVisible;
                  final rightShown = isDual
                      ? wb.dualSide == DualActiveSide.right
                      : wb.rightVisible;

                  Widget shell = Stack(
                    fit: StackFit.expand,
                    children: [
                      VlWorkbenchShell(
                        isMobile: isMobile,
                        mobileDrawerOpen: wb.mobileDrawerOpen,
                        mobileDrawerDisabled:
                            wb.mobileSheet != null ||
                            wb.mobileDockDetent != VlDockDetent.docked,
                        mobileDrawerCornerRadius: _deviceCornerRadius,
                        mobileBackProgress: _backDrawer,
                        onMobileDrawerChanged: (open) {
                          if (!open) _dismissKeyboard();
                          wb.setMobileDrawerOpen(open);
                          if (open &&
                              wb.mobileDrawerSection ==
                                  MobileDrawerSection.library) {
                            unawaited(ctrl.preloadDeferredJournalData());
                          }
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
                        titlebar: isMobile
                            ? _ShellTitleBar(
                                isMobile: true,
                                isDual: isDual,
                                leftShown: leftShown,
                                rightShown: rightShown,
                                headerController: _mobileHeaderCtrl,
                              )
                            : _ShellTitleBar(
                                isMobile: false,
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
                        mobileOverlayProgress: isMobile
                            ? _progressForLevel(0)
                            : null,
                        mobileHeaderController: isMobile
                            ? _mobileHeaderCtrl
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

                  if (WindowBridge.isSupported && isMobile) {
                    shell = Stack(
                      fit: StackFit.expand,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 42),
                            Expanded(child: ClipRect(child: shell)),
                          ],
                        ),
                        const Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: _WindowDragRegion(child: _MobileWindowBar()),
                        ),
                      ],
                    );
                  }

                  final hasMobileOverlay =
                      isMobile &&
                      (wb.mobileSheet != null ||
                          wb.homeLayoutEditing ||
                          wb.mobileDrawerOpen ||
                          wb.mobileDockDetent != VlDockDetent.docked);
                  final hasNonMobileBack =
                      !isMobile && _nonMobileBackAction(wb) != null;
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
                        if (!isMobile) {
                          if (wb.homeLayoutEditing) {
                            wb.setHomeLayoutEditing(false);
                          }
                          return;
                        }
                        _performShellBack(wb, isMobile: true);
                      },
                      const SingleActivator(LogicalKeyboardKey.browserBack):
                          _onExternalBackTrigger,
                    },
                    child: shell,
                  );
                  return PopScope(
                    canPop:
                        !(hasMobileOverlay || hasNonMobileBack || keyboardOpen),
                    onPopInvokedWithResult: (didPop, _) {
                      if (didPop) return;
                      _performShellBack(wb, isMobile: isMobile);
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
                              tab.kind == WorkspaceTabKind.dayDetail ||
                              tab.kind == WorkspaceTabKind.substanceStats ||
                              tab.kind == WorkspaceTabKind.toleranceDetail ||
                              tab.kind == WorkspaceTabKind.planEditor,
                          pinned: tab.pinned,
                        ),
                    ],
                    activeId: activeId,
                    onSelect: wb.selectTab,
                    onClose: wb.closeTab,
                    actionsRightPadding:
                        !WindowBridge.isSupported &&
                            !(wb.isDual
                                ? wb.dualSide == DualActiveSide.right
                                : wb.rightVisible)
                        ? context.vlScale.panePad +
                              MediaQuery.paddingOf(context).right
                        : 6.0,
                    actions: (wb.activeTab.kind == WorkspaceTabKind.curve ||
                            tabs.length > 1)
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (wb.activeTab.kind == WorkspaceTabKind.curve)
                                VlIconButton(
                                  key: const ValueKey(
                                    'desktop-home-layout-btn',
                                  ),
                                  icon: wb.homeLayoutEditing
                                      ? 'check'
                                      : 'layout',
                                  size: VlIconButtonSize.sm,
                                  tone: wb.homeLayoutEditing
                                      ? VlIconButtonTone.primary
                                      : VlIconButtonTone.neutral,
                                  active: wb.homeLayoutEditing,
                                  morphOnHover: true,
                                  tooltip: _homeLayoutActionLabel(
                                    ctrl.locale.locale,
                                    editing: wb.homeLayoutEditing,
                                  ),
                                  onPressed: wb.toggleHomeLayoutEditing,
                                ),
                              if (wb.activeTab.kind == WorkspaceTabKind.curve &&
                                  tabs.length > 1)
                                const SizedBox(width: 4),
                              if (tabs.length > 1)
                                VlIconButton(
                                  icon: 'trash',
                                  size: VlIconButtonSize.sm,
                                  tone: VlIconButtonTone.neutral,
                                  morphOnHover: true,
                                  tooltip: msg.tabBar.cleanTabsTitle,
                                  onPressed: () => wb.closeOtherTabs(activeId),
                                ),
                            ],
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
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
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
                          constraints: BoxConstraints(
                            maxWidth: tab.kind == WorkspaceTabKind.curve
                                ? 1840
                                : 1120,
                          ),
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
        return CurveWorkspace(isDesktopSurface: !isMobile);
      case WorkspaceTabKind.addDose:
        return const DoseFormView();
      case WorkspaceTabKind.drugDetail:
        return DrugDetailView(
          key: ValueKey(active.id),
          drugId: active.drugId ?? '',
        );
      case WorkspaceTabKind.dayDetail:
        return DayDetailView(
          key: ValueKey(active.id),
          dayKey: active.dayKey ?? '',
        );
      case WorkspaceTabKind.substanceStats:
        return const SubstanceStatsView();
      case WorkspaceTabKind.toleranceDetail:
        return const ToleranceDetailView();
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
      case WorkspaceTabKind.ddiLookup:
        return InteractionsLookupView(ctrl: ctrl);
      case WorkspaceTabKind.customDrug:
        return const CustomDrugView();
      case WorkspaceTabKind.emergencyHotlines:
        return const EmergencyHotlinesView();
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
      weekdays: const [],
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
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final drawerIme = math.max(0.0, imeBottom - safeBottom);

    Widget content;
    switch (wb.mobileDrawerSection) {
      case MobileDrawerSection.library:
        content = const DrugLibraryPanel();
      case MobileDrawerSection.colors:
        content = const SubstanceColorsPanel();
    }

    return ColoredBox(
      color: t.bgSurface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _ShellActivityBar(mobile: true, activeVisible: true),
          Expanded(
            child: Container(
              color: t.bgSurface,
              child: Padding(
                padding: EdgeInsets.only(top: safeTop, bottom: drawerIme),
                child: MediaQuery.removeViewInsets(
                  context: context,
                  removeBottom: true,
                  child: VlTransitionSwitcher(
                    activeKey: wb.mobileDrawerSection.name,
                    preset: VlTransitionPreset.slideFadeV,
                    direction: wb.mobileDrawerDirection,
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        ],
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
        final scale = context.vlScale;
        final dockBottomPad = VlDockSheet.dockedClearance(context);

        if (_lastMobileTab != wb.mobileTab ||
            _lastMobileSubTab != wb.mobileRecordsSubTab) {
          _lastMobileTab = wb.mobileTab;
          _lastMobileSubTab = wb.mobileRecordsSubTab;
          final nextPixels = _mobileTabScrollPixels[wb.mobileTab] ?? 0.0;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _mobileHeaderCtrl.syncExternalOffset(nextPixels);
            }
          });
        }

        Widget trackTabScroll(MobileTab tab, Widget child) {
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical && n.depth == 0) {
                _mobileTabScrollPixels[tab] = n.metrics.pixels;
              }
              return false;
            },
            child: child,
          );
        }

        final pager = VlExpandableHeaderScrollObserver(
          controller: _mobileHeaderCtrl,
          child: VlSnapPager(
            activeId: wb.mobileTab.name,
            fade: false,
            pages: [
              VlSnapPage(
                id: MobileTab.curve.name,
                child: trackTabScroll(
                  MobileTab.curve,
                  VlScrollArea(
                    padding: EdgeInsets.fromLTRB(
                      scale.panePad,
                      0,
                      scale.panePad,
                      dockBottomPad,
                    ),
                    child: const CurveWorkspace(),
                  ),
                ),
              ),
              VlSnapPage(
                id: MobileTab.records.name,
                child: trackTabScroll(
                  MobileTab.records,
                  const DoseHistoryPanel(hideHeader: true),
                ),
              ),
              VlSnapPage(
                id: MobileTab.calibration.name,
                child: trackTabScroll(
                  MobileTab.calibration,
                  VlScrollArea(
                    padding: EdgeInsets.fromLTRB(
                      scale.panePad,
                      0,
                      scale.panePad,
                      dockBottomPad,
                    ),
                    child: const HelpView(),
                  ),
                ),
              ),
              VlSnapPage(
                id: MobileTab.help.name,
                child: trackTabScroll(
                  MobileTab.help,
                  _MobilePlanningPage(
                    dockBottomPad: dockBottomPad,
                    onStartNewPlan: () => wb.startNewPlan(loc),
                    onEditPlan: (p) => wb.startEditPlan(p, loc),
                  ),
                ),
              ),
            ],
          ),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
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
        final t = context.vl;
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
          actionIcon: 'plus',
          expandPillText: expandText,
          fullPillText: fullText,
          collapsePillText: collapseText,
          halfRatio: 0.60,
          fullRatio: 0.92,
          expandedBottomRadius: _deviceCornerRadius,
          backProgress: _backDock,
          navBar: VlBottomDock(
            embedded: true,
            embeddedTrackColor: wb.mobileDockDetent == VlDockDetent.docked
                ? t.bgElevated
                : t.bgChip,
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
                icon: 'sparkles',
                label: msg.nav.mobileDock.calibration,
              ),
              VlDockItem(
                id: MobileTab.help.name,
                icon: 'calendar',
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
          child: VlScrollArea(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            child: const _DockEntrySheetContent(),
          ),
        );
      },
    );
  }

  Widget _buildMobileSheet(BuildContext context, ValenceAppController ctrl) {
    final wb = ctrl.workbench;
    if (_cachedMobileSheets.isEmpty) return const SizedBox.shrink();

    final activeCount = wb.mobileSheetStack.length;
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < _cachedMobileSheets.length; i++)
            _buildMobilePushPageForLevel(
              context,
              ctrl,
              level: i,
              sheet: _cachedMobileSheets[i],
              open: i < activeCount,
            ),
        ],
      ),
    );
  }

  Widget _buildMobilePushPageForLevel(
    BuildContext context,
    ValenceAppController ctrl, {
    required int level,
    required MobileSheetState sheet,
    required bool open,
  }) {
    final wb = ctrl.workbench;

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
      case MobileSheetKind.dayDetail:
        sheetTitle = sheet.title;
      case MobileSheetKind.substanceStats:
        sheetTitle = switch (loc) {
          VlLocale.en => 'My Statistics',
          VlLocale.zhTW => '我的統計資料',
          VlLocale.ja => '統計データ',
          VlLocale.zhCN => '我的统计资料',
        };
      case MobileSheetKind.toleranceDetail:
        sheetTitle = switch (loc) {
          VlLocale.en => 'Tolerance',
          VlLocale.zhTW => '耐受性預測',
          VlLocale.ja => '耐性予測',
          VlLocale.zhCN => '耐受性预测',
        };
      case MobileSheetKind.settings:
        sheetTitle = msg.settings.title;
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
      case MobileSheetKind.emergencyHotlines:
        sheetTitle = msg.emergency.sheetTitle;
      case MobileSheetKind.interactions:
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
      case MobileSheetKind.dayDetail:
        body = DayDetailView(
          key: ValueKey('sheet-day-${sheet.dayKey ?? ''}'),
          dayKey: sheet.dayKey ?? '',
          inSheet: true,
        );
      case MobileSheetKind.substanceStats:
        body = const SubstanceStatsView(inSheet: true);
      case MobileSheetKind.toleranceDetail:
        body = const ToleranceDetailView(inSheet: true);
      case MobileSheetKind.planEditor:
        final plan = wb.editingPlan ?? _fallbackEmptyPlan();
        body = PlanEditorView(
          key: ValueKey('sheet-plan-${plan.id}'),
          inSheet: true,
          initialPlan: plan,
          isEditingExisting: wb.editingPlanIsExisting,
          onDone: closeSheet,
        );
      case MobileSheetKind.settings:
        body = const SettingsPanel(hideHeader: true, inPushPage: true);
      case MobileSheetKind.credits:
        body = const CreditsView(inSheet: true);
      case MobileSheetKind.customDrug:
        body = const CustomDrugView(inSheet: true);
      case MobileSheetKind.emergencyHotlines:
        body = const EmergencyHotlinesView(inSheet: true);
      case MobileSheetKind.interactions:
        body = InteractionsLookupSheet(ctrl: ctrl);
    }

    final selfScrolls =
        sheet.kind == MobileSheetKind.interactions ||
        sheet.kind == MobileSheetKind.settings;

    return VlPushPage(
      key: ValueKey('mobile-push-level-$level'),
      open: open,
      backProgress: _backForLevel(level),
      progressNotifier: _progressForLevel(level),
      parallaxProgress: _progressForLevel(level + 1),
      cornerRadius: _deviceCornerRadius,
      title: sheetTitle,
      onClose: closeSheet,
      onClosed: () {
        if (!mounted) return;
        final currentLen = wb.mobileSheetStack.length;
        if (level >= currentLen && _cachedMobileSheets.length > currentLen) {
          setState(() {
            _cachedMobileSheets.removeRange(
              currentLen,
              _cachedMobileSheets.length,
            );
          });
        }
      },
      child: selfScrolls
          ? body
          : VlScrollArea(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: body,
            ),
    );
  }
}

class _MobilePlanningPage extends StatelessWidget {
  const _MobilePlanningPage({
    required this.dockBottomPad,
    required this.onStartNewPlan,
    required this.onEditPlan,
  });

  final double dockBottomPad;
  final VoidCallback onStartNewPlan;
  final ValueChanged<Plan> onEditPlan;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return ColoredBox(
      color: t.bgBase,
      child: VlScrollArea(
        padding: EdgeInsets.fromLTRB(
          scale.panePad,
          0,
          scale.panePad,
          dockBottomPad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlanListPanel(
              embedded: true,
              onStartNewPlan: onStartNewPlan,
              onEditPlan: onEditPlan,
            ),
            const VlSectionDivider(),
            const RightPanel(
              hideHeader: true,
              calibrationOnly: true,
              embedded: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _DockEntrySheetContent extends StatefulWidget {
  const _DockEntrySheetContent();

  @override
  State<_DockEntrySheetContent> createState() => _DockEntrySheetContentState();
}

class _DockEntrySheetContentState extends State<_DockEntrySheetContent> {
  String _mode = 'dose';
  int _direction = 1;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final df = ctrl.messages.doseForm;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VlSegmentedControl<String>(
              value: _mode,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(value: 'dose', label: df.dockTabDose),
                VlSegmentOption(value: 'mood', label: df.dockTabMood),
              ],
              onChanged: (next) => setState(() {
                _direction = next == 'mood' ? 1 : -1;
                _mode = next;
              }),
            ),
            const SizedBox(height: 12),
            VlTransitionSwitcher(
              activeKey: _mode,
              direction: _direction,
              preset: VlTransitionPreset.slideFadeH,
              child: _mode == 'dose'
                  ? const DoseFormView(inSheet: true)
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 40,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VlIcon('sparkles', size: 28, color: t.primary.text),
                          const SizedBox(height: 12),
                          Text(
                            df.moodPlaceholderTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontLg,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            df.moodPlaceholderDesc,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontSm,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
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
    this.headerController,
  });

  final bool isMobile;
  final bool isDual;
  final bool leftShown;
  final bool rightShown;
  final VlExpandableHeaderController? headerController;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;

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
              centerText = tb.mobile.recordsHistory;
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
          if (wb.mobileTab == MobileTab.curve) {
            final editing = wb.homeLayoutEditing;
            rightWidget = VlButton(
              key: const ValueKey('mobile-home-layout-btn'),
              size: VlButtonSize.md,
              variant: editing
                  ? VlButtonVariant.primary
                  : VlButtonVariant.secondary,
              shape: VlButtonShape.pill,
              icon: editing ? 'check' : 'layout',
              onPressed: wb.toggleHomeLayoutEditing,
              child: Text(_homeLayoutActionLabel(loc, editing: editing)),
            );
          } else {
            late final String actionLabel;
            late final VoidCallback onAction;
            if (wb.mobileTab == MobileTab.help) {
              actionLabel = tb.quickActions.newPlan;
              onAction = () => wb.startNewPlan(loc);
            } else {
              actionLabel = tb.quickActions.logDose;
              onAction = () => wb.openAddDoseTab(locale: loc);
            }
            rightWidget = VlButton(
              size: VlButtonSize.md,
              variant: VlButtonVariant.primary,
              shape: VlButtonShape.pill,
              icon: 'plus',
              onPressed: onAction,
              child: Text(actionLabel),
            );
          }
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
          headerController: headerController,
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
        if (!WindowBridge.isSupported || isMobile) return bar;
        return _WindowDragRegion(child: bar);
      },
    );
  }
}

/// Hosts native window drag and double-click-to-maximize on empty titlebar
/// space without registering a `DoubleTapGestureRecognizer` over child buttons,
/// which would otherwise add a ~300 ms tap-arena delay to every button click.
class _WindowDragRegion extends StatefulWidget {
  const _WindowDragRegion({required this.child});

  final Widget child;

  @override
  State<_WindowDragRegion> createState() => _WindowDragRegionState();
}

class _WindowDragRegionState extends State<_WindowDragRegion> {
  DateTime? _lastEmptyTapAt;

  void _handleEmptyTap() {
    final now = DateTime.now();
    final prev = _lastEmptyTapAt;
    if (prev != null &&
        now.difference(prev) <= const Duration(milliseconds: 350)) {
      _lastEmptyTapAt = null;
      unawaited(WindowBridge.toggleMaximize());
    } else {
      _lastEmptyTapAt = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => WindowBridge.startDragging(),
      onTap: _handleEmptyTap,
      child: widget.child,
    );
  }
}

class _WindowControls extends StatelessWidget {
  const _WindowControls();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: WindowBridge.maximizedListenable,
      builder: (context, maximized, _) => VlWindowControls(
        maximized: maximized,
        onMinimize: WindowBridge.minimize,
        onToggleMaximize: WindowBridge.toggleMaximize,
        onClose: WindowBridge.close,
      ),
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
              fontSize: 16,
              fontWeight: FontWeight.w600,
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

        final bottomItems = mobile
            ? <VlActivityItem>[
                VlActivityItem(
                  id: ActivitySection.settings.name,
                  icon: 'settings',
                  label: nav.settings,
                ),
              ]
            : <VlActivityItem>[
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
              if (item.id == ActivitySection.settings.name) {
                wb.openSettingsPage(ctrl.locale.locale);
                return;
              }
              for (final v in MobileDrawerSection.values) {
                if (v.name == item.id) {
                  wb.setMobileDrawerSection(v);
                  if (v == MobileDrawerSection.library) {
                    unawaited(ctrl.preloadDeferredJournalData());
                  }
                  break;
                }
              }
            } else {
              for (final v in ActivitySection.values) {
                if (v.name == item.id) {
                  wb.setActivitySection(v);
                  if (v == ActivitySection.library) {
                    unawaited(ctrl.preloadDeferredJournalData());
                  }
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
                      fontWeight: FontWeight.w600,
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
                      fontWeight: FontWeight.w600,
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
    case WorkspaceTabKind.ddiLookup:
      final count = ctrl.visibleDdiInteractions.length;
      return msg.help.interactionsTitle(count);
    case WorkspaceTabKind.drugDetail:
      return resolveDisplayDrugName(
        tab.drugId ?? '',
        tab.title,
        ctrl.engine.allDrugs,
        loc,
      );
    case WorkspaceTabKind.dayDetail:
    case WorkspaceTabKind.planEditor:
    case WorkspaceTabKind.customDrug:
      return tab.title;
    case WorkspaceTabKind.substanceStats:
      return switch (loc) {
        VlLocale.en => 'My Statistics',
        VlLocale.zhTW => '我的統計資料',
        VlLocale.ja => '統計データ',
        VlLocale.zhCN => '我的统计资料',
      };
    case WorkspaceTabKind.toleranceDetail:
      return switch (loc) {
        VlLocale.en => 'Tolerance',
        VlLocale.zhTW => '耐受性預測',
        VlLocale.ja => '耐性予測',
        VlLocale.zhCN => '耐受性预测',
      };
    case WorkspaceTabKind.emergencyHotlines:
      return msg.emergency.sheetTitle;
  }
}

String _homeLayoutActionLabel(VlLocale loc, {required bool editing}) {
  if (editing) {
    return switch (loc) {
      VlLocale.en => 'Done',
      VlLocale.zhTW => '完成',
      VlLocale.ja => '完了',
      VlLocale.zhCN => '完成',
    };
  }
  return switch (loc) {
    VlLocale.en => 'Layout',
    VlLocale.zhTW => '調整佈局',
    VlLocale.ja => 'レイアウト',
    VlLocale.zhCN => '调整布局',
  };
}

String _tabIcon(WorkspaceTabKind kind) {
  switch (kind) {
    case WorkspaceTabKind.curve:
      return 'curve';
    case WorkspaceTabKind.addDose:
      return 'plus';
    case WorkspaceTabKind.drugDetail:
      return 'flask';
    case WorkspaceTabKind.dayDetail:
      return 'calendar';
    case WorkspaceTabKind.substanceStats:
      return 'curve';
    case WorkspaceTabKind.toleranceDetail:
      return 'clock';
    case WorkspaceTabKind.planEditor:
      return 'calendar';
    case WorkspaceTabKind.customDrug:
      return 'edit';
    case WorkspaceTabKind.credits:
      return 'book';
    case WorkspaceTabKind.help:
      return 'help-circle';
    case WorkspaceTabKind.ddiLookup:
      return 'alert-triangle';
    case WorkspaceTabKind.emergencyHotlines:
      return 'phone';
  }
}
