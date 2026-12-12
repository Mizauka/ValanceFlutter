import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../services/window_bridge.dart';
import '../../state/app_preferences_store.dart' show MobileHomeStyle;
import '../../state/app_scope.dart';
import '../../state/workbench_store.dart';
import '../widgets/command_palette_dialog.dart';

class AnimatedTabLayer extends StatefulWidget {
  const AnimatedTabLayer({
    super.key,
    required this.active,
    this.direction = 1,
    required this.child,
  });

  final bool active;
  final int direction;
  final Widget child;

  @override
  State<AnimatedTabLayer> createState() => AnimatedTabLayerState();
}

class AnimatedTabLayerState extends State<AnimatedTabLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _parked = false;
  int _dir = 1;

  @override
  void initState() {
    super.initState();
    _parked = !widget.active;
    _dir = widget.direction >= 0 ? 1 : -1;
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
  void didUpdateWidget(covariant AnimatedTabLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      final reduced = mounted && VlMotion.reducedOf(context);
      _dir = widget.direction >= 0 ? 1 : -1;
      _anim.duration = reduced
          ? VlMotion.reducedFade
          : VlMotion.scaledDuration(context, const Duration(milliseconds: 300));
      setState(() => _parked = false);
      _anim.forward();
    } else if (!widget.active && oldWidget.active) {
      final reduced = mounted && VlMotion.reducedOf(context);
      _dir = widget.direction >= 0 ? 1 : -1;
      _anim.reverseDuration = reduced
          ? VlMotion.reducedFade
          : VlMotion.scaledDuration(context, const Duration(milliseconds: 200));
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

    final reduced = VlMotion.reducedOf(context);
    return IgnorePointer(
      ignoring: !widget.active,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) {
          final v = (reduced ? Curves.easeOut : VlMotion.continuity).transform(
            _anim.value.clamp(0.0, 1.0),
          );
          if (reduced) {
            return Opacity(opacity: v, child: child);
          }
          final dx = widget.active
              ? 14.0 * _dir * (1.0 - v)
              : -10.0 * _dir * (1.0 - v);
          return Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(dx, 0), child: child),
          );
        },
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class ShellTitleBar extends StatelessWidget {
  const ShellTitleBar({
    super.key,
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
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.feelings,
        ctrl.workbench,
        ctrl.locale,
        ctrl.prefs,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final tb = msg.titleBar;
        final loc = ctrl.locale.locale;
        final wb = ctrl.workbench;
        final eng = ctrl.engine;

        String centerText;
        final isFeelingsOnly = ctrl.prefs.isFeelingsOnlyMode;
        if (isMobile) {
          final activeTab = (isFeelingsOnly && wb.mobileTab == MobileTab.help)
              ? MobileTab.curve
              : wb.mobileTab;
          switch (activeTab) {
            case MobileTab.curve:
              final hasPk = eng.rawResults.isNotEmpty;
              final hasEff = eng.hasEffectDoses;
              if (isFeelingsOnly ||
                  (!hasPk && !hasEff && ctrl.feelings.entries.isNotEmpty)) {
                centerText = msg.timelineHome.moodTimelineTitle;
              } else if (hasEff && !hasPk) {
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
                '${active.subtitle ?? 'VALENCE'} / ${localizedWorkspaceTabTitle(active, ctrl)}';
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
          if (wb.mobileTab == MobileTab.curve &&
              ctrl.prefs.mobileHomeStyle == MobileHomeStyle.dashboard) {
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
              child: Text(homeLayoutActionLabel(loc, editing: editing)),
            );
          } else if (wb.mobileTab == MobileTab.curve &&
              ctrl.prefs.mobileHomeStyle == MobileHomeStyle.timeline) {
            rightWidget = VlButton(
              key: const ValueKey('mobile-timeline-options-btn'),
              size: VlButtonSize.md,
              variant: VlButtonVariant.secondary,
              shape: VlButtonShape.pill,
              icon: 'sliders',
              onPressed: () => wb.openTimelineOptionsPage(loc),
              child: Text(msg.timelineHome.featureAdjustBtn),
            );
          } else {
            late final String actionLabel;
            late final VoidCallback onAction;
            if (isFeelingsOnly) {
              actionLabel = msg.feelings.dockModeFeeling;
              onAction = () => wb.setMobileDockDetent(VlDockDetent.half);
            } else if (wb.mobileTab == MobileTab.help) {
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
                key: const ValueKey('titlebar-command-palette-btn'),
                icon: 'search',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.neutral,
                tooltip: msg.workflow.openCommandPaletteTooltip,
                onPressed: () =>
                    unawaited(showValenceCommandPalette(context, ctrl)),
              ),
              const SizedBox(width: 6),
              VlIconButton(
                icon: 'panel-left',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.primary,
                active: leftShown,
                circular: true,
                tooltip: tb.leftTitleDesktop,
                onPressed: wb.toggleLeftPanel,
              ),
              const SizedBox(width: 6),
              VlIconButton(
                icon: 'panel-right',
                size: VlIconButtonSize.sm,
                tone: VlIconButtonTone.secondary,
                active: rightShown,
                circular: true,
                tooltip: tb.rightTitleDesktop,
                onPressed: wb.toggleRightPanel,
              ),
              if (WindowBridge.isSupported) ...[
                const SizedBox(width: 8),
                Container(width: 1, height: 18, color: t.dividerHairline),
                const SizedBox(width: 5),
                const WindowControls(),
              ],
            ],
          );
        }

        final hasPinnedBelowBar =
            isMobile &&
            wb.mobileTab == MobileTab.curve &&
            ctrl.prefs.mobileHomeStyle == MobileHomeStyle.timeline;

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
          showScrollDivider: !hasPinnedBelowBar,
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
          rightPadding: !isMobile && WindowBridge.isSupported ? 0.0 : null,
        );
        if (!WindowBridge.isSupported || isMobile) return bar;
        return WindowDragRegion(child: bar);
      },
    );
  }
}

/// Hosts native window drag and double-click-to-maximize on empty titlebar
/// space without registering a `DoubleTapGestureRecognizer` over child buttons,
/// which would otherwise add a ~300 ms tap-arena delay to every button click.
class WindowDragRegion extends StatefulWidget {
  const WindowDragRegion({super.key, required this.child});

  final Widget child;

  @override
  State<WindowDragRegion> createState() => WindowDragRegionState();
}

class WindowDragRegionState extends State<WindowDragRegion> {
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

class WindowControls extends StatelessWidget {
  const WindowControls({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: WindowBridge.maximizedListenable,
      builder: (context, maximized, _) => VlWindowControls(
        maximized: maximized,
        fillHeight: true,
        edgeInsetLeft: 3,
        edgeInsetRight: 7,
        onMinimize: WindowBridge.minimize,
        onToggleMaximize: WindowBridge.toggleMaximize,
        onClose: WindowBridge.close,
      ),
    );
  }
}

class MobileWindowBar extends StatelessWidget {
  const MobileWindowBar({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Container(
      height: 42,
      padding: EdgeInsets.only(left: scale.panePad),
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
          const WindowControls(),
        ],
      ),
    );
  }
}

class ShellActivityBar extends StatelessWidget {
  const ShellActivityBar({
    super.key,
    required this.mobile,
    required this.activeVisible,
  });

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
                  id: ActivitySection.tools.name,
                  icon: 'sliders',
                  label: ctrl.messages.insightsTools.toolsNavLabel,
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
                  id: ActivitySection.feelings.name,
                  icon: 'compass',
                  label: ctrl.messages.feelings.sectionTitle,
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
                  id: ActivitySection.tools.name,
                  icon: 'sliders',
                  label: ctrl.messages.insightsTools.toolsNavLabel,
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

class ShellStatusBar extends StatelessWidget {
  const ShellStatusBar({super.key});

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

String localizedWorkspaceTabTitle(WorkspaceTab tab, ValenceAppController ctrl) {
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
    case WorkspaceTabKind.feelings:
      return msg.feelings.sectionTitle;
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
      return msg.dashboard.myStatsTitle;
    case WorkspaceTabKind.toleranceDetail:
      return msg.dashboard.toleranceTitle;
    case WorkspaceTabKind.emergencyHotlines:
      return msg.emergency.sheetTitle;
    case WorkspaceTabKind.feelingCanvas:
      return msg.feelings.fullCanvasTitle;
    case WorkspaceTabKind.feelingNote:
      return msg.feelings.noteEditorTitle;
    case WorkspaceTabKind.feelingDetail:
      return msg.feelings.inspectFeelingTitle;
    case WorkspaceTabKind.inventory:
      return msg.onboardingInventory.inventoryTitle;
    case WorkspaceTabKind.insightAdherence:
      return msg.insightsTools.adherenceTitle;
    case WorkspaceTabKind.insightInBody:
      return msg.insightsTools.inBodyTitle;
    case WorkspaceTabKind.insightReceptorLoad:
      return msg.insightsTools.receptorLoadTitle;
    case WorkspaceTabKind.insightPatterns:
      return msg.insightsTools.patternsTitle;
    case WorkspaceTabKind.insightMoodTriggers:
      return msg.feelings.moodTriggersTitle;
    case WorkspaceTabKind.insightReports:
      return ctrl.prefs.isFeelingsOnlyMode
          ? msg.feelings.moodReportTitle
          : msg.insightsTools.reportsTitle;
    case WorkspaceTabKind.toolPillbox:
      return msg.insightsTools.toolPillboxTitle;
    case WorkspaceTabKind.toolHalfLife:
      return msg.insightsTools.toolHalfLifeTitle;
    case WorkspaceTabKind.toolSteadyState:
      return msg.insightsTools.toolSteadyStateTitle;
    case WorkspaceTabKind.toolInjection:
      return msg.insightsTools.toolInjectionTitle;
    case WorkspaceTabKind.toolPharmacologySearch:
      return msg.insightsTools.toolPharmSearchTitle;
    case WorkspaceTabKind.toolReceptorSearch:
      return msg.insightsTools.toolReceptorSearchTitle;
    case WorkspaceTabKind.toolDiazepamEq:
      return msg.insightsTools.toolDiazepamTitle;
    case WorkspaceTabKind.toolOpioidMme:
      return msg.insightsTools.toolOpioidMmeTitle;
    case WorkspaceTabKind.toolSolutionCalc:
      return msg.insightsTools.toolSolutionTitle;
  }
}

String homeLayoutActionLabel(VlLocale loc, {required bool editing}) {
  final dash = getTvpMessages(loc).dashboard;
  return editing ? dash.doneLabel : dash.layoutActionLabel;
}

String workspaceTabIcon(WorkspaceTabKind kind) {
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
      return 'warning';
    case WorkspaceTabKind.feelings:
      return 'compass';
    case WorkspaceTabKind.feelingCanvas:
      return 'expand';
    case WorkspaceTabKind.feelingNote:
      return 'comment';
    case WorkspaceTabKind.feelingDetail:
      return 'compass';
    case WorkspaceTabKind.emergencyHotlines:
      return 'phone';
    case WorkspaceTabKind.inventory:
      return 'archive';
    case WorkspaceTabKind.insightAdherence:
      return 'calendar';
    case WorkspaceTabKind.insightInBody:
      return 'curve';
    case WorkspaceTabKind.insightReceptorLoad:
      return 'biotech';
    case WorkspaceTabKind.insightPatterns:
      return 'compass';
    case WorkspaceTabKind.insightMoodTriggers:
      return 'sparkles';
    case WorkspaceTabKind.insightReports:
      return 'doc';
    case WorkspaceTabKind.toolPillbox:
      return 'search';
    case WorkspaceTabKind.toolHalfLife:
      return 'clock';
    case WorkspaceTabKind.toolSteadyState:
      return 'curve';
    case WorkspaceTabKind.toolInjection:
      return 'flask';
    case WorkspaceTabKind.toolPharmacologySearch:
      return 'pill';
    case WorkspaceTabKind.toolReceptorSearch:
      return 'biotech';
    case WorkspaceTabKind.toolDiazepamEq:
      return 'moon';
    case WorkspaceTabKind.toolOpioidMme:
      return 'warning';
    case WorkspaceTabKind.toolSolutionCalc:
      return 'sliders';
  }
}
