import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/ui/feeling_inspector_view.dart';
import '../../features/feelings/ui/feeling_push_pages.dart';
import '../../features/feelings/ui/feelings_insights_view.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/workbench_store.dart';
import '../panels/dose_history_panel.dart';
import '../panels/drug_library_panel.dart';
import '../panels/plan_list_panel.dart';
import '../panels/settings_panel.dart';
import '../panels/substance_colors_panel.dart';
import '../views/credits_view.dart';
import '../views/curve_workspace.dart';
import '../views/custom_drug_view.dart';
import '../views/day_detail_view.dart';
import '../views/dose_edit_view.dart';
import '../views/dose_form_view.dart';
import '../views/drug_detail_view.dart';
import '../views/help_view.dart';
import '../views/insights/insights_detail_views.dart';
import '../views/insights/mood_triggers_insights_view.dart';
import '../views/inventory/inventory_view.dart';
import '../views/lab_form_view.dart';
import '../views/plan_editor_view.dart';
import '../views/substance_stats_view.dart';
import '../views/timeline/timeline_options_page.dart';
import '../views/tolerance_detail_view.dart';
import '../views/tools/pk_calculators_views.dart';
import '../views/tools/search_and_conversion_views.dart';
import '../views/tools/tools_hub_view.dart';
import '../widgets/emergency_help_sheet.dart';

/// Shared banner rendered when the pharmacological engine fails to initialize.
class EngineInitErrorBanner extends StatelessWidget {
  const EngineInitErrorBanner({
    super.key,
    required this.prefix,
    required this.error,
    this.horizontalPadding = 14,
  });

  final String prefix;
  final String error;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: t.danger.soft,
        border: Border(bottom: BorderSide(color: t.danger.base)),
      ),
      child: Text(
        '$prefix$error',
        style: TextStyle(
          color: t.danger.text,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

Plan createFallbackEmptyPlan() {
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

/// Resolves the desktop left-sidebar content for the active activity section.
Widget buildLeftSidebarPanel(ValenceAppController ctrl) {
  final wb = ctrl.workbench;
  final loc = ctrl.locale.locale;
  return switch (wb.activitySection) {
    ActivitySection.history => const DoseHistoryPanel(),
    ActivitySection.feelings => const FeelingsSidebarPanel(),
    ActivitySection.library => const DrugLibraryPanel(),
    ActivitySection.plans => PlanListPanel(
      onStartNewPlan: () => wb.startNewPlan(loc),
      onEditPlan: (p) => wb.startEditPlan(p, loc),
    ),
    ActivitySection.tools => const ToolsHubView(inSidebar: true),
    ActivitySection.colors => const SubstanceColorsPanel(),
    ActivitySection.help => const HelpView(inSidebar: true),
    ActivitySection.credits => const CreditsView(inSidebar: true),
    ActivitySection.settings => const SettingsPanel(),
  };
}

/// Resolves the body widget for an open desktop workspace [tab].
Widget buildWorkspaceTabBody(
  ValenceAppController ctrl,
  WorkspaceTab tab, {
  required bool isMobile,
}) {
  final wb = ctrl.workbench;
  return switch (tab.kind) {
    WorkspaceTabKind.curve => CurveWorkspace(isDesktopSurface: !isMobile),
    WorkspaceTabKind.addDose => const DoseFormView(),
    WorkspaceTabKind.drugDetail => DrugDetailView(
      key: ValueKey(tab.id),
      drugId: tab.drugId ?? '',
    ),
    WorkspaceTabKind.dayDetail => DayDetailView(
      key: ValueKey(tab.id),
      dayKey: tab.dayKey ?? '',
    ),
    WorkspaceTabKind.substanceStats => const SubstanceStatsView(),
    WorkspaceTabKind.toleranceDetail => const ToleranceDetailView(),
    WorkspaceTabKind.planEditor => _buildPlanEditor(
      wb,
      keyPrefix: 'plan',
      inSheet: isMobile,
      onDone: isMobile ? wb.closeMobileSheet : () => wb.closeTab('plan-editor'),
    ),
    WorkspaceTabKind.credits => const CreditsView(),
    WorkspaceTabKind.help => const HelpView(),
    WorkspaceTabKind.ddiLookup => InteractionsLookupView(ctrl: ctrl),
    WorkspaceTabKind.feelings => const FeelingsWorkspaceView(),
    WorkspaceTabKind.feelingCanvas => FeelingFullCanvasPage(
      onDone: () => wb.closeTab('feeling-canvas'),
    ),
    WorkspaceTabKind.feelingNote => FeelingNoteEditorPage(
      onDone: () => wb.closeTab('feeling-note'),
    ),
    WorkspaceTabKind.feelingDetail => FeelingInspectorView(
      key: ValueKey(tab.id),
      feelingId: tab.feelingId ?? '',
      onClose: () => wb.closeTab(tab.id),
    ),
    WorkspaceTabKind.customDrug => const CustomDrugView(),
    WorkspaceTabKind.emergencyHotlines => const EmergencyHotlinesView(),
    WorkspaceTabKind.inventory => const InventoryView(),
    WorkspaceTabKind.insightAdherence => const AdherenceInsightsView(),
    WorkspaceTabKind.insightInBody => const InBodyInsightsView(),
    WorkspaceTabKind.insightReceptorLoad => const ReceptorLoadInsightsView(),
    WorkspaceTabKind.insightPatterns => const PatternsInsightsView(),
    WorkspaceTabKind.insightMoodTriggers => const MoodTriggersInsightsView(),
    WorkspaceTabKind.insightReports => const ReportExportView(),
    WorkspaceTabKind.toolPillbox => const PillboxIdentifyToolView(),
    WorkspaceTabKind.toolHalfLife => const HalfLifeCalculatorView(),
    WorkspaceTabKind.toolSteadyState => const SteadyStateCalculatorView(),
    WorkspaceTabKind.toolInjection => const InjectionLevelToolView(),
    WorkspaceTabKind.toolPharmacologySearch =>
      const PharmacologySearchToolView(),
    WorkspaceTabKind.toolReceptorSearch => const ReceptorSearchToolView(),
    WorkspaceTabKind.toolDiazepamEq => const DiazepamEquivalentToolView(),
    WorkspaceTabKind.toolOpioidMme => const OpioidMmeToolView(),
    WorkspaceTabKind.toolSolutionCalc => const SolutionCalculatorView(),
  };
}

/// Resolves the localized header title for a mobile pushed sheet.
String resolveMobileSheetTitle(
  MobileSheetState sheet,
  ValenceAppController ctrl,
) {
  final wb = ctrl.workbench;
  final msg = ctrl.messages;
  final loc = ctrl.locale.locale;
  return switch (sheet.kind) {
    MobileSheetKind.addDose => msg.tabs.addDose,
    MobileSheetKind.editDose => msg.tabs.editDose,
    MobileSheetKind.editLab =>
      wb.editingLab != null ? msg.tabs.editLab : msg.tabs.addLab,
    MobileSheetKind.drugDetail => resolveDisplayDrugName(
      sheet.drugId ?? '',
      sheet.title,
      ctrl.engine.allDrugs,
      loc,
    ),
    MobileSheetKind.dayDetail => sheet.title,
    MobileSheetKind.substanceStats => msg.dashboard.myStatsTitle,
    MobileSheetKind.toleranceDetail => msg.dashboard.toleranceTitle,
    MobileSheetKind.settings => msg.settings.title,
    MobileSheetKind.credits => msg.tabs.creditsMobileTitle,
    MobileSheetKind.customDrug =>
      wb.editingCustomDrug != null
          ? msg.tabs.customDrugEdit(
              getDrugPrimaryName(wb.editingCustomDrug!, loc),
            )
          : msg.tabs.customDrugNew,
    MobileSheetKind.planEditor => sheet.title,
    MobileSheetKind.emergencyHotlines => msg.emergency.sheetTitle,
    MobileSheetKind.interactions => sheet.title,
    MobileSheetKind.feelingCanvas => msg.feelings.fullCanvasTitle,
    MobileSheetKind.feelingNote => msg.feelings.noteEditorTitle,
    MobileSheetKind.feelingDetail => msg.feelings.inspectFeelingTitle,
    MobileSheetKind.timelineOptions => msg.timelineHome.featureAdjustTitle,
    MobileSheetKind.inventory => msg.onboardingInventory.inventoryTitle,
    MobileSheetKind.insightAdherence => msg.insightsTools.adherenceTitle,
    MobileSheetKind.insightInBody => msg.insightsTools.inBodyTitle,
    MobileSheetKind.insightReceptorLoad => msg.insightsTools.receptorLoadTitle,
    MobileSheetKind.insightPatterns => msg.insightsTools.patternsTitle,
    MobileSheetKind.insightMoodTriggers => msg.feelings.moodTriggersTitle,
    MobileSheetKind.insightReports => ctrl.prefs.isFeelingsOnlyMode
        ? msg.feelings.moodReportTitle
        : msg.insightsTools.reportsTitle,
    MobileSheetKind.toolPillbox => msg.insightsTools.toolPillboxTitle,
    MobileSheetKind.toolHalfLife => msg.insightsTools.toolHalfLifeTitle,
    MobileSheetKind.toolSteadyState => msg.insightsTools.toolSteadyStateTitle,
    MobileSheetKind.toolInjection => msg.insightsTools.toolInjectionTitle,
    MobileSheetKind.toolPharmacologySearch =>
      msg.insightsTools.toolPharmSearchTitle,
    MobileSheetKind.toolReceptorSearch =>
      msg.insightsTools.toolReceptorSearchTitle,
    MobileSheetKind.toolDiazepamEq => msg.insightsTools.toolDiazepamTitle,
    MobileSheetKind.toolOpioidMme => msg.insightsTools.toolOpioidMmeTitle,
    MobileSheetKind.toolSolutionCalc => msg.insightsTools.toolSolutionTitle,
  };
}

/// Resolves the body widget for a mobile pushed sheet.
Widget buildMobileSheetBody(
  MobileSheetState sheet,
  ValenceAppController ctrl, {
  required VoidCallback onClose,
}) {
  final wb = ctrl.workbench;
  return switch (sheet.kind) {
    MobileSheetKind.addDose => const DoseFormView(inSheet: true),
    MobileSheetKind.editDose => const DoseEditView(inSheet: true),
    MobileSheetKind.editLab => const LabFormView(),
    MobileSheetKind.drugDetail => DrugDetailView(
      key: ValueKey('sheet-drug-${sheet.drugId ?? ''}'),
      drugId: sheet.drugId ?? '',
    ),
    MobileSheetKind.dayDetail => DayDetailView(
      key: ValueKey('sheet-day-${sheet.dayKey ?? ''}'),
      dayKey: sheet.dayKey ?? '',
      inSheet: true,
    ),
    MobileSheetKind.substanceStats => const SubstanceStatsView(inSheet: true),
    MobileSheetKind.toleranceDetail => const ToleranceDetailView(inSheet: true),
    MobileSheetKind.planEditor => _buildPlanEditor(
      wb,
      keyPrefix: 'sheet-plan',
      inSheet: true,
      onDone: onClose,
    ),
    MobileSheetKind.settings => const SettingsPanel(
      hideHeader: true,
      inPushPage: true,
    ),
    MobileSheetKind.credits => const CreditsView(inSheet: true),
    MobileSheetKind.customDrug => const CustomDrugView(inSheet: true),
    MobileSheetKind.emergencyHotlines => const EmergencyHotlinesView(
      inSheet: true,
    ),
    MobileSheetKind.interactions => InteractionsLookupSheet(ctrl: ctrl),
    MobileSheetKind.feelingCanvas => FeelingFullCanvasPage(onDone: onClose),
    MobileSheetKind.feelingNote => FeelingNoteEditorPage(onDone: onClose),
    MobileSheetKind.feelingDetail => FeelingInspectorView(
      key: ValueKey('sheet-feeling-${sheet.feelingId ?? ''}'),
      feelingId: sheet.feelingId ?? '',
      inSheet: true,
      onClose: onClose,
    ),
    MobileSheetKind.timelineOptions => const TimelineOptionsPage(),
    MobileSheetKind.inventory => const InventoryView(inSheet: true),
    MobileSheetKind.insightAdherence =>
      const AdherenceInsightsView(inSheet: true),
    MobileSheetKind.insightInBody => const InBodyInsightsView(inSheet: true),
    MobileSheetKind.insightReceptorLoad =>
      const ReceptorLoadInsightsView(inSheet: true),
    MobileSheetKind.insightPatterns => const PatternsInsightsView(inSheet: true),
    MobileSheetKind.insightMoodTriggers =>
      const MoodTriggersInsightsView(inSheet: true),
    MobileSheetKind.insightReports => const ReportExportView(inSheet: true),
    MobileSheetKind.toolPillbox =>
      const PillboxIdentifyToolView(inSheet: true),
    MobileSheetKind.toolHalfLife => const HalfLifeCalculatorView(inSheet: true),
    MobileSheetKind.toolSteadyState =>
      const SteadyStateCalculatorView(inSheet: true),
    MobileSheetKind.toolInjection =>
      const InjectionLevelToolView(inSheet: true),
    MobileSheetKind.toolPharmacologySearch =>
      const PharmacologySearchToolView(inSheet: true),
    MobileSheetKind.toolReceptorSearch =>
      const ReceptorSearchToolView(inSheet: true),
    MobileSheetKind.toolDiazepamEq =>
      const DiazepamEquivalentToolView(inSheet: true),
    MobileSheetKind.toolOpioidMme => const OpioidMmeToolView(inSheet: true),
    MobileSheetKind.toolSolutionCalc =>
      const SolutionCalculatorView(inSheet: true),
  };
}

/// Whether [kind] manages its own internal scroll area inside `VlPushPage`.
bool mobileSheetSelfScrolls(MobileSheetKind kind) =>
    kind == MobileSheetKind.interactions ||
    kind == MobileSheetKind.settings ||
    kind == MobileSheetKind.feelingCanvas ||
    kind == MobileSheetKind.feelingNote;

Widget _buildPlanEditor(
  WorkbenchStore wb, {
  required String keyPrefix,
  required bool inSheet,
  required VoidCallback onDone,
}) {
  final plan = wb.editingPlan ?? createFallbackEmptyPlan();
  return PlanEditorView(
    key: ValueKey('$keyPrefix-${plan.id}'),
    inSheet: inSheet,
    initialPlan: plan,
    isEditingExisting: wb.editingPlanIsExisting,
    onDone: onDone,
  );
}
