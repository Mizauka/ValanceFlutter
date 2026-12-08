import 'package:valance_ui/valance_ui.dart';

/// Four-locale UI strings for the mobile Piru-style Vertical Timeline home
/// view and its Settings toggle.
class TimelineHomeMessages {
  const TimelineHomeMessages({
    required this.mobileHomeStyleLabel,
    required this.mobileHomeStyleTimeline,
    required this.mobileHomeStyleDashboard,
    required this.mobileHomeStyleHint,
    required this.mobileDockStyleLabel,
    required this.mobileDockStyleAuto,
    required this.mobileDockStyleFloating,
    required this.mobileDockStyleFlush,
    required this.mobileDockStyleHint,
    required this.modeCombined,
    required this.modeConcentration,
    required this.modeOccupancy,
    required this.modeEffect,
    required this.zoomDay,
    required this.zoom3Days,
    required this.zoomWeek,
    required this.zoomMonth,
    required this.nowLabel,
    required this.jumpToNowTooltip,
    required this.todayPlansTitle,
    required this.todayPlansProgress,
    required this.nextDoseBanner,
    required this.countdownDaysHours,
    required this.countdownHoursMins,
    required this.countdownMins,
    required this.sessionActionLabel,
    required this.daySummaryDosesOnly,
    required this.daySummaryFeelingsOnly,
    required this.daySummaryBoth,
    required this.relativeJustNow,
    required this.relativeMinutesAgo,
    required this.relativeHoursAgo,
    required this.relativeDaysAgo,
    required this.relativeInMinutes,
    required this.relativeInHours,
    required this.emptyTitle,
    required this.emptyDesc,
    required this.loadEarlierBtn,
    required this.pinchZoomHint,
    required this.yesterdayLabel,
    required this.feelingSpreadLabel,
    required this.axisTimeLabel,
    required this.axisPeakLabel,
    required this.dockedLiveTag,
    required this.dockedNowTag,
    required this.featureAdjustBtn,
    required this.featureAdjustTitle,
    required this.featureAdjustSubtitle,
    required this.toggleStateNotesTitle,
    required this.toggleStateNotesDesc,
    required this.toggleToleranceCardTitle,
    required this.toggleToleranceCardDesc,
    required this.stateNotesCardTitle,
    required this.stateNotesEmptyHint,
    required this.toleranceCardTitle,
    required this.toleranceCardEmpty,
    required this.toleranceActiveCount,
    required this.dockNewPlanTitle,
    required this.dockNewPlanDesc,
    required this.dockUnplannedDoseTitle,
    required this.dockUnplannedDoseDesc,
    required this.dockPlanQuickLogHint,
    required this.dockPlanSetupHint,
    required this.dockBackToPlansBtn,
    required this.moodTimelineTitle,
    required this.moodDockTabLabel,
    required this.moodDockEmptyBanner,
    required this.moodDockLastLogged,
    required this.moodModeBoth,
    required this.moodModeValence,
    required this.moodModeArousal,
    required this.axisMoodLow,
    required this.axisMoodHigh,
    required this.emptyMoodTitle,
    required this.emptyMoodDesc,
  });

  final String mobileHomeStyleLabel;
  final String mobileHomeStyleTimeline;
  final String mobileHomeStyleDashboard;
  final String mobileHomeStyleHint;
  final String mobileDockStyleLabel;
  final String mobileDockStyleAuto;
  final String mobileDockStyleFloating;
  final String mobileDockStyleFlush;
  final String mobileDockStyleHint;

  final String modeCombined;
  final String modeConcentration;
  final String modeOccupancy;
  final String modeEffect;

  final String zoomDay;
  final String zoom3Days;
  final String zoomWeek;
  final String zoomMonth;

  final String nowLabel;
  final String jumpToNowTooltip;
  final String todayPlansTitle;
  final String Function(int done, int total) todayPlansProgress;
  final String Function(String drugName, String countdown) nextDoseBanner;
  final String Function(int days, int hours) countdownDaysHours;
  final String Function(int hours, int mins) countdownHoursMins;
  final String Function(int mins) countdownMins;

  final String sessionActionLabel;
  final String Function(int doses) daySummaryDosesOnly;
  final String Function(int feelings) daySummaryFeelingsOnly;
  final String Function(int doses, int feelings) daySummaryBoth;

  final String relativeJustNow;
  final String Function(int mins) relativeMinutesAgo;
  final String Function(int hours) relativeHoursAgo;
  final String Function(int days) relativeDaysAgo;
  final String Function(int mins) relativeInMinutes;
  final String Function(int hours) relativeInHours;

  final String emptyTitle;
  final String emptyDesc;
  final String Function(int days) loadEarlierBtn;
  final String pinchZoomHint;
  final String yesterdayLabel;
  final String Function(int pct) feelingSpreadLabel;
  final String axisTimeLabel;
  final String axisPeakLabel;
  final String Function(String timeStr) dockedLiveTag;
  final String dockedNowTag;

  final String featureAdjustBtn;
  final String featureAdjustTitle;
  final String featureAdjustSubtitle;
  final String toggleStateNotesTitle;
  final String toggleStateNotesDesc;
  final String toggleToleranceCardTitle;
  final String toggleToleranceCardDesc;
  final String stateNotesCardTitle;
  final String stateNotesEmptyHint;
  final String toleranceCardTitle;
  final String toleranceCardEmpty;
  final String Function(int count) toleranceActiveCount;

  final String dockNewPlanTitle;
  final String dockNewPlanDesc;
  final String dockUnplannedDoseTitle;
  final String dockUnplannedDoseDesc;
  final String dockPlanQuickLogHint;
  final String dockPlanSetupHint;
  final String dockBackToPlansBtn;

  final String moodTimelineTitle;
  final String moodDockTabLabel;
  final String moodDockEmptyBanner;
  final String Function(String elapsed) moodDockLastLogged;
  final String moodModeBoth;
  final String moodModeValence;
  final String moodModeArousal;
  final String axisMoodLow;
  final String axisMoodHigh;
  final String emptyMoodTitle;
  final String emptyMoodDesc;
}

final Map<VlLocale, TimelineHomeMessages> kTimelineHomeMessages = {
  VlLocale.zhCN: TimelineHomeMessages(
    mobileHomeStyleLabel: '移动端首页样式',
    mobileHomeStyleTimeline: '竖向时间轴',
    mobileHomeStyleDashboard: '经典仪表盘',
    mobileHomeStyleHint: '竖向时间轴将曲线、场次卡片与四象限感受串在同一条时间线上；桌面端始终保持三栏工作台。',
    mobileDockStyleLabel: '底部导航栏样式',
    mobileDockStyleAuto: '自动',
    mobileDockStyleFloating: '悬浮',
    mobileDockStyleFlush: '贴底',
    mobileDockStyleHint: '自动模式在无圆角或圆角为 0 的设备上默认使用贴底非悬浮样式，在圆角屏幕上使用悬浮胶囊样式。',
    modeCombined: '综合',
    modeConcentration: '浓度',
    modeOccupancy: '占有率',
    modeEffect: '药效',
    zoomDay: '日',
    zoom3Days: '3日',
    zoomWeek: '周',
    zoomMonth: '月',
    nowLabel: '现在',
    jumpToNowTooltip: '回到现在',
    todayPlansTitle: '今日用药',
    todayPlansProgress: (done, total) => '$done/$total',
    nextDoseBanner: (drug, countdown) => '$drug，$countdown后',
    countdownDaysHours: (d, h) => '$d 天 $h 小时',
    countdownHoursMins: (h, m) => m > 0 ? '$h 小时 $m 分钟' : '$h 小时',
    countdownMins: (m) => '$m 分钟',
    sessionActionLabel: '场次',
    daySummaryDosesOnly: (d) => '$d 次用药',
    daySummaryFeelingsOnly: (f) => '$f 条感受',
    daySummaryBoth: (d, f) => '$d 次用药 · $f 条感受',
    relativeJustNow: '刚刚',
    relativeMinutesAgo: (m) => '$m 分钟前',
    relativeHoursAgo: (h) => '$h 小时前',
    relativeDaysAgo: (d) => '$d 天前',
    relativeInMinutes: (m) => '$m 分钟后',
    relativeInHours: (h) => '$h 小时后',
    emptyTitle: '时间轴还是空的',
    emptyDesc: '点击下方「+ 记录」添加一次用药或四象限感受，曲线与场次卡片将自动沿时间轴展开。',
    loadEarlierBtn: (days) => '展开更早 $days 天记录',
    pinchZoomHint: '双指捏合可缩放时间跨度',
    yesterdayLabel: '昨天',
    feelingSpreadLabel: (pct) => '混杂度 $pct%',
    axisTimeLabel: '时间',
    axisPeakLabel: '峰值',
    dockedLiveTag: (t) => '观察轴 · $t',
    dockedNowTag: '实时 · 现在',
    featureAdjustBtn: '功能调整',
    featureAdjustTitle: '时间轴功能调整',
    featureAdjustSubtitle: '控制竖向时间轴顶部与底部浮动模块的显示，药物卡片将自动避让。',
    toggleStateNotesTitle: '状态留意',
    toggleStateNotesDesc: '在时间轴顶部浮动展示当前用药与感受的状态留意提示。',
    toggleToleranceCardTitle: '耐药卡片',
    toggleToleranceCardDesc: '在药物列底部显示当前耐受预览，点击进入耐受详情。',
    stateNotesCardTitle: '状态留意',
    stateNotesEmptyHint: '当前暂无需要特别留意的用药或状态变化',
    toleranceCardTitle: '耐受预览',
    toleranceCardEmpty: '暂无活跃耐受',
    toleranceActiveCount: (n) => '$n 项活跃',
    dockNewPlanTitle: '新增计划',
    dockNewPlanDesc: '配置周期服药方案',
    dockUnplannedDoseTitle: '非计划用药',
    dockUnplannedDoseDesc: '手动选择药物与剂量',
    dockPlanQuickLogHint: '轻点记录',
    dockPlanSetupHint: '前往配置',
    dockBackToPlansBtn: '返回计划卡片',
    moodTimelineTitle: '感受时间轴',
    moodDockTabLabel: '时间轴',
    moodDockEmptyBanner: '记录此刻感受',
    moodDockLastLogged: (elapsed) => '上次感受 · $elapsed',
    moodModeBoth: '双曲线',
    moodModeValence: '愉悦度',
    moodModeArousal: '唤醒度',
    axisMoodLow: '低',
    axisMoodHigh: '高',
    emptyMoodTitle: '还没有感受记录',
    emptyMoodDesc: '点击下方「+ 记录此刻感受」打点四象限情绪，愉悦度与唤醒度曲线会沿时间轴自动展开。',
  ),
  VlLocale.zhTW: TimelineHomeMessages(
    mobileHomeStyleLabel: '行動端首頁樣式',
    mobileHomeStyleTimeline: '豎向時間軸',
    mobileHomeStyleDashboard: '經典儀表板',
    mobileHomeStyleHint: '豎向時間軸將曲線、場次卡片與四象限感受串在同一條時間線上；桌面端始終保持三欄工作台。',
    mobileDockStyleLabel: '底部導覽列樣式',
    mobileDockStyleAuto: '自動',
    mobileDockStyleFloating: '懸浮',
    mobileDockStyleFlush: '貼底',
    mobileDockStyleHint: '自動模式在無圓角或圓角為 0 的裝置上預設使用貼底非懸浮樣式，在圓角螢幕上使用懸浮膠囊樣式。',
    modeCombined: '綜合',
    modeConcentration: '濃度',
    modeOccupancy: '佔有率',
    modeEffect: '藥效',
    zoomDay: '日',
    zoom3Days: '3日',
    zoomWeek: '週',
    zoomMonth: '月',
    nowLabel: '現在',
    jumpToNowTooltip: '回到現在',
    todayPlansTitle: '今日用藥',
    todayPlansProgress: (done, total) => '$done/$total',
    nextDoseBanner: (drug, countdown) => '$drug，$countdown後',
    countdownDaysHours: (d, h) => '$d 天 $h 小時',
    countdownHoursMins: (h, m) => m > 0 ? '$h 小時 $m 分鐘' : '$h 小時',
    countdownMins: (m) => '$m 分鐘',
    sessionActionLabel: '場次',
    daySummaryDosesOnly: (d) => '$d 次用藥',
    daySummaryFeelingsOnly: (f) => '$f 條感受',
    daySummaryBoth: (d, f) => '$d 次用藥 · $f 條感受',
    relativeJustNow: '剛剛',
    relativeMinutesAgo: (m) => '$m 分鐘前',
    relativeHoursAgo: (h) => '$h 小時前',
    relativeDaysAgo: (d) => '$d 天前',
    relativeInMinutes: (m) => '$m 分鐘後',
    relativeInHours: (h) => '$h 小時後',
    emptyTitle: '時間軸還是空的',
    emptyDesc: '點擊下方「+ 記錄」新增一次用藥或四象限感受，曲線與場次卡片將自動沿時間軸展開。',
    loadEarlierBtn: (days) => '展開更早 $days 天紀錄',
    pinchZoomHint: '雙指捏合可縮放時間跨度',
    yesterdayLabel: '昨天',
    feelingSpreadLabel: (pct) => '混雜度 $pct%',
    axisTimeLabel: '時間',
    axisPeakLabel: '峰值',
    dockedLiveTag: (t) => '觀察軸 · $t',
    dockedNowTag: '即時 · 現在',
    featureAdjustBtn: '功能調整',
    featureAdjustTitle: '時間軸功能調整',
    featureAdjustSubtitle: '控制豎向時間軸頂部與底部浮動模組的顯示，藥物卡片將自動避讓。',
    toggleStateNotesTitle: '狀態留意',
    toggleStateNotesDesc: '在時間軸頂部浮動展示目前用藥與感受的狀態留意提示。',
    toggleToleranceCardTitle: '耐藥卡片',
    toggleToleranceCardDesc: '在藥物列底部顯示目前耐受預覽，點擊進入耐受詳情。',
    stateNotesCardTitle: '狀態留意',
    stateNotesEmptyHint: '目前暫無需要特別留意的用藥或狀態變化',
    toleranceCardTitle: '耐受預覽',
    toleranceCardEmpty: '暫無活躍耐受',
    toleranceActiveCount: (n) => '$n 項活躍',
    dockNewPlanTitle: '新增計畫',
    dockNewPlanDesc: '設定週期服藥方案',
    dockUnplannedDoseTitle: '非計畫用藥',
    dockUnplannedDoseDesc: '手動選擇藥物與劑量',
    dockPlanQuickLogHint: '輕點記錄',
    dockPlanSetupHint: '前往設定',
    dockBackToPlansBtn: '返回計畫卡片',
    moodTimelineTitle: '感受時間軸',
    moodDockTabLabel: '時間軸',
    moodDockEmptyBanner: '記錄此刻感受',
    moodDockLastLogged: (elapsed) => '上次感受 · $elapsed',
    moodModeBoth: '雙曲線',
    moodModeValence: '愉悅度',
    moodModeArousal: '喚醒度',
    axisMoodLow: '低',
    axisMoodHigh: '高',
    emptyMoodTitle: '還沒有感受記錄',
    emptyMoodDesc: '點擊下方「+ 記錄此刻感受」標記四象限情緒，愉悅度與喚醒度曲線會沿時間軸自動展開。',
  ),
  VlLocale.en: TimelineHomeMessages(
    mobileHomeStyleLabel: 'Mobile Home Style',
    mobileHomeStyleTimeline: 'Vertical Timeline',
    mobileHomeStyleDashboard: 'Classic Dashboard',
    mobileHomeStyleHint: 'Vertical timeline weaves curves, dose sessions, and mood cards onto one track. Desktop always uses the 3-pane workbench.',
    mobileDockStyleLabel: 'Bottom Dock Style',
    mobileDockStyleAuto: 'Auto',
    mobileDockStyleFloating: 'Floating',
    mobileDockStyleFlush: 'Flush',
    mobileDockStyleHint: 'Auto uses the flush non-floating bar on square screens or devices without a corner radius, and the floating capsule on rounded displays.',
    modeCombined: 'All',
    modeConcentration: 'Conc.',
    modeOccupancy: 'Occ.',
    modeEffect: 'Effect',
    zoomDay: '1D',
    zoom3Days: '3D',
    zoomWeek: '1W',
    zoomMonth: '1M',
    nowLabel: 'Now',
    jumpToNowTooltip: 'Jump to now',
    todayPlansTitle: 'Today\'s Schedule',
    todayPlansProgress: (done, total) => '$done/$total',
    nextDoseBanner: (drug, countdown) => 'Next: $drug in $countdown',
    countdownDaysHours: (d, h) => '${d}d ${h}h',
    countdownHoursMins: (h, m) => m > 0 ? '${h}h ${m}m' : '${h}h',
    countdownMins: (m) => '${m}m',
    sessionActionLabel: 'Session',
    daySummaryDosesOnly: (d) => '$d dose${d == 1 ? '' : 's'}',
    daySummaryFeelingsOnly: (f) => '$f check-in${f == 1 ? '' : 's'}',
    daySummaryBoth: (d, f) => '$d doses · $f moods',
    relativeJustNow: 'Just now',
    relativeMinutesAgo: (m) => '${m}m ago',
    relativeHoursAgo: (h) => '${h}h ago',
    relativeDaysAgo: (d) => '${d}d ago',
    relativeInMinutes: (m) => 'in ${m}m',
    relativeInHours: (h) => 'in ${h}h',
    emptyTitle: 'Your timeline is empty',
    emptyDesc: 'Tap "+ Log" below to record a dose or mood check-in. Curves and session cards will appear along your timeline.',
    loadEarlierBtn: (days) => 'Load $days earlier days',
    pinchZoomHint: 'Pinch to zoom time scale',
    yesterdayLabel: 'Yesterday',
    feelingSpreadLabel: (pct) => 'Spread $pct%',
    axisTimeLabel: 'Time',
    axisPeakLabel: 'Peak',
    dockedLiveTag: (t) => 'At $t',
    dockedNowTag: 'Live · Now',
    featureAdjustBtn: 'Customize',
    featureAdjustTitle: 'Timeline Modules',
    featureAdjustSubtitle: 'Toggle floating modules at the top and bottom of the vertical timeline. Dose cards avoid them automatically.',
    toggleStateNotesTitle: 'State Notes',
    toggleStateNotesDesc: 'Float prioritized pharmacology & mood cues at the top of the timeline.',
    toggleToleranceCardTitle: 'Tolerance Card',
    toggleToleranceCardDesc:
        'Pin a compact tolerance preview at the bottom of the dose lane.',
    stateNotesCardTitle: 'State Notes',
    stateNotesEmptyHint: 'No active state notes right now',
    toleranceCardTitle: 'Tolerance',
    toleranceCardEmpty: 'No active tolerance',
    toleranceActiveCount: (n) => '$n active',
    dockNewPlanTitle: 'New Plan',
    dockNewPlanDesc: 'Create a recurring schedule',
    dockUnplannedDoseTitle: 'Unscheduled Dose',
    dockUnplannedDoseDesc: 'Log any substance manually',
    dockPlanQuickLogHint: 'Tap to log',
    dockPlanSetupHint: 'Set up',
    dockBackToPlansBtn: 'Back to plans',
    moodTimelineTitle: 'Mood Timeline',
    moodDockTabLabel: 'Timeline',
    moodDockEmptyBanner: 'Log current mood',
    moodDockLastLogged: (elapsed) => 'Last mood · $elapsed',
    moodModeBoth: 'Both',
    moodModeValence: 'Valence',
    moodModeArousal: 'Arousal',
    axisMoodLow: '-',
    axisMoodHigh: '+',
    emptyMoodTitle: 'No mood check-ins yet',
    emptyMoodDesc:
        'Tap "+ Log current mood" below to plot a 4-quadrant check-in. Valence and arousal waves will unfold along your timeline.',
  ),
  VlLocale.ja: TimelineHomeMessages(
    mobileHomeStyleLabel: 'モバイルホーム表示',
    mobileHomeStyleTimeline: '縦型タイムライン',
    mobileHomeStyleDashboard: 'クラシック表示',
    mobileHomeStyleHint:
        '縦型タイムラインは曲線・服用セッション・気分カードを1本の時間軸に統合します。デスクトップは常に3ペイン表示です。',
    mobileDockStyleLabel: 'ボトムバーのスタイル',
    mobileDockStyleAuto: '自動',
    mobileDockStyleFloating: 'フローティング',
    mobileDockStyleFlush: '画面端固定',
    mobileDockStyleHint:
        '自動モードは角丸のない画面では端固定スタイルを、角丸ディスプレイではフローティングスタイルを使用します。',
    modeCombined: '総合',
    modeConcentration: '濃度',
    modeOccupancy: '占有率',
    modeEffect: '薬効',
    zoomDay: '日',
    zoom3Days: '3日',
    zoomWeek: '週',
    zoomMonth: '月',
    nowLabel: '現在',
    jumpToNowTooltip: '現在へ戻る',
    todayPlansTitle: '今日の服薬',
    todayPlansProgress: (done, total) => '$done/$total',
    nextDoseBanner: (drug, countdown) => '次回：$drug、$countdown後',
    countdownDaysHours: (d, h) => '$d 日 $h 時間',
    countdownHoursMins: (h, m) => m > 0 ? '$h 時間 $m 分' : '$h 時間',
    countdownMins: (m) => '$m 分',
    sessionActionLabel: '詳細',
    daySummaryDosesOnly: (d) => '服用 $d 件',
    daySummaryFeelingsOnly: (f) => '気分 $f 件',
    daySummaryBoth: (d, f) => '服用 $d 件 · 気分 $f 件',
    relativeJustNow: 'たった今',
    relativeMinutesAgo: (m) => '$m 分前',
    relativeHoursAgo: (h) => '$h 時間前',
    relativeDaysAgo: (d) => '$d 日前',
    relativeInMinutes: (m) => '$m 分後',
    relativeInHours: (h) => '$h 時間後',
    emptyTitle: 'タイムラインはまだ空です',
    emptyDesc: '下の「+ 記録」から服用または気分を記録すると、曲線とカードが時間軸に表示されます。',
    loadEarlierBtn: (days) => 'さらに $days 日前を表示',
    pinchZoomHint: 'ピンチで時間軸を拡大・縮小',
    yesterdayLabel: '昨日',
    feelingSpreadLabel: (pct) => '混在度 $pct%',
    axisTimeLabel: '時刻',
    axisPeakLabel: 'ピーク',
    dockedLiveTag: (t) => '表示時刻 · $t',
    dockedNowTag: '現在 · リアルタイム',
    featureAdjustBtn: '機能調整',
    featureAdjustTitle: 'タイムライン機能調整',
    featureAdjustSubtitle: '縦型タイムライン上下のフローティング表示を切り替えます。服薬カードは自動で回避します。',
    toggleStateNotesTitle: '状態メモ',
    toggleStateNotesDesc: '現在の服薬と気分に基づく注意ヒントをタイムライン上部にフローティング表示します。',
    toggleToleranceCardTitle: '耐性カード',
    toggleToleranceCardDesc: '服薬レーン下部に現在の耐性プレビューを表示します。タップで詳細へ。',
    stateNotesCardTitle: '状態メモ',
    stateNotesEmptyHint: '現在特に注意が必要な変化はありません',
    toleranceCardTitle: '耐性プレビュー',
    toleranceCardEmpty: 'アクティブ耐性なし',
    toleranceActiveCount: (n) => '$n 件',
    dockNewPlanTitle: '新規プラン',
    dockNewPlanDesc: '定期服薬プランを作成',
    dockUnplannedDoseTitle: '予定外の服用',
    dockUnplannedDoseDesc: '薬と用量を手動で記録',
    dockPlanQuickLogHint: 'タップで記録',
    dockPlanSetupHint: '設定する',
    dockBackToPlansBtn: 'プラン一覧へ戻る',
    moodTimelineTitle: '気分タイムライン',
    moodDockTabLabel: 'タイムライン',
    moodDockEmptyBanner: '今の気分を記録',
    moodDockLastLogged: (elapsed) => '前回の気分 · $elapsed',
    moodModeBoth: '両方',
    moodModeValence: '感情価',
    moodModeArousal: '覚醒度',
    axisMoodLow: '低',
    axisMoodHigh: '高',
    emptyMoodTitle: '気分の記録がまだありません',
    emptyMoodDesc: '下の「+ 今の気分を記録」から4象限に記録すると、感情価と覚醒度の波形が時間軸に表示されます。',
  ),
};

TimelineHomeMessages getTimelineHomeMessages(VlLocale locale) =>
    kTimelineHomeMessages[locale] ?? kTimelineHomeMessages[VlLocale.zhCN]!;
