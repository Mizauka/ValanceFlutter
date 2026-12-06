import 'package:valance_ui/valance_ui.dart';

/// Localized strings for Undo actions, persistence diagnostics, desktop
/// command palette (Ctrl/Cmd+K), and chart/window accessibility semantics.
class WorkflowMessages {
  const WorkflowMessages({
    required this.undoAction,
    required this.doseDeletedUndo,
    required this.labDeletedUndo,
    required this.planDeletedUndo,
    required this.feelingDeletedUndo,
    required this.restoredToast,
    required this.persistFailedToast,
    required this.commandPaletteTitle,
    required this.commandPlaceholder,
    required this.commandNoResults,
    required this.commandActionsSection,
    required this.commandSubstancesSection,
    required this.cmdLogDose,
    required this.cmdNewPlan,
    required this.cmdAddLab,
    required this.cmdCheckDdi,
    required this.cmdOpenSettings,
    required this.cmdLogDoseAction,
    required this.cmdInspectDrugAction,
    required this.cmdCheckDdiAction,
    required this.commandFooterHint,
    required this.pkChartLabel,
    required this.effectChartLabel,
    required this.toleranceChartLabel,
    required this.windowMinimize,
    required this.windowMaximize,
    required this.windowRestore,
    required this.windowClose,
    required this.openCommandPaletteTooltip,
    required this.planScheduleSyncMode,
    required this.planSchedulePerDayMode,
    required this.planDailyScheduleHeader,
    required this.planDailySyncHint,
    required this.planCopyDayToOthersTooltip,
    required this.planCopiedDayToast,
    required this.planApplyTimeTitle,
    required this.planApplyTimeDesc,
    required this.planApplyChooseSlotLabel,
    required this.planApplyAtScheduledBtn,
    required this.planApplyAtNowBtn,
    required this.planApplyCustomTimeBtn,
    required this.planApplyCustomPickerTitle,
    required this.planApplyYesterdayPrefix,
  });

  final String undoAction;
  final String Function(String name) doseDeletedUndo;
  final String Function(String name) labDeletedUndo;
  final String Function(String name) planDeletedUndo;
  final String feelingDeletedUndo;
  final String Function(String label) restoredToast;
  final String persistFailedToast;

  final String commandPaletteTitle;
  final String commandPlaceholder;
  final String commandNoResults;
  final String commandActionsSection;
  final String commandSubstancesSection;
  final String cmdLogDose;
  final String cmdNewPlan;
  final String cmdAddLab;
  final String cmdCheckDdi;
  final String cmdOpenSettings;
  final String cmdLogDoseAction;
  final String cmdInspectDrugAction;
  final String cmdCheckDdiAction;
  final String commandFooterHint;

  final String Function(String windowLabel, String substanceSummary)
  pkChartLabel;
  final String Function(String windowLabel, String substanceSummary)
  effectChartLabel;
  final String Function(String substanceSummary) toleranceChartLabel;
  final String windowMinimize;
  final String windowMaximize;
  final String windowRestore;
  final String windowClose;
  final String openCommandPaletteTooltip;

  final String planScheduleSyncMode;
  final String planSchedulePerDayMode;
  final String planDailyScheduleHeader;
  final String Function(int days) planDailySyncHint;
  final String planCopyDayToOthersTooltip;
  final String Function(int days) planCopiedDayToast;

  final String planApplyTimeTitle;
  final String Function(int diffMin) planApplyTimeDesc;
  final String planApplyChooseSlotLabel;
  final String Function(String timeLabel) planApplyAtScheduledBtn;
  final String Function(String timeLabel) planApplyAtNowBtn;
  final String planApplyCustomTimeBtn;
  final String planApplyCustomPickerTitle;
  final String Function(String hhmm) planApplyYesterdayPrefix;
}

final Map<VlLocale, WorkflowMessages> kWorkflowMessages = {
  VlLocale.zhCN: WorkflowMessages(
    undoAction: '撤销',
    doseDeletedUndo: (name) => '已删除给药记录 · $name',
    labDeletedUndo: (name) => '已删除化验记录 · $name',
    planDeletedUndo: (name) => '已删除用药方案 · $name',
    feelingDeletedUndo: '已删除感受记录',
    restoredToast: (label) => '已撤销删除 · $label',
    persistFailedToast: '本地保存失败，请及时在设置中导出 JSON 备份以防数据丢失',
    commandPaletteTitle: '快速命令与物质搜索',
    commandPlaceholder: '搜索 3,000+ 物质或输入命令（记药、方案、化验、DDI）…',
    commandNoResults: '未找到匹配的物质或命令',
    commandActionsSection: '快捷操作',
    commandSubstancesSection: '物质库',
    cmdLogDose: '快速记药',
    cmdNewPlan: '新建用药方案',
    cmdAddLab: '添加血检记录',
    cmdCheckDdi: '相互作用 (DDI) 查询',
    cmdOpenSettings: '打开设置与备份',
    cmdLogDoseAction: '记药',
    cmdInspectDrugAction: '详情',
    cmdCheckDdiAction: 'DDI',
    commandFooterHint: '↑↓ 选择 · Enter 打开 · Esc 关闭',
    pkChartLabel: (win, summary) => '血药浓度曲线（时间窗：$win）：$summary',
    effectChartLabel: (win, summary) => '药效/靶点占有率曲线（时间窗：$win）：$summary',
    toleranceChartLabel: (summary) => '受体耐受度时间线：$summary',
    windowMinimize: '最小化窗口',
    windowMaximize: '最大化窗口',
    windowRestore: '还原窗口',
    windowClose: '关闭窗口',
    openCommandPaletteTooltip: '快速命令与药物搜索 (Ctrl+K)',
    planScheduleSyncMode: '每日相同',
    planSchedulePerDayMode: '按星期自订',
    planDailyScheduleHeader: '每日排程',
    planDailySyncHint: (days) => '修改时间或剂量将自动同步至已选 $days 天',
    planCopyDayToOthersTooltip: '同步至其他已选日',
    planCopiedDayToast: (days) => '已同步至其余 $days 天',
    planApplyTimeTitle: '确认服药时间',
    planApplyTimeDesc: (diffMin) =>
        '当前时间与计划相差约 $diffMin 分钟，请选择本次记录的实际服药时间。',
    planApplyChooseSlotLabel: '选择本次时段',
    planApplyAtScheduledBtn: (timeLabel) => '按计划时间记录 ($timeLabel)',
    planApplyAtNowBtn: (timeLabel) => '按现在时间记录 ($timeLabel)',
    planApplyCustomTimeBtn: '自选时间…',
    planApplyCustomPickerTitle: '选择实际服药时间',
    planApplyYesterdayPrefix: (hhmm) => '昨日 $hhmm',
  ),
  VlLocale.zhTW: WorkflowMessages(
    undoAction: '復原',
    doseDeletedUndo: (name) => '已刪除用藥紀錄 · $name',
    labDeletedUndo: (name) => '已刪除檢驗紀錄 · $name',
    planDeletedUndo: (name) => '已刪除用藥方案 · $name',
    feelingDeletedUndo: '已刪除感受紀錄',
    restoredToast: (label) => '已復原刪除 · $label',
    persistFailedToast: '本機儲存失敗，請儘速至設定匯出 JSON 備份以防資料遺失',
    commandPaletteTitle: '快速命令與物質搜尋',
    commandPlaceholder: '搜尋 3,000+ 物質或輸入命令（記藥、方案、檢驗、DDI）…',
    commandNoResults: '找不到相符的物質或命令',
    commandActionsSection: '快捷操作',
    commandSubstancesSection: '物質庫',
    cmdLogDose: '快速記藥',
    cmdNewPlan: '新增用藥方案',
    cmdAddLab: '新增血檢紀錄',
    cmdCheckDdi: '交互作用 (DDI) 查詢',
    cmdOpenSettings: '開啟設定與備份',
    cmdLogDoseAction: '記藥',
    cmdInspectDrugAction: '詳情',
    cmdCheckDdiAction: 'DDI',
    commandFooterHint: '↑↓ 選擇 · Enter 開啟 · Esc 關閉',
    pkChartLabel: (win, summary) => '血藥濃度曲線（時間窗：$win）：$summary',
    effectChartLabel: (win, summary) => '藥效/靶點佔有率曲線（時間窗：$win）：$summary',
    toleranceChartLabel: (summary) => '受體耐受度時間線：$summary',
    windowMinimize: '最小化視窗',
    windowMaximize: '最大化視窗',
    windowRestore: '還原視窗',
    windowClose: '關閉視窗',
    openCommandPaletteTooltip: '快速命令與藥物搜尋 (Ctrl+K)',
    planScheduleSyncMode: '每日相同',
    planSchedulePerDayMode: '按星期自訂',
    planDailyScheduleHeader: '每日排程',
    planDailySyncHint: (days) => '修改時間或劑量將自動同步至已選 $days 天',
    planCopyDayToOthersTooltip: '同步至其他已選日',
    planCopiedDayToast: (days) => '已同步至其餘 $days 天',
    planApplyTimeTitle: '確認服藥時間',
    planApplyTimeDesc: (diffMin) =>
        '目前時間與計畫相差約 $diffMin 分鐘，請選擇本次紀錄的實際服藥時間。',
    planApplyChooseSlotLabel: '選擇本次時段',
    planApplyAtScheduledBtn: (timeLabel) => '按計畫時間紀錄 ($timeLabel)',
    planApplyAtNowBtn: (timeLabel) => '按現在時間紀錄 ($timeLabel)',
    planApplyCustomTimeBtn: '自選時間…',
    planApplyCustomPickerTitle: '選擇實際服藥時間',
    planApplyYesterdayPrefix: (hhmm) => '昨日 $hhmm',
  ),
  VlLocale.en: WorkflowMessages(
    undoAction: 'Undo',
    doseDeletedUndo: (name) => 'Deleted dose · $name',
    labDeletedUndo: (name) => 'Deleted lab result · $name',
    planDeletedUndo: (name) => 'Deleted plan · $name',
    feelingDeletedUndo: 'Deleted feeling entry',
    restoredToast: (label) => 'Restored · $label',
    persistFailedToast:
        'Local save failed. Please export a JSON backup in Settings to avoid data loss.',
    commandPaletteTitle: 'Command & Substance Search',
    commandPlaceholder:
        'Search 3,000+ substances or commands (dose, plan, lab, DDI)…',
    commandNoResults: 'No matching substances or commands',
    commandActionsSection: 'Quick actions',
    commandSubstancesSection: 'Substances',
    cmdLogDose: 'Log a dose',
    cmdNewPlan: 'New medication plan',
    cmdAddLab: 'Add lab result',
    cmdCheckDdi: 'Check drug interactions (DDI)',
    cmdOpenSettings: 'Open Settings & Backup',
    cmdLogDoseAction: 'Log',
    cmdInspectDrugAction: 'Info',
    cmdCheckDdiAction: 'DDI',
    commandFooterHint: '↑↓ Select · Enter Open · Esc Close',
    pkChartLabel: (win, summary) =>
        'Plasma concentration chart ($win): $summary',
    effectChartLabel: (win, summary) =>
        'Effect and target occupancy chart ($win): $summary',
    toleranceChartLabel: (summary) => 'Receptor tolerance timeline: $summary',
    windowMinimize: 'Minimize window',
    windowMaximize: 'Maximize window',
    windowRestore: 'Restore window',
    windowClose: 'Close window',
    openCommandPaletteTooltip: 'Command & substance palette (Ctrl+K)',
    planScheduleSyncMode: 'Same every day',
    planSchedulePerDayMode: 'By weekday',
    planDailyScheduleHeader: 'Daily schedule',
    planDailySyncHint: (days) =>
        'Edits sync automatically across all $days selected days',
    planCopyDayToOthersTooltip: 'Copy to other selected days',
    planCopiedDayToast: (days) => 'Synced to $days other days',
    planApplyTimeTitle: 'Confirm dose time',
    planApplyTimeDesc: (diffMin) =>
        'Current time is ~$diffMin min from schedule. Choose when you took this dose.',
    planApplyChooseSlotLabel: 'Select scheduled slot',
    planApplyAtScheduledBtn: (timeLabel) => 'Log at scheduled time ($timeLabel)',
    planApplyAtNowBtn: (timeLabel) => 'Log at current time ($timeLabel)',
    planApplyCustomTimeBtn: 'Pick custom time…',
    planApplyCustomPickerTitle: 'Pick actual dose time',
    planApplyYesterdayPrefix: (hhmm) => 'Yesterday $hhmm',
  ),
  VlLocale.ja: WorkflowMessages(
    undoAction: '元に戻す',
    doseDeletedUndo: (name) => '服用記録を削除しました · $name',
    labDeletedUndo: (name) => '検査記録を削除しました · $name',
    planDeletedUndo: (name) => '服薬プランを削除しました · $name',
    feelingDeletedUndo: '気分記録を削除しました',
    restoredToast: (label) => '復元しました · $label',
    persistFailedToast: 'ローカル保存に失敗しました。データ保護のため設定から JSON バックアップを書き出してください。',
    commandPaletteTitle: 'コマンド・物質クイック検索',
    commandPlaceholder: '3,000+ 物質またはコマンド（記録、プラン、検査、DDI）を検索…',
    commandNoResults: '一致する物質やコマンドがありません',
    commandActionsSection: 'クイック操作',
    commandSubstancesSection: '物質ライブラリ',
    cmdLogDose: '服用を記録',
    cmdNewPlan: '服薬プランを作成',
    cmdAddLab: '血液検査を追加',
    cmdCheckDdi: '相互作用 (DDI) チェック',
    cmdOpenSettings: '設定・バックアップを開く',
    cmdLogDoseAction: '記録',
    cmdInspectDrugAction: '詳細',
    cmdCheckDdiAction: 'DDI',
    commandFooterHint: '↑↓ 選択 · Enter 開く · Esc 閉じる',
    pkChartLabel: (win, summary) => '血中濃度曲線（期間：$win）：$summary',
    effectChartLabel: (win, summary) => '薬効・占有率曲線（期間：$win）：$summary',
    toleranceChartLabel: (summary) => '受容体耐性タイムライン：$summary',
    windowMinimize: 'ウィンドウを最小化',
    windowMaximize: 'ウィンドウを最大化',
    windowRestore: 'ウィンドウを元に戻す',
    windowClose: 'ウィンドウを閉じる',
    openCommandPaletteTooltip: 'コマンド・物質検索 (Ctrl+K)',
    planScheduleSyncMode: '毎日同じ',
    planSchedulePerDayMode: '曜日ごと',
    planDailyScheduleHeader: '毎日のスケジュール',
    planDailySyncHint: (days) => '時刻・用量の変更は選択中の $days 日間に自動同期されます',
    planCopyDayToOthersTooltip: '他の選択曜日にコピー',
    planCopiedDayToast: (days) => '他の $days 日間に同期しました',
    planApplyTimeTitle: '服用時刻を確認',
    planApplyTimeDesc: (diffMin) =>
        '現在時刻は予定と約 $diffMin 分差があります。実際の服用時刻を選んでください。',
    planApplyChooseSlotLabel: '対象の予定を選択',
    planApplyAtScheduledBtn: (timeLabel) => '予定時刻で記録 ($timeLabel)',
    planApplyAtNowBtn: (timeLabel) => '現在時刻で記録 ($timeLabel)',
    planApplyCustomTimeBtn: '時刻を指定…',
    planApplyCustomPickerTitle: '実際の服用時刻を選択',
    planApplyYesterdayPrefix: (hhmm) => '昨日 $hhmm',
  ),
};

WorkflowMessages getWorkflowMessages(VlLocale locale) =>
    kWorkflowMessages[locale] ?? kWorkflowMessages[VlLocale.zhCN]!;
