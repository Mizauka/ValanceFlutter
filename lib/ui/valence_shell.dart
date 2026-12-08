import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../i18n/i18n.dart';
import '../services/system_accent_bridge.dart';
import '../services/window_bridge.dart';
import '../state/app_preferences_store.dart' show MobileHomeStyle;
import '../state/app_scope.dart';
import '../state/workbench_store.dart';
import 'panels/dose_history_panel.dart';
import 'panels/drug_library_panel.dart';
import 'panels/right_panel.dart';
import 'panels/substance_colors_panel.dart';
import 'shell/mobile_dock_content.dart';
import 'shell/shell_chrome_bars.dart';
import 'shell/shell_routing.dart';
import 'views/curve_workspace.dart';
import 'views/help_view.dart';
import 'views/onboarding/onboarding_flow_view.dart';
import 'views/timeline/mobile_vertical_timeline_home.dart';
import 'views/timeline/vertical_timeline_model.dart';
import 'views/tools/tools_hub_view.dart';
import 'widgets/command_palette_dialog.dart';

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
  final ValueNotifier<double> _dockExpandProgress = ValueNotifier<double>(0.0);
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
  Timer? _ddiTicker;
  final VlExpandableHeaderController _mobileHeaderCtrl =
      VlExpandableHeaderController();
  final VlExpandableHeaderController _mobileDrawerHeaderCtrl =
      VlExpandableHeaderController();
  final Map<MobileTab, double> _mobileTabScrollPixels = {};
  MobileTab? _lastMobileTab;
  MobileRecordsSubTab? _lastMobileSubTab;
  MobileDrawerSection? _lastMobileDrawerSection;
  double _deviceCornerRadius = 0.0;
  int? _activeBackMousePointer;
  DateTime? _lastBackMouseUpAt;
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
    _dockExpandProgress.dispose();
    for (final n in _pushProgressLevels) {
      n.dispose();
    }
    _ddiTicker?.cancel();
    _mobileHeaderCtrl.dispose();
    _mobileDrawerHeaderCtrl.dispose();
    _shellFocusNode.dispose();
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
    // Ignore trailing WM_APPCOMMAND synthesized on WM_XBUTTONUP while the
    // mouse side button is held or right after release, as well as duplicate
    // back-to-back driver signals.
    if (_activeBackMousePointer != null) return;
    if (_lastBackMouseUpAt != null &&
        now.difference(_lastBackMouseUpAt!) <
            const Duration(milliseconds: 220)) {
      return;
    }
    if (_lastPointerBackAt != null &&
        now.difference(_lastPointerBackAt!) <
            const Duration(milliseconds: 120)) {
      return;
    }
    _dispatchBackAction();
  }

  void _dispatchBackAction() {
    if (!mounted) return;
    _lastPointerBackAt = DateTime.now();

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
    if (event.kind != PointerDeviceKind.mouse) return;
    final hasBack = (event.buttons & kBackMouseButton) != 0;
    if (event is PointerDownEvent && hasBack) {
      if (_activeBackMousePointer == null) {
        _activeBackMousePointer = event.pointer;
        _dispatchBackAction();
      }
      return;
    }
    if (_activeBackMousePointer != null &&
        event.pointer == _activeBackMousePointer &&
        (event is PointerUpEvent ||
            event is PointerCancelEvent ||
            !hasBack)) {
      _activeBackMousePointer = null;
      _lastBackMouseUpAt = DateTime.now();
    }
  }

  final FocusNode _shellFocusNode = FocusNode(
    debugLabel: 'ValenceShellShortcuts',
  );
  bool _commandPaletteOpen = false;

  bool _isEditableTextFocused() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _openCommandPalette(BuildContext context, ValenceAppController ctrl) {
    if (_commandPaletteOpen) return;
    _commandPaletteOpen = true;
    unawaited(
      showValenceCommandPalette(context, ctrl).whenComplete(() {
        _commandPaletteOpen = false;
      }),
    );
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
                listenable: Listenable.merge([ctrl.workbench, ctrl.prefs]),
                builder: (context, _) {
                  if (ctrl.prefs.needsOnboarding) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        const OnboardingFlowView(),
                        VlToastOverlay(
                          controller: ctrl.toast,
                          bottomOffset: isMobile ? 76 : 38,
                        ),
                      ],
                    );
                  }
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
                  final effectiveDockStyle = ctrl.prefs.mobileDockStyle.resolve(
                    deviceCornerRadius: _deviceCornerRadius,
                  );

                  Widget shell = VlDockStyleScope(
                    style: effectiveDockStyle,
                    child: Stack(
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
                          if (!open) {
                            _dismissKeyboard();
                            _mobileDrawerHeaderCtrl.reset();
                          }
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
                        leftWidthListenable: wb.leftWidthListenable,
                        rightWidthListenable: wb.rightWidthListenable,
                        dualSideRatioListenable: wb.dualSideRatioListenable,
                        onLeftWidthChanged: wb.setLeftWidth,
                        onRightWidthChanged: wb.setRightWidth,
                        onDualSideRatioChanged: wb.setDualSideRatio,
                        titlebar: isMobile
                            ? ShellTitleBar(
                                isMobile: true,
                                isDual: isDual,
                                leftShown: leftShown,
                                rightShown: rightShown,
                                headerController: _mobileHeaderCtrl,
                              )
                            : ShellTitleBar(
                                isMobile: false,
                                isDual: isDual,
                                leftShown: leftShown,
                                rightShown: rightShown,
                              ),
                        activity: isMobile
                            ? null
                            : ShellActivityBar(
                                mobile: false,
                                activeVisible: leftShown,
                              ),
                        left: isMobile
                            ? null
                            : VlTransitionSwitcher(
                                activeKey: wb.activitySection.name,
                                preset: VlTransitionPreset.slideFadeV,
                                direction: wb.activityDirection,
                                child: buildLeftSidebarPanel(ctrl),
                              ),
                        center: isMobile
                            ? _buildMobileCenter(
                                context,
                                ctrl,
                                imeBottom,
                                dockStyle: effectiveDockStyle,
                              )
                            : _buildDesktopCenter(context, ctrl),
                        right: isMobile ? null : const RightPanel(),
                        statusbar: isMobile ? null : const ShellStatusBar(),
                        mobileDrawer: isMobile
                            ? _buildMobileDrawer(context, ctrl, imeBottom)
                            : null,
                        mobileDrawerBackdropBuilder: isMobile
                            ? (context, drawerScale) {
                                final t = context.vl;
                                final railW =
                                    VlActivityBar.resolvedWidth(
                                      context.vlScale,
                                    ) *
                                    drawerScale;
                                return Row(
                                  key: const ValueKey(
                                    'mobile-drawer-full-bleed-backdrop',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: railW,
                                      child: ColoredBox(color: t.bgActivity),
                                    ),
                                    Expanded(
                                      child: ColoredBox(color: t.bgSurface),
                                    ),
                                  ],
                                );
                              }
                            : null,
                        mobileDock: isMobile
                            ? _buildMobileDock(
                                context,
                                ctrl,
                                dockStyle: effectiveDockStyle,
                              )
                            : null,
                        mobileDockProgress: isMobile
                            ? _dockExpandProgress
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
                                      style: effectiveDockStyle,
                                      extraGap: 10.0,
                                    ))
                            : 38,
                      ),
                    ],
                  ),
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
                          child: WindowDragRegion(child: MobileWindowBar()),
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
                  void openQuickDose() =>
                      wb.openAddDoseTab(locale: ctrl.locale.locale);
                  void openPalette() {
                    if (!isMobile) _openCommandPalette(context, ctrl);
                  }
                  void closeCurrentTab() {
                    if (!isMobile) wb.closeActiveTab();
                  }
                  void triggerUndo() {
                    if (_isEditableTextFocused()) return;
                    unawaited(ctrl.undoLastDeletion());
                  }

                  final body = CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        control: true,
                      ): wb.toggleLeftPanel,
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        meta: true,
                      ): wb.toggleLeftPanel,
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        control: true,
                        shift: true,
                      ): wb.toggleRightPanel,
                      const SingleActivator(
                        LogicalKeyboardKey.keyB,
                        meta: true,
                        shift: true,
                      ): wb.toggleRightPanel,
                      const SingleActivator(
                        LogicalKeyboardKey.keyN,
                        control: true,
                      ): openQuickDose,
                      const SingleActivator(
                        LogicalKeyboardKey.keyN,
                        meta: true,
                      ): openQuickDose,
                      const SingleActivator(
                        LogicalKeyboardKey.keyK,
                        control: true,
                      ): openPalette,
                      const SingleActivator(
                        LogicalKeyboardKey.keyK,
                        meta: true,
                      ): openPalette,
                      const SingleActivator(
                        LogicalKeyboardKey.keyW,
                        control: true,
                      ): closeCurrentTab,
                      const SingleActivator(
                        LogicalKeyboardKey.keyW,
                        meta: true,
                      ): closeCurrentTab,
                      const SingleActivator(
                        LogicalKeyboardKey.tab,
                        control: true,
                      ): () => wb.cycleTab(1),
                      const SingleActivator(
                        LogicalKeyboardKey.tab,
                        control: true,
                        shift: true,
                      ): () => wb.cycleTab(-1),
                      const SingleActivator(
                        LogicalKeyboardKey.keyZ,
                        control: true,
                      ): triggerUndo,
                      const SingleActivator(
                        LogicalKeyboardKey.keyZ,
                        meta: true,
                      ): triggerUndo,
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
                    child: FocusScope(
                      autofocus: true,
                      child: Focus(
                        focusNode: _shellFocusNode,
                        autofocus: true,
                        skipTraversal: true,
                        child: shell,
                      ),
                    ),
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
                          title: localizedWorkspaceTabTitle(tab, ctrl),
                          subtitle: tab.subtitle,
                          icon: workspaceTabIcon(tab.kind),
                          secondaryTone:
                              tab.kind == WorkspaceTabKind.drugDetail ||
                              tab.kind == WorkspaceTabKind.dayDetail ||
                              tab.kind == WorkspaceTabKind.substanceStats ||
                              tab.kind == WorkspaceTabKind.toleranceDetail ||
                              tab.kind == WorkspaceTabKind.planEditor ||
                              tab.kind == WorkspaceTabKind.feelingDetail,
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
                    actions:
                        (wb.activeTab.kind == WorkspaceTabKind.curve ||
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
                                  tooltip: homeLayoutActionLabel(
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
                    EngineInitErrorBanner(
                      prefix: msg.errors.engineInitPrefix,
                      error: ctrl.engine.error!,
                    ),
                  if (ctrl.engine.hasDdiLoadError)
                    EngineInitErrorBanner(
                      prefix: msg.clinical.ddiLoadErrorPrefix,
                      error: ctrl.engine.ddiLoadError!,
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
                  AnimatedTabLayer(
                    key: ValueKey('ws-tab-${tab.id}'),
                    active: tab.id == activeId,
                    direction: wb.tabSwitchDirection,
                    child: VlScrollArea(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: tab.kind == WorkspaceTabKind.curve
                                ? 1840
                                : 1120,
                          ),
                          child: buildWorkspaceTabBody(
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

  Widget _buildMobileDrawer(
    BuildContext context,
    ValenceAppController ctrl,
    double imeBottom,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
    final wb = ctrl.workbench;
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final drawerIme = math.max(0.0, imeBottom - safeBottom);
    final collapsedBarH = scale.rowHeight + scale.panePad * 2 + safeTop;

    if (_lastMobileDrawerSection != wb.mobileDrawerSection) {
      _lastMobileDrawerSection = wb.mobileDrawerSection;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mobileDrawerHeaderCtrl.reset();
      });
    }

    Widget content;
    switch (wb.mobileDrawerSection) {
      case MobileDrawerSection.library:
        content = const DrugLibraryPanel(hideHeader: true);
      case MobileDrawerSection.tools:
        content = const ToolsHubView(inSidebar: true, hideHeader: true);
      case MobileDrawerSection.colors:
        content = const SubstanceColorsPanel(hideHeader: true);
    }

    return ColoredBox(
      color: t.bgSurface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ShellActivityBar(mobile: true, activeVisible: true),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: ColoredBox(
                color: t.bgSurface,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      top: collapsedBarH,
                      child: ClipRect(
                        child: VlExpandableHeaderBodyShift(
                          controller: _mobileDrawerHeaderCtrl,
                          child: VlExpandableHeaderScrollObserver(
                            controller: _mobileDrawerHeaderCtrl,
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
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          ctrl.locale,
                          ctrl.engine,
                        ]),
                        builder: (context, _) {
                          final msg = ctrl.messages;
                          final loc = ctrl.locale.locale;
                          final String drawerTitle;
                          final Widget? drawerAction;
                          switch (wb.mobileDrawerSection) {
                            case MobileDrawerSection.library:
                              drawerTitle = msg.library.title;
                              drawerAction = VlButton(
                                key: const ValueKey(
                                  'mobile-drawer-library-custom-btn',
                                ),
                                size: VlButtonSize.md,
                                variant: VlButtonVariant.secondary,
                                shape: VlButtonShape.pill,
                                icon: 'plus',
                                onPressed: () =>
                                    wb.openCustomDrugTab(locale: loc),
                                child: Text(msg.library.customBtn),
                              );
                            case MobileDrawerSection.tools:
                              drawerTitle = msg.insightsTools.toolsHubTitle;
                              drawerAction = null;
                            case MobileDrawerSection.colors:
                              drawerTitle = msg.colorsPanel.title;
                              final usedKeys =
                                  collectUsedSubstanceColorKeys(ctrl);
                              drawerAction = usedKeys.isNotEmpty
                                  ? VlButton(
                                      key: const ValueKey(
                                        'mobile-drawer-colors-shuffle-btn',
                                      ),
                                      size: VlButtonSize.md,
                                      variant: VlButtonVariant.secondary,
                                      shape: VlButtonShape.pill,
                                      icon: 'sparkles',
                                      onPressed: () =>
                                          ctrl.colors.randomizeAllColors(
                                            usedKeys,
                                          ),
                                      child: Text(msg.colorsPanel.shuffleAll),
                                    )
                                  : null;
                          }
                          final closeButton = VlTitleToggleButton(
                            key: const ValueKey('mobile-drawer-close-btn'),
                            icon: 'close',
                            size: scale.rowHeight,
                            iconSize: 18.0,
                            circular: true,
                            onTap: () {
                              _dismissKeyboard();
                              _mobileDrawerHeaderCtrl.reset();
                              wb.setMobileDrawerOpen(false);
                            },
                          );
                          return VlCollapsibleMobileBar(
                            key: const ValueKey('mobile-drawer-top-bar'),
                            title: drawerTitle,
                            backgroundColor: t.bgSurface,
                            showScrollDivider:
                                wb.mobileDrawerSection !=
                                MobileDrawerSection.library,
                            controller: _mobileDrawerHeaderCtrl,
                            safeTop: safeTop,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (drawerAction != null) ...[
                                  drawerAction,
                                  const SizedBox(width: 8),
                                ],
                                closeButton,
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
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
    double imeBottom, {
    required VlDockStyle dockStyle,
  }) {
    final wb = ctrl.workbench;
    final centerIme =
        (wb.mobileSheet == null &&
            wb.mobileDockDetent == VlDockDetent.docked &&
            !wb.mobileDrawerOpen)
        ? imeBottom
        : 0.0;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.locale, ctrl.engine, ctrl.prefs]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final scale = context.vlScale;
        final dockBottomPad = VlDockSheet.dockedClearance(
          context,
          style: dockStyle,
        );
        final timelineDockBottomPad = dockStyle == VlDockStyle.flush
            ? VlDockSheet.dockedClearance(
                context,
                style: dockStyle,
                extraGap: 0.0,
              )
            : dockBottomPad;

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

        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;
        final activeMobileTab =
            (isFeelingsOnly && wb.mobileTab == MobileTab.help)
            ? MobileTab.curve
            : wb.mobileTab;
        final pager = VlExpandableHeaderScrollObserver(
          controller: _mobileHeaderCtrl,
          child: VlSnapPager(
            activeId: activeMobileTab.name,
            fade: false,
            pages: [
              VlSnapPage(
                id: MobileTab.curve.name,
                child: trackTabScroll(
                  MobileTab.curve,
                  ctrl.prefs.mobileHomeStyle == MobileHomeStyle.timeline
                      ? MobileVerticalTimelineHome(
                          dockBottomPad: timelineDockBottomPad,
                        )
                      : VlScrollArea(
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
              if (!isFeelingsOnly)
                VlSnapPage(
                  id: MobileTab.help.name,
                  child: trackTabScroll(
                    MobileTab.help,
                    MobilePlanningPage(
                      dockBottomPad: dockBottomPad,
                      onStartNewPlan: () => wb.startNewPlan(loc),
                      onEditPlan: (p) => wb.startEditPlan(p, loc),
                    ),
                  ),
                ),
            ],
          ),
        );

        final body =
            (ctrl.engine.error == null && !ctrl.engine.hasDdiLoadError)
            ? pager
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ctrl.engine.error != null)
                    EngineInitErrorBanner(
                      prefix: msg.errors.engineInitPrefix,
                      error: ctrl.engine.error!,
                      horizontalPadding: 12,
                    ),
                  if (ctrl.engine.hasDdiLoadError)
                    EngineInitErrorBanner(
                      prefix: msg.clinical.ddiLoadErrorPrefix,
                      error: ctrl.engine.ddiLoadError!,
                      horizontalPadding: 12,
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

  Widget _buildMobileDock(
    BuildContext context,
    ValenceAppController ctrl, {
    required VlDockStyle dockStyle,
  }) {
    final wb = ctrl.workbench;
    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.engine,
        ctrl.prefs,
        ctrl.feelings,
      ]),
      builder: (context, _) {
        final t = context.vl;
        final msg = ctrl.messages;
        final tl = msg.timelineHome;
        final dash = msg.dashboard;
        final expandText = dash.dockExpand;
        final fullText = dash.dockFull;
        final collapseText = dash.dockCollapse;
        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;

        final String dockTitle;
        if (isFeelingsOnly) {
          final feelings = ctrl.feelings.entries;
          if (feelings.isEmpty) {
            dockTitle = tl.moodDockEmptyBanner;
          } else {
            var latestH = feelings.first.timeH;
            for (final f in feelings) {
              if (f.timeH > latestH) latestH = f.timeH;
            }
            final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
            final rel = formatTimelineRelativeTime(latestH, nowH, tl);
            dockTitle = tl.moodDockLastLogged(rel);
          }
        } else {
          final nextDose = findNextScheduledDose(
            ctrl.engine.plans,
            ctrl.engine.doses,
            DateTime.now(),
          );
          if (nextDose != null) {
            final drugName = resolveDisplayDrugName(
              nextDose.plan.drugId,
              nextDose.plan.drugName,
              ctrl.engine.allDrugs,
              ctrl.locale.locale,
            );
            final countdown = formatTimelineCountdown(nextDose.remaining, tl);
            dockTitle = tl.nextDoseBanner(drugName, countdown);
          } else {
            dockTitle = msg.doseForm.dockSheetTitle;
          }
        }
        final activeDockTab =
            (isFeelingsOnly && wb.mobileTab == MobileTab.help)
            ? MobileTab.curve
            : wb.mobileTab;

        final inheritedTextStyle = DefaultTextStyle.of(context);
        final inheritedHeightBehavior = DefaultTextHeightBehavior.maybeOf(
          context,
        );

        // Apply `height: 1.0` + `leadingDistribution: even` with BOTH
        // `applyHeightToFirstAscent: true` and `applyHeightToLastDescent: true`
        // so single-line CJK/tabular titles (e.g. Noto Sans SC / Segoe UI)
        // actually collapse asymmetric raw font ascent and center to 0.0dp
        // against the 28x28 action circle icon, while restoring the inherited
        // text style and height behavior for the nav bar and sheet body.
        return DefaultTextHeightBehavior(
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToFirstAscent: true,
            applyHeightToLastDescent: true,
            leadingDistribution: TextLeadingDistribution.even,
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              height: 1.0,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            child: VlDockSheet(
              detent: wb.mobileDockDetent,
              style: dockStyle,
              onDetentChanged: (next) {
                if (next == VlDockDetent.docked) _dismissKeyboard();
                wb.setMobileDockDetent(next);
              },
              title: dockTitle,
              actionIcon: 'plus',
              expandPillText: expandText,
              fullPillText: fullText,
              collapsePillText: collapseText,
              halfRatio: 0.60,
              fullRatio: 0.92,
              expandedBottomRadius: dockStyle == VlDockStyle.flush
                  ? 0.0
                  : _deviceCornerRadius,
              backProgress: _backDock,
              expandProgressNotifier: _dockExpandProgress,
              navBar: DefaultTextHeightBehavior(
                textHeightBehavior:
                    inheritedHeightBehavior ?? const TextHeightBehavior(),
                child: DefaultTextStyle(
                  style: inheritedTextStyle.style,
                  child: VlBottomDock(
                    embedded: true,
                    style: dockStyle,
                    embeddedTrackColor: wb.mobileDockDetent == VlDockDetent.docked
                        ? VlBottomDock.resolvedEmbeddedTrackColor(t)
                        : t.bgChip,
                    items: [
                      VlDockItem(
                        id: MobileTab.curve.name,
                        icon: 'curve',
                        label: isFeelingsOnly
                            ? tl.moodDockTabLabel
                            : msg.nav.mobileDock.curve,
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
                      if (!isFeelingsOnly)
                        VlDockItem(
                          id: MobileTab.help.name,
                          icon: 'calendar',
                          label: msg.nav.mobileDock.help,
                        ),
                    ],
                    activeId: activeDockTab.name,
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
                ),
              ),
              child: DefaultTextHeightBehavior(
                textHeightBehavior:
                    inheritedHeightBehavior ?? const TextHeightBehavior(),
                child: DefaultTextStyle(
                  style: inheritedTextStyle.style,
                  child: VlScrollArea(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      20 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: const DockEntrySheetContent(),
                  ),
                ),
              ),
            ),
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

    final sheetTitle = resolveMobileSheetTitle(sheet, ctrl);
    final body = buildMobileSheetBody(sheet, ctrl, onClose: closeSheet);
    final selfScrolls = mobileSheetSelfScrolls(sheet.kind);

    return VlPushPage(
      key: ValueKey('mobile-push-level-$level'),
      open: open,
      backProgress: _backForLevel(level),
      progressNotifier: _progressForLevel(level),
      parallaxProgress: _progressForLevel(level + 1),
      cornerRadius: _deviceCornerRadius,
      title: sheetTitle,
      showScrollDivider: sheet.kind != MobileSheetKind.interactions,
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

