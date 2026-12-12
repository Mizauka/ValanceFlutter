import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../i18n/i18n.dart';
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import 'date_time_utils.dart';
import 'legacy_prefs_migration.dart';

enum ActivitySection {
  history,
  feelings,
  library,
  plans,
  tools,
  colors,
  help,
  credits,
  settings,
}

enum RightPanelTab { calibration, inspector }

enum DualActiveSide { left, right, none }

enum MobileTab { curve, records, calibration, help }

enum MobileRecordsSubTab { history, plans }

enum MobileDrawerSection { library, tools, colors }

enum MobileSheetKind {
  addDose,
  editDose,
  editLab,
  drugDetail,
  dayDetail,
  substanceStats,
  toleranceDetail,
  planEditor,
  customDrug,
  settings,
  credits,
  emergencyHotlines,
  interactions,
  feelingCanvas,
  feelingNote,
  feelingDetail,
  timelineOptions,
  inventory,
  insightAdherence,
  insightInBody,
  insightReceptorLoad,
  insightPatterns,
  insightMoodTriggers,
  insightReports,
  toolPillbox,
  toolHalfLife,
  toolSteadyState,
  toolInjection,
  toolPharmacologySearch,
  toolReceptorSearch,
  toolDiazepamEq,
  toolOpioidMme,
  toolSolutionCalc,
}

class MobileSheetState {
  const MobileSheetState({
    required this.kind,
    required this.title,
    this.drugId,
    this.dayKey,
    this.feelingId,
    this.sourceRect,
    this.sharedTitle,
  });

  final MobileSheetKind kind;
  final String title;
  final String? drugId;
  final String? dayKey;
  final String? feelingId;
  final Rect? sourceRect;
  final VlSharedTitleSource? sharedTitle;
}

enum WorkspaceTabKind {
  curve,
  addDose,
  drugDetail,
  dayDetail,
  substanceStats,
  toleranceDetail,
  planEditor,
  customDrug,
  credits,
  help,
  ddiLookup,
  feelings,
  feelingCanvas,
  feelingNote,
  feelingDetail,
  emergencyHotlines,
  inventory,
  insightAdherence,
  insightInBody,
  insightReceptorLoad,
  insightPatterns,
  insightMoodTriggers,
  insightReports,
  toolPillbox,
  toolHalfLife,
  toolSteadyState,
  toolInjection,
  toolPharmacologySearch,
  toolReceptorSearch,
  toolDiazepamEq,
  toolOpioidMme,
  toolSolutionCalc,
}

class WorkspaceTab {
  const WorkspaceTab({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle,
    this.pinned = false,
    this.drugId,
    this.dayKey,
    this.feelingId,
  });

  final String id;
  final WorkspaceTabKind kind;
  final String title;
  final String? subtitle;
  final bool pinned;
  final String? drugId;
  final String? dayKey;
  final String? feelingId;

  WorkspaceTab copyWith({
    String? title,
    String? subtitle,
    String? drugId,
    String? dayKey,
    String? feelingId,
  }) => WorkspaceTab(
    id: id,
    kind: kind,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    pinned: pinned,
    drugId: drugId ?? this.drugId,
    dayKey: dayKey ?? this.dayKey,
    feelingId: feelingId ?? this.feelingId,
  );
}

class WorkbenchStore extends ChangeNotifier {
  static const String storageKey = 'valence-workbench-state-v4';

  static const double phoneMaxWidth = 640;
  static const double dualPaneMaxWidth = 1080;

  static const double defaultLeftWidth = 292;
  static const double defaultRightWidth = 304;
  static const double minLeftWidth = 236;
  static const double minRightWidth = 236;

  static const double defaultDualSideRatio = 0.4;
  static const double minDualSideRatio = 0.24;
  static const double maxDualSideRatio = 0.65;

  double _viewportWidth = 1280;
  MobileTab _mobileTab = MobileTab.curve;
  MobileRecordsSubTab _mobileRecordsSubTab = MobileRecordsSubTab.history;
  bool _mobileDrawerOpen = false;
  bool _homeLayoutEditing = false;
  MobileDrawerSection _mobileDrawerSection = MobileDrawerSection.library;
  final List<MobileSheetState> _mobileSheetStack = [];
  VlDockDetent _mobileDockDetent = VlDockDetent.docked;
  int _addDoseOpenNonce = 0;

  DualActiveSide _dualSide = DualActiveSide.left;
  final ValueNotifier<double> _dualSideRatio = ValueNotifier<double>(
    defaultDualSideRatio,
  );

  final ValueNotifier<double> _leftWidth = ValueNotifier<double>(
    defaultLeftWidth,
  );
  final ValueNotifier<double> _rightWidth = ValueNotifier<double>(
    defaultRightWidth,
  );
  bool _leftVisible = true;
  bool _rightVisible = true;

  ActivitySection _activitySection = ActivitySection.history;
  RightPanelTab _rightTab = RightPanelTab.calibration;

  final List<WorkspaceTab> _openTabs = [
    const WorkspaceTab(
      id: 'curve',
      kind: WorkspaceTabKind.curve,
      title: '浓度曲线',
      subtitle: 'PK',
      pinned: true,
    ),
  ];
  String _activeTabId = 'curve';

  String? _addDosePresetDrugId;
  String? _addDosePresetPlanId;
  String? _editingDoseId;
  LabResult? _editingLab;
  DrugRecord? _editingCustomDrug;
  Plan? _editingPlan;
  bool _editingPlanIsExisting = false;

  ValenceDatabase? _db;
  bool _ownsDb = false;
  bool _hydrated = false;
  Timer? _persistTimer;
  int _activityDirection = 1;
  int _mobileDrawerDirection = 1;
  int _tabSwitchDirection = 1;
  final List<_WorkbenchBackState> _navHistory = <_WorkbenchBackState>[];
  bool _restoringNavigation = false;

  int get activityDirection => _activityDirection;
  int get mobileDrawerDirection => _mobileDrawerDirection;
  int get tabSwitchDirection => _tabSwitchDirection;

  double get viewportWidth => _viewportWidth;
  ViewportTier get viewportTier => detectViewportTier(_viewportWidth);
  bool get isMobile => viewportTier == ViewportTier.phone;
  bool get isDual => viewportTier == ViewportTier.dual;
  bool get isDesktop => viewportTier == ViewportTier.desktop;

  MobileTab get mobileTab => _mobileTab;
  MobileRecordsSubTab get mobileRecordsSubTab => _mobileRecordsSubTab;
  bool get mobileDrawerOpen => _mobileDrawerOpen;
  bool get homeLayoutEditing => _homeLayoutEditing;

  void setHomeLayoutEditing(bool value) {
    if (_homeLayoutEditing == value) return;
    _homeLayoutEditing = value;
    notifyListeners();
  }

  void toggleHomeLayoutEditing() {
    _homeLayoutEditing = !_homeLayoutEditing;
    notifyListeners();
  }
  MobileDrawerSection get mobileDrawerSection => _mobileDrawerSection;
  MobileSheetState? get mobileSheet =>
      _mobileSheetStack.isEmpty ? null : _mobileSheetStack.last;
  List<MobileSheetState> get mobileSheetStack =>
      List.unmodifiable(_mobileSheetStack);
  VlDockDetent get mobileDockDetent => _mobileDockDetent;
  int get addDoseOpenNonce => _addDoseOpenNonce;

  DualActiveSide get dualSide => _dualSide;
  double get dualSideRatio => _dualSideRatio.value;
  double get leftWidth => _leftWidth.value;
  double get rightWidth => _rightWidth.value;
  ValueListenable<double> get dualSideRatioListenable => _dualSideRatio;
  ValueListenable<double> get leftWidthListenable => _leftWidth;
  ValueListenable<double> get rightWidthListenable => _rightWidth;
  bool get leftVisible => _leftVisible;
  bool get rightVisible => _rightVisible;
  bool get leftShown =>
      isDual ? _dualSide == DualActiveSide.left : _leftVisible;
  bool get rightShown =>
      isDual ? _dualSide == DualActiveSide.right : _rightVisible;

  ActivitySection get activitySection => _activitySection;
  RightPanelTab get rightTab => _rightTab;
  List<WorkspaceTab> get openTabs => List.unmodifiable(_openTabs);
  String get activeTabId => _activeTabId;
  WorkspaceTab get activeTab => _openTabs.firstWhere(
    (t) => t.id == _activeTabId,
    orElse: () => _openTabs.first,
  );

  String? get addDosePresetDrugId => _addDosePresetDrugId;
  String? get addDosePresetPlanId => _addDosePresetPlanId;
  String? get editingDoseId => _editingDoseId;
  LabResult? get editingLab => _editingLab;
  DrugRecord? get editingCustomDrug => _editingCustomDrug;
  Plan? get editingPlan => _editingPlan;
  bool get editingPlanIsExisting => _editingPlanIsExisting;

  void resetForLock() {
    _persistTimer?.cancel();
    _persistTimer = null;
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    _hydrated = false;
  }

  Future<void> init([
    SharedPreferences? prefs,
    ValenceDatabase? database,
  ]) async {
    if (database != null) {
      _db = database;
      _ownsDb = false;
    } else if (_db == null) {
      _db = ValenceDatabase.inMemory();
      _ownsDb = true;
    }
    if (prefs != null) {
      await LegacyPrefsMigration.migrateIfNeeded(_db!, prefs);
    } else if (_ownsDb) {
      final sp = await SharedPreferences.getInstance();
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sp);
    }
    if (_hydrated) return;
    _hydrated = true;
    final raw = await _db!.getKv(ValenceDatabase.kvWorkbenchLayout);
    if (raw == null || raw.isEmpty) return;
    try {
      final p = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final lw = (p['leftWidth'] as num?)?.toDouble();
      if (lw != null && lw >= minLeftWidth && lw <= 520) _leftWidth.value = lw;
      final rw = (p['rightWidth'] as num?)?.toDouble();
      if (rw != null && rw >= minRightWidth && rw <= 520) {
        _rightWidth.value = rw;
      }
      if (p['leftVisible'] is bool) _leftVisible = p['leftVisible'] as bool;
      if (p['rightVisible'] is bool) _rightVisible = p['rightVisible'] as bool;
      final dsr = (p['dualSideRatio'] as num?)?.toDouble();
      if (dsr != null && dsr >= minDualSideRatio && dsr <= maxDualSideRatio) {
        _dualSideRatio.value = dsr;
      }
      final act = p['activitySection']?.toString();
      if (act == 'inventory') {
        _activitySection = ActivitySection.plans;
      } else if (act == 'interactions') {
        _activitySection = ActivitySection.tools;
      } else {
        for (final v in ActivitySection.values) {
          if (v.name == act) {
            _activitySection = v;
            break;
          }
        }
      }
      if (p['rightTab'] == 'inspector') {
        _rightTab = RightPanelTab.inspector;
      } else if (p['rightTab'] == 'calibration') {
        _rightTab = RightPanelTab.calibration;
      }
      notifyListeners();
    } on Object catch (e) {
      appLog('WorkbenchStore.init failed to parse saved layout: $e');
    }
  }

  void _persistLayout() {
    if (!_hydrated) return;
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 250), () {
      _persistTimer = null;
      unawaited(_writeLayoutNow());
    });
  }

  Future<void> flush() async {
    _persistTimer?.cancel();
    _persistTimer = null;
    await _writeLayoutNow();
  }

  Future<void> _writeLayoutNow() async {
    if (!_hydrated) return;
    try {
      final db = _db;
      if (db == null || db.isClosed) return;
      await db.setKv(
        ValenceDatabase.kvWorkbenchLayout,
        jsonEncode({
          'leftWidth': _leftWidth.value,
          'rightWidth': _rightWidth.value,
          'leftVisible': _leftVisible,
          'rightVisible': _rightVisible,
          'dualSideRatio': _dualSideRatio.value,
          'activitySection': _activitySection.name,
          'rightTab': _rightTab.name,
        }),
      );
    } on Object catch (e) {
      if (_db == null || _db!.isClosed) return;
      appLog('WorkbenchStore._writeLayoutNow failed: $e');
    }
  }

  /// Records width updates within the same [ViewportTier] without scheduling a
  /// post-frame rebuild during live desktop window dragging.
  bool syncViewportWidthQuietly(double width) {
    if ((width - _viewportWidth).abs() < 0.5) return false;
    final prevTier = viewportTier;
    final nextTier = VlScaleMetrics.fromWidth(width).tier;
    if (prevTier != nextTier) return true;
    _viewportWidth = width;
    return false;
  }

  void updateViewportWidth(double width) {
    if ((width - _viewportWidth).abs() < 0.5) return;
    final prevTier = viewportTier;
    _viewportWidth = width;
    final nextTier = viewportTier;
    if (prevTier == nextTier) return;
    // Snapshots from another layout tier are not meaningful.
    _navHistory.clear();
    if (nextTier != ViewportTier.phone) {
      _mobileDrawerOpen = false;
    }
    if (nextTier == ViewportTier.dual && prevTier == ViewportTier.desktop) {
      if (_leftVisible) {
        _dualSide = DualActiveSide.left;
      } else if (_rightVisible) {
        _dualSide = DualActiveSide.right;
      } else {
        _dualSide = DualActiveSide.none;
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _persistTimer?.cancel();
    _leftWidth.dispose();
    _rightWidth.dispose();
    _dualSideRatio.dispose();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }

  String _navigationSignature() {
    final tabs = _openTabs
        .map(
          (t) =>
              '${t.id}:${t.kind.name}:${t.pinned}:${t.title}:${t.subtitle}:${t.drugId}:${t.dayKey}:${t.feelingId}',
        )
        .join('|');
    return '${_activitySection.name}|${_dualSide.name}|$_leftVisible|$_rightVisible|${_rightTab.name}|$_activeTabId|$tabs';
  }

  void _recordNavigation() {
    if (_restoringNavigation || isMobile || !_hydrated) return;
    final signature = _navigationSignature();
    if (_navHistory.isNotEmpty && _navHistory.last.signature == signature) {
      return;
    }
    _navHistory.add(
      _WorkbenchBackState(
        signature: signature,
        activitySection: _activitySection,
        dualSide: _dualSide,
        leftVisible: _leftVisible,
        rightVisible: _rightVisible,
        rightTab: _rightTab,
        activeTabId: _activeTabId,
        tabs: List<WorkspaceTab>.unmodifiable(_openTabs),
      ),
    );
    if (_navHistory.length > 32) _navHistory.removeAt(0);
  }

  bool get canGoBack => !isMobile && _navHistory.isNotEmpty;

  /// Pops the previous navigation state. Returns false when the shell is at
  /// its root state and the system should handle back normally (exit).
  bool goBack() {
    while (_navHistory.isNotEmpty) {
      final state = _navHistory.removeLast();
      if (state.signature == _navigationSignature()) continue;
      _restoringNavigation = true;
      _activitySection = state.activitySection;
      _dualSide = state.dualSide;
      _leftVisible = state.leftVisible;
      _rightVisible = state.rightVisible;
      _rightTab = state.rightTab;
      _openTabs
        ..clear()
        ..addAll(state.tabs);
      _activeTabId = state.activeTabId;
      _restoringNavigation = false;
      _persistLayout();
      notifyListeners();
      return true;
    }
    return false;
  }

  void _openOrFocusTab(WorkspaceTab tab) {
    _recordNavigation();
    if (tab.kind != WorkspaceTabKind.curve) {
      _homeLayoutEditing = false;
    }
    final oldIdx = _openTabs.indexWhere((t) => t.id == _activeTabId);
    final idx = _openTabs.indexWhere((t) => t.id == tab.id);
    if (idx >= 0) {
      _tabSwitchDirection = (oldIdx < 0 || idx >= oldIdx) ? 1 : -1;
      _openTabs[idx] = _openTabs[idx].copyWith(
        title: tab.title,
        subtitle: tab.subtitle,
        drugId: tab.drugId,
        dayKey: tab.dayKey,
        feelingId: tab.feelingId,
      );
    } else {
      _tabSwitchDirection = 1;
      _openTabs.add(tab);
    }
    _activeTabId = tab.id;
  }

  void selectTab(String id) {
    final nextIdx = _openTabs.indexWhere((t) => t.id == id);
    if (nextIdx >= 0 && _activeTabId != id) {
      final oldIdx = _openTabs.indexWhere((t) => t.id == _activeTabId);
      _tabSwitchDirection = (oldIdx < 0 || nextIdx >= oldIdx) ? 1 : -1;
      _recordNavigation();
      _activeTabId = id;
      if (activeTab.kind != WorkspaceTabKind.curve) {
        _homeLayoutEditing = false;
      }
      notifyListeners();
    }
  }

  void closeTab(String id, {bool record = true}) {
    if (isMobile) {
      if (_mobileSheetStack.isNotEmpty) {
        _mobileSheetStack.removeLast();
      }
      if (id == 'add-dose') {
        _mobileDockDetent = VlDockDetent.docked;
      }
      notifyListeners();
      return;
    }
    final idx = _openTabs.indexWhere((t) => t.id == id);
    if (idx < 0 || _openTabs[idx].pinned) return;
    if (record) _recordNavigation();
    _openTabs.removeAt(idx);
    if (_activeTabId == id) {
      _activeTabId = _openTabs.isEmpty
          ? 'curve'
          : _openTabs[idx.clamp(0, _openTabs.length - 1)].id;
    }
    notifyListeners();
  }

  void closeOtherTabs(String keepId) {
    _recordNavigation();
    _openTabs.removeWhere((t) => !t.pinned && t.id != keepId);
    _activeTabId = _openTabs.any((t) => t.id == keepId) ? keepId : 'curve';
    notifyListeners();
  }

  /// Cycles desktop workspace tabs by [delta] (+1 next, -1 previous).
  void cycleTab(int delta) {
    if (isMobile || _openTabs.length <= 1) return;
    final idx = _openTabs.indexWhere((t) => t.id == _activeTabId);
    final start = idx < 0 ? 0 : idx;
    final nextIdx = (start + delta) % _openTabs.length;
    final resolvedIdx = nextIdx < 0 ? nextIdx + _openTabs.length : nextIdx;
    selectTab(_openTabs[resolvedIdx].id);
  }

  /// Closes the active desktop tab if it is not pinned.
  void closeActiveTab() {
    if (isMobile) return;
    final current = activeTab;
    if (current.pinned) return;
    closeTab(current.id);
  }

  void _pushMobileSheet(MobileSheetState next) {
    _homeLayoutEditing = false;
    if (_mobileSheetStack.isNotEmpty &&
        _mobileSheetStack.last.kind == next.kind &&
        _mobileSheetStack.last.drugId == next.drugId &&
        _mobileSheetStack.last.dayKey == next.dayKey &&
        _mobileSheetStack.last.feelingId == next.feelingId) {
      _mobileSheetStack[_mobileSheetStack.length - 1] = next;
    } else {
      _mobileSheetStack.add(next);
    }
  }

  void setMobileTab(MobileTab tab) {
    _mobileTab = tab;
    if (tab != MobileTab.curve) {
      _homeLayoutEditing = false;
    }
    _mobileDrawerOpen = false;
    _mobileSheetStack.clear();
    _mobileDockDetent = VlDockDetent.docked;
    notifyListeners();
  }

  void setMobileRecordsSubTab(MobileRecordsSubTab sub) {
    if (_mobileRecordsSubTab == sub) return;
    _mobileRecordsSubTab = sub;
    notifyListeners();
  }

  void setMobileDockDetent(VlDockDetent detent) {
    _mobileDockDetent = detent;
    if (detent != VlDockDetent.docked) {
      _mobileSheetStack.clear();
    }
    notifyListeners();
  }

  void setMobileDrawerOpen(bool open) {
    if (_mobileDrawerOpen == open) return;
    _mobileDrawerOpen = open;
    notifyListeners();
  }

  void toggleMobileDrawer() {
    _mobileDrawerOpen = !_mobileDrawerOpen;
    notifyListeners();
  }

  void setMobileDrawerSection(MobileDrawerSection section) {
    if (_mobileDrawerSection == section) return;
    _mobileDrawerDirection = section.index >= _mobileDrawerSection.index
        ? 1
        : -1;
    _mobileDrawerSection = section;
    notifyListeners();
  }

  void openSettingsPage(VlLocale locale) {
    if (isMobile) {
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.settings,
          title: getTvpMessages(locale).settings.title,
        ),
      );
      notifyListeners();
      return;
    }
    setActivitySection(ActivitySection.settings);
  }

  void openTimelineOptionsPage(VlLocale locale) {
    if (!isMobile) return;
    _mobileDrawerOpen = false;
    _pushMobileSheet(
      MobileSheetState(
        kind: MobileSheetKind.timelineOptions,
        title: getTvpMessages(locale).timelineHome.featureAdjustTitle,
      ),
    );
    notifyListeners();
  }

  void closeMobileSheet() {
    if (_mobileSheetStack.isEmpty) return;
    _mobileSheetStack.removeLast();
    notifyListeners();
  }

  void openCurveTab() {
    if (isMobile) {
      _mobileSheetStack.clear();
      _mobileDrawerOpen = false;
      _mobileDockDetent = VlDockDetent.docked;
      _mobileTab = MobileTab.curve;
      notifyListeners();
      return;
    }
    if (_activeTabId != 'curve') _recordNavigation();
    _activeTabId = 'curve';
    notifyListeners();
  }

  void clearAddDosePresets() {
    _addDosePresetDrugId = null;
    _addDosePresetPlanId = null;
  }

  void openAddDoseTab({
    String? presetDrugId,
    String? presetPlanId,
    required VlLocale locale,
  }) {
    _addDosePresetDrugId = presetDrugId;
    _addDosePresetPlanId = presetPlanId;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _mobileSheetStack.clear();
      _addDoseOpenNonce += 1;
      _mobileDockDetent = _mobileDockDetent == VlDockDetent.full
          ? VlDockDetent.full
          : VlDockDetent.half;
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'add-dose',
        kind: WorkspaceTabKind.addDose,
        title: getTvpMessages(locale).tabs.addDose,
        subtitle: 'DOSE',
      ),
    );
    notifyListeners();
  }

  void openLabSheet({LabResult? lab, required VlLocale locale}) {
    _editingLab = lab;
    if (isMobile) {
      _mobileDrawerOpen = false;
      final tabs = getTvpMessages(locale).tabs;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.editLab,
          title: lab != null ? tabs.editLab : tabs.addLab,
        ),
      );
      notifyListeners();
      return;
    }
    _rightTab = RightPanelTab.calibration;
    if (isDual) {
      _dualSide = DualActiveSide.right;
    } else {
      _rightVisible = true;
      _persistLayout();
    }
    notifyListeners();
  }

  void clearEditingLab() {
    _editingLab = null;
  }

  void openDrugDetailTab(
    DrugRecord drug,
    VlLocale locale, {
    VlSharedTitleSource? sharedTitle,
  }) {
    final localizedName = getDrugPrimaryName(drug, locale);
    if (isMobile) {
      if (_mobileSheetStack.isEmpty) {
        _mobileDrawerOpen = false;
      }
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.drugDetail,
          title: localizedName,
          drugId: drug.drugId,
          sharedTitle: sharedTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'drug:${drug.drugId}',
        kind: WorkspaceTabKind.drugDetail,
        title: localizedName,
        subtitle: drug.groupId.isNotEmpty
            ? drug.groupId
            : drug.source.name.toUpperCase(),
        drugId: drug.drugId,
      ),
    );
    notifyListeners();
  }

  void openDayDetail(
    DateTime day,
    VlLocale locale, {
    VlSharedTitleSource? sharedTitle,
  }) {
    final normalized = DateTime(day.year, day.month, day.day);
    final key = formatDayKey(normalized);
    final display = formatDayDisplay(normalized);
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.dayDetail,
          title: display,
          dayKey: key,
          sharedTitle: sharedTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'day:$key',
        kind: WorkspaceTabKind.dayDetail,
        title: display,
        subtitle: 'DAY',
        dayKey: key,
      ),
    );
    notifyListeners();
  }

  void openSubstanceStats(
    VlLocale locale, {
    Rect? sourceRect,
    VlSharedTitleSource? sharedTitle,
  }) {
    final title = getTvpMessages(locale).dashboard.myStatsTitle;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.substanceStats,
          title: title,
          sourceRect: sourceRect,
          sharedTitle: sharedTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'substance-stats',
        kind: WorkspaceTabKind.substanceStats,
        title: title,
        subtitle: 'STATS',
      ),
    );
    notifyListeners();
  }

  void openToleranceDetail(
    VlLocale locale, {
    Rect? sourceRect,
    VlSharedTitleSource? sharedTitle,
  }) {
    final title = getTvpMessages(locale).dashboard.toleranceTitle;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.toleranceDetail,
          title: title,
          sourceRect: sourceRect,
          sharedTitle: sharedTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'tolerance-detail',
        kind: WorkspaceTabKind.toleranceDetail,
        title: title,
        subtitle: 'TOL',
      ),
    );
    notifyListeners();
  }

  void startNewPlan(VlLocale locale) {
    final nowIso = DateTime.now().toIso8601String();
    _editingPlan = Plan(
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
    _editingPlanIsExisting = false;
    openPlanEditorTab(title: getTvpMessages(locale).tabs.planNew);
  }

  void startEditPlan(Plan plan, VlLocale locale) {
    _editingPlan = plan;
    _editingPlanIsExisting = true;
    final tabs = getTvpMessages(locale).tabs;
    final title = plan.name.isNotEmpty
        ? tabs.planEdit(plan.name)
        : tabs.planNew;
    openPlanEditorTab(title: title);
  }

  void openPlanEditorTab({required String title}) {
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(kind: MobileSheetKind.planEditor, title: title),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'plan-editor',
        kind: WorkspaceTabKind.planEditor,
        title: title,
        subtitle: 'PLAN',
      ),
    );
    notifyListeners();
  }

  void openCustomDrugTab({DrugRecord? drug, required VlLocale locale}) {
    _editingCustomDrug = drug;
    final msg = getTvpMessages(locale).tabs;
    final title = drug != null
        ? msg.customDrugEdit(getDrugPrimaryName(drug, locale))
        : msg.customDrugNew;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(kind: MobileSheetKind.customDrug, title: title),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'custom-drug',
        kind: WorkspaceTabKind.customDrug,
        title: title,
        subtitle: 'CUSTOM',
      ),
    );
    notifyListeners();
  }

  void openCreditsTab(VlLocale locale) {
    final msg = getTvpMessages(locale).tabs;
    if (isMobile) {
      if (_mobileSheetStack.isEmpty) {
        _mobileDrawerOpen = false;
      }
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.credits,
          title: msg.creditsMobileTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'credits',
        kind: WorkspaceTabKind.credits,
        title: msg.creditsTitle,
        subtitle: 'CREDITS',
      ),
    );
    notifyListeners();
  }

  void openEmergencyHotlines(VlLocale locale) {
    final title = getTvpMessages(locale).emergency.sheetTitle;
    if (isMobile) {
      if (_mobileSheetStack.isEmpty) {
        _mobileDrawerOpen = false;
      }
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.emergencyHotlines,
          title: title,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'emergency-hotlines',
        kind: WorkspaceTabKind.emergencyHotlines,
        title: title,
        subtitle: 'SOS',
      ),
    );
    notifyListeners();
  }

  void openHelpTab(VlLocale locale) {
    if (isMobile) {
      setMobileTab(MobileTab.help);
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'help',
        kind: WorkspaceTabKind.help,
        title: getTvpMessages(locale).tabs.helpTitle,
        subtitle: 'DDI',
      ),
    );
    notifyListeners();
  }

  /// Opens the DDI lookup in the standard mobile sheet host so it shares the
  /// same predictive-back, detent and close behavior as the other sheets.
  void openInteractionsSheet(String title, {bool closeDrawer = true}) {
    if (closeDrawer) _mobileDrawerOpen = false;
    _pushMobileSheet(
      MobileSheetState(kind: MobileSheetKind.interactions, title: title),
    );
    notifyListeners();
  }

  /// Opens Drug-Drug Interaction lookup from the Tools sidebar card:
  /// pushes a `VlPushPage` on mobile (preserving the open sidebar underneath
  /// so Back returns straight to Tools) and opens the DDI tab on desktop.
  void openToolInteractions(VlLocale locale) {
    if (isMobile) {
      openInteractionsSheet(
        getTvpMessages(locale).feelings.ddiNavLabel,
        closeDrawer: false,
      );
      return;
    }
    openDdiLookupTab(locale);
  }

  void openDdiLookupTab(VlLocale locale) {
    if (isMobile) return;
    final msg = getTvpMessages(locale);
    final count = 0; // Title dynamically updated in _localizedTabTitle.
    _openOrFocusTab(
      WorkspaceTab(
        id: 'ddi-lookup',
        kind: WorkspaceTabKind.ddiLookup,
        title: msg.help.interactionsTitle(count),
        subtitle: 'DDI',
      ),
    );
    notifyListeners();
  }

  void openFeelingsWorkspace(VlLocale locale) {
    if (isMobile) return;
    final fMsg = getTvpMessages(locale).feelings;
    _openOrFocusTab(
      WorkspaceTab(
        id: 'feelings-workspace',
        kind: WorkspaceTabKind.feelings,
        title: fMsg.sectionTitle,
        subtitle: 'VALENCE',
      ),
    );
    notifyListeners();
  }

  void openFeelingCanvasPage(VlLocale locale, {Rect? sourceRect}) {
    final fMsg = getTvpMessages(locale).feelings;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.feelingCanvas,
          title: fMsg.fullCanvasTitle,
          sourceRect: sourceRect,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'feeling-canvas',
        kind: WorkspaceTabKind.feelingCanvas,
        title: fMsg.fullCanvasTitle,
        subtitle: 'VALENCE',
      ),
    );
    notifyListeners();
  }

  void openFeelingNotePage(VlLocale locale) {
    final fMsg = getTvpMessages(locale).feelings;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.feelingNote,
          title: fMsg.noteEditorTitle,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'feeling-note',
        kind: WorkspaceTabKind.feelingNote,
        title: fMsg.noteEditorTitle,
        subtitle: 'VALENCE',
      ),
    );
    notifyListeners();
  }

  void openFeelingInspector(String feelingId, VlLocale locale) {
    final fMsg = getTvpMessages(locale).feelings;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.feelingDetail,
          title: fMsg.inspectFeelingTitle,
          feelingId: feelingId,
        ),
      );
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: 'feeling:$feelingId',
        kind: WorkspaceTabKind.feelingDetail,
        title: fMsg.inspectFeelingTitle,
        subtitle: 'FEELING',
        feelingId: feelingId,
      ),
    );
    notifyListeners();
  }

  void _openModulePage({
    required MobileSheetKind mobileKind,
    required WorkspaceTabKind desktopKind,
    required String tabId,
    required String title,
    required String subtitle,
    bool closeDrawer = true,
  }) {
    if (isMobile) {
      if (closeDrawer) _mobileDrawerOpen = false;
      _pushMobileSheet(MobileSheetState(kind: mobileKind, title: title));
      notifyListeners();
      return;
    }
    _openOrFocusTab(
      WorkspaceTab(
        id: tabId,
        kind: desktopKind,
        title: title,
        subtitle: subtitle,
      ),
    );
    notifyListeners();
  }

  void openInventoryPage(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.inventory,
    desktopKind: WorkspaceTabKind.inventory,
    tabId: 'inventory',
    title: getTvpMessages(locale).onboardingInventory.inventoryTitle,
    subtitle: 'STOCK',
  );

  void openInsightAdherence(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightAdherence,
    desktopKind: WorkspaceTabKind.insightAdherence,
    tabId: 'insight-adherence',
    title: getTvpMessages(locale).insightsTools.adherenceTitle,
    subtitle: 'INSIGHT',
  );

  void openInsightInBody(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightInBody,
    desktopKind: WorkspaceTabKind.insightInBody,
    tabId: 'insight-inbody',
    title: getTvpMessages(locale).insightsTools.inBodyTitle,
    subtitle: 'INSIGHT',
  );

  void openInsightReceptorLoad(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightReceptorLoad,
    desktopKind: WorkspaceTabKind.insightReceptorLoad,
    tabId: 'insight-receptor-load',
    title: getTvpMessages(locale).insightsTools.receptorLoadTitle,
    subtitle: 'INSIGHT',
  );

  void openInsightPatterns(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightPatterns,
    desktopKind: WorkspaceTabKind.insightPatterns,
    tabId: 'insight-patterns',
    title: getTvpMessages(locale).insightsTools.patternsTitle,
    subtitle: 'INSIGHT',
  );

  void openInsightMoodTriggers(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightMoodTriggers,
    desktopKind: WorkspaceTabKind.insightMoodTriggers,
    tabId: 'insight-mood-triggers',
    title: getTvpMessages(locale).feelings.moodTriggersTitle,
    subtitle: 'MOOD',
  );

  void openInsightReports(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.insightReports,
    desktopKind: WorkspaceTabKind.insightReports,
    tabId: 'insight-reports',
    title: getTvpMessages(locale).insightsTools.reportsTitle,
    subtitle: 'REPORT',
  );

  void openToolPillbox(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolPillbox,
    desktopKind: WorkspaceTabKind.toolPillbox,
    tabId: 'tool-pillbox',
    title: getTvpMessages(locale).insightsTools.toolPillboxTitle,
    subtitle: 'TOOL',
    closeDrawer: false,
  );

  void openToolHalfLife(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolHalfLife,
    desktopKind: WorkspaceTabKind.toolHalfLife,
    tabId: 'tool-halflife',
    title: getTvpMessages(locale).insightsTools.toolHalfLifeTitle,
    subtitle: 'PK',
    closeDrawer: false,
  );

  void openToolSteadyState(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolSteadyState,
    desktopKind: WorkspaceTabKind.toolSteadyState,
    tabId: 'tool-steadystate',
    title: getTvpMessages(locale).insightsTools.toolSteadyStateTitle,
    subtitle: 'PK',
    closeDrawer: false,
  );

  void openToolInjection(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolInjection,
    desktopKind: WorkspaceTabKind.toolInjection,
    tabId: 'tool-injection',
    title: getTvpMessages(locale).insightsTools.toolInjectionTitle,
    subtitle: 'DEPOT',
    closeDrawer: false,
  );

  void openToolPharmacologySearch(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolPharmacologySearch,
    desktopKind: WorkspaceTabKind.toolPharmacologySearch,
    tabId: 'tool-pharmacology-search',
    title: getTvpMessages(locale).insightsTools.toolPharmSearchTitle,
    subtitle: 'SEARCH',
    closeDrawer: false,
  );

  void openToolReceptorSearch(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolReceptorSearch,
    desktopKind: WorkspaceTabKind.toolReceptorSearch,
    tabId: 'tool-receptor-search',
    title: getTvpMessages(locale).insightsTools.toolReceptorSearchTitle,
    subtitle: 'TARGET',
    closeDrawer: false,
  );

  void openToolDiazepamEq(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolDiazepamEq,
    desktopKind: WorkspaceTabKind.toolDiazepamEq,
    tabId: 'tool-diazepam-eq',
    title: getTvpMessages(locale).insightsTools.toolDiazepamTitle,
    subtitle: 'BZD',
    closeDrawer: false,
  );

  void openToolOpioidMme(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolOpioidMme,
    desktopKind: WorkspaceTabKind.toolOpioidMme,
    tabId: 'tool-opioid-mme',
    title: getTvpMessages(locale).insightsTools.toolOpioidMmeTitle,
    subtitle: 'MME',
    closeDrawer: false,
  );

  void openToolSolutionCalc(VlLocale locale) => _openModulePage(
    mobileKind: MobileSheetKind.toolSolutionCalc,
    desktopKind: WorkspaceTabKind.toolSolutionCalc,
    tabId: 'tool-solution-calc',
    title: getTvpMessages(locale).insightsTools.toolSolutionTitle,
    subtitle: 'SOL',
    closeDrawer: false,
  );

  void openDoseInspector(String doseId, VlLocale locale) {
    _editingDoseId = doseId;
    if (isMobile) {
      _mobileDrawerOpen = false;
      _pushMobileSheet(
        MobileSheetState(
          kind: MobileSheetKind.editDose,
          title: getTvpMessages(locale).tabs.editDose,
        ),
      );
      notifyListeners();
      return;
    }
    _recordNavigation();
    _rightTab = RightPanelTab.inspector;
    if (isDual) {
      _dualSide = DualActiveSide.right;
    } else {
      _rightVisible = true;
      _persistLayout();
    }
    notifyListeners();
  }

  void clearEditingDose() {
    if (_editingDoseId == null) return;
    _editingDoseId = null;
    notifyListeners();
  }

  void setActivitySection(ActivitySection section) {
    _recordNavigation();
    if (isDual) {
      if (_activitySection == section && _dualSide == DualActiveSide.left) {
        _dualSide = DualActiveSide.none;
      } else {
        if (section != _activitySection) {
          _activityDirection = section.index >= _activitySection.index ? 1 : -1;
        }
        _activitySection = section;
        _dualSide = DualActiveSide.left;
      }
      _persistLayout();
      notifyListeners();
      return;
    }
    if (_activitySection == section && _leftVisible) {
      _leftVisible = false;
    } else {
      if (section != _activitySection) {
        _activityDirection = section.index >= _activitySection.index ? 1 : -1;
      }
      _activitySection = section;
      _leftVisible = true;
    }
    _persistLayout();
    notifyListeners();
  }

  void toggleLeftPanel() {
    _recordNavigation();
    if (isDual) {
      _dualSide = _dualSide == DualActiveSide.left
          ? DualActiveSide.none
          : DualActiveSide.left;
      notifyListeners();
      return;
    }
    _leftVisible = !_leftVisible;
    _persistLayout();
    notifyListeners();
  }

  void toggleRightPanel({bool record = true}) {
    if (record) _recordNavigation();
    if (isDual) {
      _dualSide = _dualSide == DualActiveSide.right
          ? DualActiveSide.none
          : DualActiveSide.right;
      notifyListeners();
      return;
    }
    _rightVisible = !_rightVisible;
    _persistLayout();
    notifyListeners();
  }

  void setRightTab(RightPanelTab tab) {
    if (_rightTab == tab) return;
    _recordNavigation();
    _rightTab = tab;
    _persistLayout();
    notifyListeners();
  }

  void setLeftWidth(double w) {
    final next = w.clamp(minLeftWidth, 520.0);
    if ((next - _leftWidth.value).abs() < 0.01) return;
    _leftWidth.value = next;
    _persistLayout();
  }

  void setRightWidth(double w) {
    final next = w.clamp(minRightWidth, 520.0);
    if ((next - _rightWidth.value).abs() < 0.01) return;
    _rightWidth.value = next;
    _persistLayout();
  }

  void setDualSideRatio(double ratio) {
    final clamped = ratio.clamp(minDualSideRatio, maxDualSideRatio);
    final next = (clamped * 1000).roundToDouble() / 1000;
    if ((next - _dualSideRatio.value).abs() < 0.0001) return;
    _dualSideRatio.value = next;
    _persistLayout();
  }

  void resetSplitLayout() {
    _leftWidth.value = defaultLeftWidth;
    _rightWidth.value = defaultRightWidth;
    _leftVisible = true;
    _rightVisible = true;
    _dualSideRatio.value = defaultDualSideRatio;
    _dualSide = DualActiveSide.left;
    _persistLayout();
    notifyListeners();
  }
}

class _WorkbenchBackState {
  const _WorkbenchBackState({
    required this.signature,
    required this.activitySection,
    required this.dualSide,
    required this.leftVisible,
    required this.rightVisible,
    required this.rightTab,
    required this.activeTabId,
    required this.tabs,
  });

  final String signature;
  final ActivitySection activitySection;
  final DualActiveSide dualSide;
  final bool leftVisible;
  final bool rightVisible;
  final RightPanelTab rightTab;
  final String activeTabId;
  final List<WorkspaceTab> tabs;
}
