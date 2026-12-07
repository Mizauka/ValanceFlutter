import '../engine/index.dart';

class CreditEntryText {
  const CreditEntryText({
    required this.id,
    required this.title,
    required this.subtitle,
    this.url,
    required this.description,
    required this.tags,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? url;
  final String description;
  final List<String> tags;
}

class NavMobileDockMessages {
  const NavMobileDockMessages({
    required this.curve,
    required this.records,
    required this.calibration,
    required this.help,
  });

  final String curve;
  final String records;
  final String calibration;
  final String help;
}

class NavMobileSubTabsMessages {
  const NavMobileSubTabsMessages({required this.history, required this.plans});

  final String history;
  final String plans;
}

class NavActivityMessages {
  const NavActivityMessages({
    required this.library,
    required this.history,
    required this.plans,
    required this.colors,
    required this.help,
    required this.credits,
    required this.settings,
  });

  final String library;
  final String history;
  final String plans;
  final String colors;
  final String help;
  final String credits;
  final String settings;
}

class NavMessages {
  const NavMessages({
    required this.mobileDock,
    required this.mobileSubTabs,
    required this.activity,
  });

  final NavMobileDockMessages mobileDock;
  final NavMobileSubTabsMessages mobileSubTabs;
  final NavActivityMessages activity;
}

class AppSashMessages {
  const AppSashMessages({
    required this.sashDual,
    required this.sashLeft,
    required this.sashRight,
  });

  final String sashDual;
  final String sashLeft;
  final String sashRight;
}

class TitleBarMobileMessages {
  const TitleBarMobileMessages({
    required this.curvePk,
    required this.curveEffect,
    required this.curveBoth,
    required this.recordsHistory,
    required this.recordsPlans,
    required this.calibration,
    required this.help,
  });

  final String curvePk;
  final String curveEffect;
  final String curveBoth;
  final String recordsHistory;
  final String recordsPlans;
  final String calibration;
  final String help;
}

class TitleBarDesktopMessages {
  const TitleBarDesktopMessages({
    required this.recordsSuffix,
    required this.fallbackRecords,
  });

  final String Function(int count) recordsSuffix;
  final String Function(int count) fallbackRecords;
}

class TitleBarQuickActionsMessages {
  const TitleBarQuickActionsMessages({
    required this.newPlan,
    required this.addLab,
    required this.logDose,
  });

  final String newPlan;
  final String addLab;
  final String logDose;
}

class TitleBarMessages {
  const TitleBarMessages({
    required this.mobile,
    required this.desktop,
    required this.quickActions,
    required this.leftTitleMobile,
    required this.leftTitleDesktop,
    required this.rightTitleDesktop,
  });

  final TitleBarMobileMessages mobile;
  final TitleBarDesktopMessages desktop;
  final TitleBarQuickActionsMessages quickActions;
  final String leftTitleMobile;
  final String leftTitleDesktop;
  final String rightTitleDesktop;
}

class TabBarMessages {
  const TabBarMessages({required this.cleanTabs, required this.cleanTabsTitle});

  final String cleanTabs;
  final String cleanTabsTitle;
}

class TabsMessages {
  const TabsMessages({
    required this.curve,
    required this.addDose,
    required this.planNew,
    required this.planEdit,
    required this.customDrugNew,
    required this.customDrugEdit,
    required this.creditsTitle,
    required this.creditsMobileTitle,
    required this.helpTitle,
    required this.editLab,
    required this.addLab,
    required this.editDose,
  });

  final String curve;
  final String addDose;
  final String planNew;
  final String Function(String name) planEdit;
  final String customDrugNew;
  final String Function(String name) customDrugEdit;
  final String creditsTitle;
  final String creditsMobileTitle;
  final String helpTitle;
  final String editLab;
  final String addLab;
  final String editDose;
}

class StatusBarMessages {
  const StatusBarMessages({
    required this.ouKalman,
    required this.ratio,
    required this.pkAndEff,
    required this.effOnly,
    required this.pkOnly,
    required this.dosesAndLabs,
    required this.weightChip,
    required this.followSystem,
    required this.lightHex,
    required this.darkHex,
  });

  final String ouKalman;
  final String ratio;
  final String Function(int pkCount, int effCount) pkAndEff;
  final String Function(int effCount) effOnly;
  final String Function(int pkCount) pkOnly;
  final String Function(int doses, int labs) dosesAndLabs;
  final String Function(num weight) weightChip;
  final String followSystem;
  final String Function(String hex) lightHex;
  final String Function(String hex) darkHex;
}

class ErrorMessages {
  const ErrorMessages({
    required this.engineInitPrefix,
    required this.engineInitFallback,
    required this.simulationFailed,
    required this.invalidJson,
    required this.unknownError,
    required this.saveFailed,
  });

  final String engineInitPrefix;
  final String engineInitFallback;
  final String simulationFailed;
  final String invalidJson;
  final String unknownError;
  final String saveFailed;
}

class HistoryMessages {
  const HistoryMessages({
    required this.title,
    required this.recordBtn,
    required this.recordBtnTitle,
    required this.searchPlaceholder,
    required this.timelineLabel,
    required this.countText,
    required this.emptyFiltered,
    required this.emptyDefault,
    required this.emptyDesc,
    required this.loadMore,
    required this.uncategorized,
  });

  final String title;
  final String recordBtn;
  final String recordBtnTitle;
  final String searchPlaceholder;
  final String timelineLabel;
  final String Function(int count) countText;
  final String emptyFiltered;
  final String emptyDefault;
  final String emptyDesc;
  final String Function(int remaining) loadMore;
  final String uncategorized;
}

class LibraryMessages {
  const LibraryMessages({
    required this.title,
    required this.customBtn,
    required this.customBtnTitle,
    required this.searchPlaceholder,
    required this.emptyTitle,
    required this.loadMore,
  });

  final String title;
  final String customBtn;
  final String customBtnTitle;
  final String searchPlaceholder;
  final String emptyTitle;
  final String Function(int remaining) loadMore;
}

class PlansMessages {
  const PlansMessages({
    required this.title,
    required this.newBtn,
    required this.searchPlaceholder,
    required this.clearSearchTitle,
    required this.savedLabel,
    required this.countText,
    required this.emptyTitle,
    required this.emptyDesc,
    required this.unnamed,
    required this.dosesCountDesc,
    required this.applyTitle,
    required this.deleteTitle,
    required this.appliedToast,
    required this.emptyPlanToast,
    required this.deletedToast,
    required this.savedToast,
  });

  final String title;
  final String newBtn;
  final String searchPlaceholder;
  final String clearSearchTitle;
  final String savedLabel;
  final String Function(int count) countText;
  final String emptyTitle;
  final String emptyDesc;
  final String unnamed;
  final String Function(int count) dosesCountDesc;
  final String applyTitle;
  final String deleteTitle;
  final String Function(String name, int count) appliedToast;
  final String emptyPlanToast;
  final String Function(String name) deletedToast;
  final String Function(String name) savedToast;
}

class RightPanelToasts {
  const RightPanelToasts({
    required this.labUpdated,
    required this.labAdded,
    required this.labDeleted,
    required this.labsCleared,
    required this.doseUpdated,
    required this.doseDeleted,
  });

  final String labUpdated;
  final String labAdded;
  final String labDeleted;
  final String labsCleared;
  final String doseUpdated;
  final String doseDeleted;
}

class RightPanelMessages {
  const RightPanelMessages({
    required this.tabCalibration,
    required this.tabInspector,
    required this.addBtn,
    required this.collapseBtn,
    required this.posteriorModel,
    required this.modelRatio,
    required this.modelOuKalman,
    required this.descOuKalman,
    required this.descRatio,
    required this.hrtTargetTitle,
    required this.hrtTargetReset,
    required this.hrtModeNone,
    required this.hrtModeFeminizing,
    required this.hrtModeMasculinizing,
    required this.bandLow,
    required this.bandMid,
    required this.bandHigh,
    required this.zoneBelow,
    required this.zoneLow,
    required this.zoneMid,
    required this.zoneHigh,
    required this.zoneAbove,
    required this.labFormTitleEdit,
    required this.labFormTitleAdd,
    required this.labTimeLabel,
    required this.concLabel,
    required this.concPlaceholder,
    required this.unitLabel,
    required this.groupLabel,
    required this.groupSearchPlaceholder,
    required this.groupDialogTitle,
    required this.allGroups,
    required this.updateLabBtn,
    required this.saveLabBtn,
    required this.labRecordsCount,
    required this.clearLabsBtn,
    required this.labsEmptyHint,
    required this.deleteRecordTitle,
    required this.unselectedDoseTitle,
    required this.unselectedDoseDesc,
    required this.doseAmountLabel,
    required this.routeLabel,
    required this.doseTimeLabel,
    required this.saveChangesBtn,
    required this.confirmDeleteBtn,
    required this.deleteBtn,
    required this.toasts,
  });

  final String tabCalibration;
  final String tabInspector;
  final String addBtn;
  final String collapseBtn;
  final String posteriorModel;
  final String modelRatio;
  final String modelOuKalman;
  final String descOuKalman;
  final String descRatio;
  final String hrtTargetTitle;
  final String hrtTargetReset;
  final String hrtModeNone;
  final String hrtModeFeminizing;
  final String hrtModeMasculinizing;
  final String bandLow;
  final String bandMid;
  final String bandHigh;
  final String zoneBelow;
  final String zoneLow;
  final String zoneMid;
  final String zoneHigh;
  final String zoneAbove;
  final String labFormTitleEdit;
  final String labFormTitleAdd;
  final String labTimeLabel;
  final String concLabel;
  final String concPlaceholder;
  final String unitLabel;
  final String groupLabel;
  final String groupSearchPlaceholder;
  final String groupDialogTitle;
  final String allGroups;
  final String updateLabBtn;
  final String saveLabBtn;
  final String Function(int count) labRecordsCount;
  final String clearLabsBtn;
  final String labsEmptyHint;
  final String deleteRecordTitle;
  final String unselectedDoseTitle;
  final String unselectedDoseDesc;
  final String Function(String unit) doseAmountLabel;
  final String routeLabel;
  final String doseTimeLabel;
  final String saveChangesBtn;
  final String confirmDeleteBtn;
  final String deleteBtn;
  final RightPanelToasts toasts;
}

class SettingsToasts {
  const SettingsToasts({
    required this.weightUpdated,
    required this.weightInvalid,
    required this.exported,
    required this.exportFailed,
    required this.importedStats,
    required this.importFailed,
    required this.clearedCount,
    required this.noDosesToClear,
    required this.syncPicking,
    required this.syncedTo,
    required this.syncFailed,
    required this.reauthSuccess,
    required this.reauthFailed,
    required this.planDue,
    required this.planSummaryMore,
    required this.reminderNotifTitle,
    required this.defaultPlanName,
    required this.notifUnsupported,
    required this.notifGranted,
    required this.notifDenied,
    required this.notifTestTitle,
    required this.notifTestBody,
    required this.notifTestSent,
    required this.notifTestFailed,
    required this.installAccepted,
  });

  final String Function(num v) weightUpdated;
  final String weightInvalid;
  final String exported;
  final String exportFailed;
  final String Function(int doses, int drugs, int labs) importedStats;
  final String Function(String msg) importFailed;
  final String Function(int count) clearedCount;
  final String noDosesToClear;
  final String syncPicking;
  final String Function(String dir) syncedTo;
  final String Function(String msg) syncFailed;
  final String reauthSuccess;
  final String reauthFailed;
  final String Function(String name) planDue;
  final String Function(String summary, int count) planSummaryMore;
  final String Function(String name) reminderNotifTitle;
  final String defaultPlanName;
  final String notifUnsupported;
  final String notifGranted;
  final String notifDenied;
  final String notifTestTitle;
  final String notifTestBody;
  final String notifTestSent;
  final String notifTestFailed;
  final String installAccepted;
}

class SettingsMessages {
  const SettingsMessages({
    required this.title,
    required this.languageLabel,
    required this.languageSub,
    required this.fontScaleLabel,
    required this.fontScaleSystem,
    required this.themeModeLabel,
    required this.themeSystem,
    required this.themeLight,
    required this.themeDark,
    required this.accentSwapLabel,
    required this.accentPairDefault,
    required this.accentPairSwapped,
    required this.accentDefault,
    required this.accentSwapped,
    required this.weightLabel,
    required this.weightMeta,
    required this.weightSave,
    required this.journalLibraryLabel,
    required this.showJournalLabel,
    required this.notifTitle,
    required this.notifGranted,
    required this.notifDenied,
    required this.notifOff,
    required this.notifEnabledBtn,
    required this.notifEnableBtn,
    required this.notifTestBtn,
    required this.windowsTrayLabel,
    required this.windowsTrayHint,
    required this.androidKeepAliveTitle,
    required this.androidKeepAliveDesc,
    required this.androidBatterySettingsBtn,
    required this.androidKeepAliveDismissBtn,
    required this.dirSyncLabel,
    required this.dirGranted,
    required this.dirPending,
    required this.dirPickBtn,
    required this.dirReauthBtn,
    required this.dirPathPrefix,
    required this.backupLabel,
    required this.backupMeta,
    required this.exporting,
    required this.exportBtn,
    required this.importing,
    required this.importBtn,
    required this.importPasteTitle,
    required this.importPasteHint,
    required this.exportCopiedToast,
    required this.clearAllLabel,
    required this.clearAllCount,
    required this.cancelBtn,
    required this.confirmClearBtn,
    required this.deleteAllBtn,
    required this.clearAllWarn,
    required this.splitDualLabel,
    required this.splitDesktopLabel,
    required this.splitMeta,
    required this.resetDualBtn,
    required this.resetDesktopBtn,
    required this.creditsLabel,
    required this.creditsMeta,
    required this.creditsDataRow,
    required this.creditsDataVal,
    required this.creditsStackRow,
    required this.creditsStackVal,
    required this.viewCreditsBtn,
    required this.disclaimersLabel,
    required this.viewGeneralDisclaimerBtn,
    required this.viewJournalDisclaimerBtn,
    required this.viewEmergencyHotlinesBtn,
    required this.toasts,
  });

  final String title;
  final String languageLabel;
  final String languageSub;
  final String fontScaleLabel;
  final String fontScaleSystem;
  final String themeModeLabel;
  final String themeSystem;
  final String themeLight;
  final String themeDark;
  final String accentSwapLabel;
  final String accentPairDefault;
  final String accentPairSwapped;
  final String accentDefault;
  final String accentSwapped;
  final String weightLabel;
  final String weightMeta;
  final String weightSave;
  final String journalLibraryLabel;
  final String showJournalLabel;
  final String notifTitle;
  final String notifGranted;
  final String notifDenied;
  final String notifOff;
  final String notifEnabledBtn;
  final String notifEnableBtn;
  final String notifTestBtn;
  final String windowsTrayLabel;
  final String windowsTrayHint;
  final String androidKeepAliveTitle;
  final String androidKeepAliveDesc;
  final String androidBatterySettingsBtn;
  final String androidKeepAliveDismissBtn;
  final String dirSyncLabel;
  final String dirGranted;
  final String dirPending;
  final String dirPickBtn;
  final String dirReauthBtn;
  final String Function(String name) dirPathPrefix;
  final String backupLabel;
  final String backupMeta;
  final String exporting;
  final String exportBtn;
  final String importing;
  final String importBtn;
  final String importPasteTitle;
  final String importPasteHint;
  final String exportCopiedToast;
  final String clearAllLabel;
  final String Function(int count) clearAllCount;
  final String cancelBtn;
  final String confirmClearBtn;
  final String deleteAllBtn;
  final String clearAllWarn;
  final String splitDualLabel;
  final String splitDesktopLabel;
  final String splitMeta;
  final String resetDualBtn;
  final String resetDesktopBtn;
  final String creditsLabel;
  final String creditsMeta;
  final String creditsDataRow;
  final String creditsDataVal;
  final String creditsStackRow;
  final String creditsStackVal;
  final String viewCreditsBtn;
  final String disclaimersLabel;
  final String viewGeneralDisclaimerBtn;
  final String viewJournalDisclaimerBtn;
  final String viewEmergencyHotlinesBtn;
  final SettingsToasts toasts;
}

class CurveMessages {
  const CurveMessages({
    required this.calibratedBadge,
    required this.peakText,
    required this.effectPeakText,
    required this.recentTitle,
    required this.recentCount,
    required this.tierLight,
    required this.tierCommon,
    required this.tierStrong,
    required this.tierDanger,
    required this.activeDdiTitle,
    required this.ddiActiveUntil,
    required this.ddiMultiDrugBadge,
  });

  final String calibratedBadge;
  final String Function(String peak, String time) peakText;
  final String Function(int peakPct, String peakTime, String overTime)
  effectPeakText;
  final String recentTitle;
  final String Function(int count) recentCount;
  final String tierLight;
  final String tierCommon;
  final String tierStrong;
  final String tierDanger;
  final String Function(int count) activeDdiTitle;
  final String Function(String time) ddiActiveUntil;
  final String Function(int count) ddiMultiDrugBadge;
}

class ValenceChartMessages {
  const ValenceChartMessages({
    required this.winDay,
    required this.winWeek,
    required this.winMonth,
    required this.winAll,
    required this.pkChip,
    required this.resetView,
    required this.resetViewTitle,
    required this.refreshTitle,
    required this.exportTitle,
    required this.scrubberTitle,
    required this.exportCsv,
    required this.exportJson,
    required this.exportTxt,
    required this.nowLabel,
    required this.calTag,
    required this.measuredTooltip,
    required this.emptyTitle,
    required this.emptyDesc,
    required this.emptyCta,
    required this.monthTick,
    required this.refreshedToast,
    required this.noDataExportToast,
    required this.exportedToast,
    required this.txtHeader,
    required this.txtLine,
  });

  final String winDay;
  final String winWeek;
  final String winMonth;
  final String winAll;
  final String pkChip;
  final String resetView;
  final String resetViewTitle;
  final String refreshTitle;
  final String exportTitle;
  final String scrubberTitle;
  final String exportCsv;
  final String exportJson;
  final String exportTxt;
  final String nowLabel;
  final String calTag;
  final String Function(String name, String rawText) measuredTooltip;
  final String emptyTitle;
  final String emptyDesc;
  final String emptyCta;
  final String Function(int month) monthTick;
  final String refreshedToast;
  final String noDataExportToast;
  final String Function(String format) exportedToast;
  final String Function(String ts) txtHeader;
  final String Function(
    String name,
    String current,
    String unit,
    String peak,
    String peakTime,
    String? calVal,
  )
  txtLine;
}

class EffectDurationMessages {
  const EffectDurationMessages({
    required this.min,
    required this.dayHour,
    required this.day,
    required this.hourMin,
    required this.hour,
  });

  final String Function(int m) min;
  final String Function(int d, int h) dayHour;
  final String Function(int d) day;
  final String Function(int h, int m) hourMin;
  final String Function(int h) hour;
}

class EffectChartMessages {
  const EffectChartMessages({
    required this.winDay,
    required this.win48h,
    required this.winWeek,
    required this.winAll,
    required this.chip,
    required this.resetView,
    required this.resetViewTitle,
    required this.exportTitle,
    required this.scrubberTitle,
    required this.exportCsv,
    required this.exportJson,
    required this.nowLabel,
    required this.yAxisLabel,
    required this.etaOnset,
    required this.etaPeak,
    required this.etaOver,
    required this.emptyTitle,
    required this.emptyDesc,
    required this.emptyCta,
    required this.refreshedToast,
    required this.noDataExportToast,
    required this.exportedToast,
    required this.duration,
  });

  final String winDay;
  final String win48h;
  final String winWeek;
  final String winAll;
  final String chip;
  final String resetView;
  final String resetViewTitle;
  final String exportTitle;
  final String scrubberTitle;
  final String exportCsv;
  final String exportJson;
  final String nowLabel;
  final String yAxisLabel;
  final String Function(String dur) etaOnset;
  final String Function(String dur) etaPeak;
  final String Function(String dur) etaOver;
  final String emptyTitle;
  final String emptyDesc;
  final String emptyCta;
  final String refreshedToast;
  final String noDataExportToast;
  final String Function(String format) exportedToast;
  final EffectDurationMessages duration;
}

class DoseFormMessages {
  const DoseFormMessages({
    required this.title,
    required this.autoConvertBadge,
    required this.applyPlanTitle,
    required this.applyPlanTip,
    required this.presetCount,
    required this.searchPlaceholder,
    required this.loadMore,
    required this.planPrefix,
    required this.planSub,
    required this.cancelPreset,
    required this.amountLabel,
    required this.routeLabel,
    required this.planTimeLabel,
    required this.quickNow,
    required this.quick30m,
    required this.quick1h,
    required this.quick12h,
    required this.savingBtn,
    required this.savePlanBtn,
    required this.groupPrefix,
    required this.changeDrugBtn,
    required this.selectSubstancePlaceholder,
    required this.selectSubstanceDialogTitle,
    required this.dosageTiersTitle,
    required this.ddiAlertWith,
    required this.amountPlaceholder,
    required this.doseTimeLabel,
    required this.saveAndViewBtn,
    required this.emptyTitle,
    required this.emptyDesc,
    required this.appliedSingleToast,
    required this.appliedMultiToast,
    required this.recordedPatchRemove,
    required this.recordedDose,
    required this.savedBatchToast,
    required this.dockSheetTitle,
    required this.dockTabDose,
    required this.dockTabMood,
    required this.moodPlaceholderTitle,
    required this.moodPlaceholderDesc,
    required this.highRiskDialogTitle,
    required this.highRiskDialogDesc,
    required this.highRiskCancelBtn,
    required this.highRiskConfirmBtn,
    required this.selectSlotDialogTitle,
    required this.selectSlotDialogDesc,
    required this.nearestSlotBadge,
    required this.autoMatchedSlotToast,
  });

  final String title;
  final String autoConvertBadge;
  final String applyPlanTitle;
  final String applyPlanTip;
  final String Function(int count) presetCount;
  final String searchPlaceholder;
  final String Function(int remaining) loadMore;
  final String Function(String name) planPrefix;
  final String Function(int count) planSub;
  final String cancelPreset;
  final String Function(String unit) amountLabel;
  final String routeLabel;
  final String planTimeLabel;
  final String quickNow;
  final String quick30m;
  final String quick1h;
  final String quick12h;
  final String savingBtn;
  final String Function(int count) savePlanBtn;
  final String Function(String groupId) groupPrefix;
  final String changeDrugBtn;
  final String selectSubstancePlaceholder;
  final String selectSubstanceDialogTitle;
  final String dosageTiersTitle;
  final String Function(String otherName) ddiAlertWith;
  final String amountPlaceholder;
  final String doseTimeLabel;
  final String saveAndViewBtn;
  final String emptyTitle;
  final String emptyDesc;
  final String Function(String name) appliedSingleToast;
  final String Function(String name, int count) appliedMultiToast;
  final String Function(String name) recordedPatchRemove;
  final String Function(String name, double amount, String unit) recordedDose;
  final String Function(String name, int count) savedBatchToast;
  final String dockSheetTitle;
  final String dockTabDose;
  final String dockTabMood;
  final String moodPlaceholderTitle;
  final String moodPlaceholderDesc;
  final String highRiskDialogTitle;
  final String highRiskDialogDesc;
  final String highRiskCancelBtn;
  final String highRiskConfirmBtn;
  final String selectSlotDialogTitle;
  final String selectSlotDialogDesc;
  final String nearestSlotBadge;
  final String Function(
    String planName,
    String time,
    double amount,
    String unit,
  )
  autoMatchedSlotToast;
}

class DoseEditMessages {
  const DoseEditMessages({
    required this.amountLabel,
    required this.routeLabel,
    required this.timeLabel,
    required this.confirmDelete,
    required this.deleteBtn,
    required this.saveBtn,
    required this.updatedToast,
    required this.deletedToast,
  });

  final String Function(String unit) amountLabel;
  final String routeLabel;
  final String timeLabel;
  final String confirmDelete;
  final String deleteBtn;
  final String saveBtn;
  final String updatedToast;
  final String deletedToast;
}

class RouteExtrasMessages {
  const RouteExtrasMessages({
    required this.trackedOnlyNote,
    required this.patchRemoveNote,
    required this.slTierLabel,
    required this.tierQuick,
    required this.tierCasual,
    required this.tierStandard,
    required this.tierStrict,
    required this.slCustomLabel,
    required this.slCustomPlaceholder,
    required this.gelSiteLabel,
    required this.gelArm,
    required this.gelThigh,
    required this.gelScrotal,
    required this.releaseRateLabel,
    required this.releaseRateSpecified,
    required this.releaseRateExample,
    required this.wearDurationLabel,
    required this.wearDefaultPlaceholder,
  });

  final String trackedOnlyNote;
  final String patchRemoveNote;
  final String slTierLabel;
  final String tierQuick;
  final String tierCasual;
  final String tierStandard;
  final String tierStrict;
  final String slCustomLabel;
  final String slCustomPlaceholder;
  final String gelSiteLabel;
  final String gelArm;
  final String gelThigh;
  final String gelScrotal;
  final String releaseRateLabel;
  final String releaseRateSpecified;
  final String releaseRateExample;
  final String wearDurationLabel;
  final String Function(String h) wearDefaultPlaceholder;
}

class CustomDrugMessages {
  const CustomDrugMessages({
    required this.updatedToast,
    required this.createdToast,
    required this.editTitle,
    required this.newTitle,
    required this.cancel,
    required this.saveBtn,
    required this.nameLabel,
    required this.namePlaceholder,
    required this.modelLabel,
    required this.modelOne,
    required this.modelTwo,
    required this.routeLabel,
    required this.doseUnitLabel,
    required this.concUnitLabel,
    required this.halfLifeLabel,
    required this.vdLabel,
    required this.kaLabel,
    required this.fLabel,
    required this.groupLabel,
    required this.groupPlaceholder,
    required this.mwLabel,
    required this.mwPlaceholder,
    required this.tagsTitle,
    required this.tagsDesc,
    required this.tagMarked,
    required this.tagAdd,
    required this.extraTagsLabel,
    required this.extraTagsPlaceholder,
    required this.commonDoseLabel,
    required this.commonDosePlaceholder,
    required this.onsetH,
    required this.comeupH,
    required this.peakH,
    required this.offsetH,
    required this.autoPlaceholder,
  });

  final String updatedToast;
  final String createdToast;
  final String editTitle;
  final String newTitle;
  final String cancel;
  final String saveBtn;
  final String nameLabel;
  final String namePlaceholder;
  final String modelLabel;
  final String modelOne;
  final String modelTwo;
  final String routeLabel;
  final String doseUnitLabel;
  final String concUnitLabel;
  final String halfLifeLabel;
  final String vdLabel;
  final String kaLabel;
  final String fLabel;
  final String groupLabel;
  final String groupPlaceholder;
  final String mwLabel;
  final String mwPlaceholder;
  final String tagsTitle;
  final String tagsDesc;
  final String tagMarked;
  final String tagAdd;
  final String extraTagsLabel;
  final String extraTagsPlaceholder;
  final String Function(String unit) commonDoseLabel;
  final String commonDosePlaceholder;
  final String onsetH;
  final String comeupH;
  final String peakH;
  final String offsetH;
  final String autoPlaceholder;
}

class DrugDetailMessages {
  const DrugDetailMessages({
    required this.params,
    required this.models,
    required this.deletedToast,
    required this.groupBadge,
    required this.journalBadge,
    required this.allometricBadge,
    required this.estimatedBadge,
    required this.recordBtn,
    required this.editBtn,
    required this.confirmDelete,
    required this.deleteBtn,
    required this.basicSection,
    required this.idKey,
    required this.doseUnitKey,
    required this.concUnitKey,
    required this.mwKey,
    required this.routesKey,
    required this.depotKey,
    required this.yes,
    required this.no,
    required this.pkSection,
    required this.routePkSection,
    required this.durationSection,
    required this.phaseOnset,
    required this.phaseComeup,
    required this.phasePeak,
    required this.phaseOffset,
    required this.phaseAfter,
    required this.phaseTotal,
    required this.sourceTitle,
    required this.sourceHrt,
    required this.sourceJournal,
    required this.sourceCustomWithEffect,
    required this.sourceCustomPkOnly,
    required this.creditsBtn,
    required this.missing,
    required this.secUnit,
    required this.minUnit,
    required this.hourUnit,
  });

  final Map<String, String> params;
  final Map<String, String> models;
  final String Function(String name) deletedToast;
  final String Function(String groupId) groupBadge;
  final String journalBadge;
  final String allometricBadge;
  final String estimatedBadge;
  final String recordBtn;
  final String editBtn;
  final String confirmDelete;
  final String deleteBtn;
  final String basicSection;
  final String idKey;
  final String doseUnitKey;
  final String concUnitKey;
  final String mwKey;
  final String routesKey;
  final String depotKey;
  final String yes;
  final String no;
  final String pkSection;
  final String routePkSection;
  final String durationSection;
  final String phaseOnset;
  final String phaseComeup;
  final String phasePeak;
  final String phaseOffset;
  final String phaseAfter;
  final String phaseTotal;
  final String sourceTitle;
  final String sourceHrt;
  final String sourceJournal;
  final String sourceCustomWithEffect;
  final String sourceCustomPkOnly;
  final String creditsBtn;
  final String missing;
  final String Function(num v) secUnit;
  final String Function(num v) minUnit;
  final String Function(num v) hourUnit;
}

class PlanEditorMessages {
  const PlanEditorMessages({
    required this.savedToast,
    required this.editTitle,
    required this.newTitle,
    required this.cancel,
    required this.saveBtn,
    required this.nameLabel,
    required this.namePlaceholder,
    required this.descLabel,
    required this.descPlaceholder,
    required this.reminderTitle,
    required this.reminderOn,
    required this.reminderOff,
    required this.reminderNativeHint,
    required this.drugSectionTitle,
    required this.selectDrugPlaceholder,
    required this.selectDrugDialogTitle,
    required this.changeDrugBtn,
    required this.searchPlaceholder,
    required this.emptyDrugs,
    required this.amountLabel,
    required this.amountPlaceholder,
    required this.routeLabel,
    required this.weekdaysLabel,
    required this.weekdaysShort,
    required this.weekdaysSunToSat,
    required this.weekdaysFull,
    required this.addSlotBtn,
    required this.addSlotTitle,
    required this.editSlotTitle,
    required this.slotTimeLabel,
    required this.slotConfirmBtn,
    required this.dayEmptySlotsHint,
    required this.noDaysSelectedHint,
    required this.slotCountBadge,
    required this.needDrugAndSlotHint,
  });

  final String Function(String name) savedToast;
  final String editTitle;
  final String newTitle;
  final String cancel;
  final String saveBtn;
  final String nameLabel;
  final String namePlaceholder;
  final String descLabel;
  final String descPlaceholder;
  final String reminderTitle;
  final String reminderOn;
  final String reminderOff;
  final String reminderNativeHint;
  final String drugSectionTitle;
  final String selectDrugPlaceholder;
  final String selectDrugDialogTitle;
  final String changeDrugBtn;
  final String searchPlaceholder;
  final String emptyDrugs;
  final String Function(String unit) amountLabel;
  final String amountPlaceholder;
  final String routeLabel;
  final String weekdaysLabel;
  final List<String> weekdaysShort;
  final List<String> weekdaysSunToSat;
  final List<String> weekdaysFull;
  final String addSlotBtn;
  final String addSlotTitle;
  final String editSlotTitle;
  final String slotTimeLabel;
  final String slotConfirmBtn;
  final String dayEmptySlotsHint;
  final String noDaysSelectedHint;
  final String Function(int count) slotCountBadge;
  final String needDrugAndSlotHint;
}

class ColorsPanelMessages {
  const ColorsPanelMessages({
    required this.title,
    required this.shuffleAll,
    required this.emptyTitle,
    required this.logDoseBtn,
    required this.chooseColorTitle,
    required this.dialogTitlePrefix,
    required this.dialogTitleDefault,
    required this.searchPlaceholder,
    required this.noMatches,
    required this.randomBtn,
  });

  final String title;
  final String shuffleAll;
  final String emptyTitle;
  final String logDoseBtn;
  final String chooseColorTitle;
  final String dialogTitlePrefix;
  final String dialogTitleDefault;
  final String searchPlaceholder;
  final String noMatches;
  final String randomBtn;
}

class HelpMessages {
  const HelpMessages({
    required this.title,
    required this.activeAlertsTitle,
    required this.checkerTitle,
    required this.sameClassLabel,
    required this.lowRiskLabel,
    required this.interactionsTitle,
    required this.viewAllInteractionsBtn,
    required this.exampleDrugsLabel,
    required this.searchPlaceholder,
    required this.sevAll,
    required this.sevDanger,
    required this.sevUnsafe,
    required this.sevCaution,
    required this.sevSynergy,
    required this.sevLowRisk,
  });

  final String title;
  final String Function(int count) activeAlertsTitle;
  final String checkerTitle;
  final String sameClassLabel;
  final String lowRiskLabel;
  final String Function(int count) interactionsTitle;
  final String Function(int count) viewAllInteractionsBtn;
  final String exampleDrugsLabel;
  final String searchPlaceholder;
  final String sevAll;
  final String sevDanger;
  final String sevUnsafe;
  final String sevCaution;
  final String sevSynergy;
  final String sevLowRisk;
}

class CreditsMessages {
  const CreditsMessages({
    required this.title,
    required this.badge,
    required this.intro,
    required this.sectionPharm,
    required this.visitBtn,
    required this.sectionOss,
    required this.homeBtn,
    required this.disclaimer,
    required this.pharmacologicSources,
    required this.openSourcePackages,
  });

  final String title;
  final String badge;
  final String intro;
  final String sectionPharm;
  final String visitBtn;
  final String sectionOss;
  final String homeBtn;
  final String disclaimer;
  final List<CreditEntryText> pharmacologicSources;
  final List<CreditEntryText> openSourcePackages;
}

class EmergencyMessages {
  const EmergencyMessages({
    required this.promptTitle,
    required this.promptSub,
    required this.sheetTitle,
    required this.sheetBanner,
    required this.dialAction,
    required this.copiedToast,
    required this.emergencySectionLabel,
    required this.mentalHealthSectionLabel,
  });

  final String promptTitle;
  final String promptSub;
  final String sheetTitle;
  final String sheetBanner;
  final String dialAction;
  final String Function(String number) copiedToast;
  final String emergencySectionLabel;
  final String mentalHealthSectionLabel;
}

class DisclaimerMessages {
  const DisclaimerMessages({
    required this.generalTitle,
    required this.generalSubtitle,
    required this.generalPoints,
    required this.generalAcceptBtn,
    required this.generalCloseBtn,
    required this.journalTitle,
    required this.journalSubtitle,
    required this.journalPoints,
    required this.journalCancelBtn,
    required this.journalConfirmBtn,
    required this.journalCloseBtn,
  });

  final String generalTitle;
  final String generalSubtitle;
  final List<String> generalPoints;
  final String generalAcceptBtn;
  final String generalCloseBtn;
  final String journalTitle;
  final String journalSubtitle;
  final List<String> journalPoints;
  final String journalCancelBtn;
  final String journalConfirmBtn;
  final String journalCloseBtn;
}

class TvpMessages {
  const TvpMessages({
    required this.documentTitle,
    required this.nav,
    required this.app,
    required this.titleBar,
    required this.tabBar,
    required this.tabs,
    required this.statusBar,
    required this.errors,
    required this.drugSources,
    required this.routes,
    required this.effectPhases,
    required this.hrtDrugNames,
    required this.history,
    required this.library,
    required this.plans,
    required this.rightPanel,
    required this.settings,
    required this.curve,
    required this.valenceChart,
    required this.effectChart,
    required this.doseForm,
    required this.doseEdit,
    required this.routeExtras,
    required this.customDrug,
    required this.drugDetail,
    required this.planEditor,
    required this.colorsPanel,
    required this.help,
    required this.credits,
    required this.emergency,
    required this.disclaimer,
  });

  final String documentTitle;
  final NavMessages nav;
  final AppSashMessages app;
  final TitleBarMessages titleBar;
  final TabBarMessages tabBar;
  final TabsMessages tabs;
  final StatusBarMessages statusBar;
  final ErrorMessages errors;
  final Map<String, String> drugSources;
  final Map<String, String> routes;
  final Map<EffectPhase, String> effectPhases;
  final Map<String, String> hrtDrugNames;
  final HistoryMessages history;
  final LibraryMessages library;
  final PlansMessages plans;
  final RightPanelMessages rightPanel;
  final SettingsMessages settings;
  final CurveMessages curve;
  final ValenceChartMessages valenceChart;
  final EffectChartMessages effectChart;
  final DoseFormMessages doseForm;
  final DoseEditMessages doseEdit;
  final RouteExtrasMessages routeExtras;
  final CustomDrugMessages customDrug;
  final DrugDetailMessages drugDetail;
  final PlanEditorMessages planEditor;
  final ColorsPanelMessages colorsPanel;
  final HelpMessages help;
  final CreditsMessages credits;
  final EmergencyMessages emergency;
  final DisclaimerMessages disclaimer;
}
