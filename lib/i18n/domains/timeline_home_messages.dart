import 'package:valance_ui/valance_ui.dart';

/// Four-locale UI strings for the mobile Piru-style Vertical Timeline home
/// view and its Settings toggle.
class TimelineHomeMessages {
  const TimelineHomeMessages({
    required this.mobileHomeStyleLabel,
    required this.mobileHomeStyleTimeline,
    required this.mobileHomeStyleDashboard,
    required this.mobileHomeStyleHint,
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
  });

  final String mobileHomeStyleLabel;
  final String mobileHomeStyleTimeline;
  final String mobileHomeStyleDashboard;
  final String mobileHomeStyleHint;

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
}

final Map<VlLocale, TimelineHomeMessages> kTimelineHomeMessages = {
  VlLocale.zhCN: TimelineHomeMessages(
    mobileHomeStyleLabel: '移动端首页样式',
    mobileHomeStyleTimeline: '竖向时间轴',
    mobileHomeStyleDashboard: '经典仪表盘',
    mobileHomeStyleHint: '竖向时间轴将曲线、场次卡片与四象限感受串在同一条时间线上；桌面端始终保持三栏工作台。',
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
    nextDoseBanner: (drug, countdown) => '下次：$drug，$countdown后',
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
  ),
  VlLocale.zhTW: TimelineHomeMessages(
    mobileHomeStyleLabel: '行動端首頁樣式',
    mobileHomeStyleTimeline: '豎向時間軸',
    mobileHomeStyleDashboard: '經典儀表板',
    mobileHomeStyleHint: '豎向時間軸將曲線、場次卡片與四象限感受串在同一條時間線上；桌面端始終保持三欄工作台。',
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
    nextDoseBanner: (drug, countdown) => '下次：$drug，$countdown後',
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
  ),
  VlLocale.en: TimelineHomeMessages(
    mobileHomeStyleLabel: 'Mobile Home Style',
    mobileHomeStyleTimeline: 'Vertical Timeline',
    mobileHomeStyleDashboard: 'Classic Dashboard',
    mobileHomeStyleHint:
        'Vertical timeline weaves curves, dose sessions, and mood cards onto one track. Desktop always uses the 3-pane workbench.',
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
    emptyDesc:
        'Tap "+ Log" below to record a dose or mood check-in. Curves and session cards will appear along your timeline.',
    loadEarlierBtn: (days) => 'Load $days earlier days',
    pinchZoomHint: 'Pinch to zoom time scale',
    yesterdayLabel: 'Yesterday',
    feelingSpreadLabel: (pct) => 'Spread $pct%',
    axisTimeLabel: 'Time',
    axisPeakLabel: 'Peak',
    dockedLiveTag: (t) => 'At $t',
    dockedNowTag: 'Live · Now',
  ),
  VlLocale.ja: TimelineHomeMessages(
    mobileHomeStyleLabel: 'モバイルホーム表示',
    mobileHomeStyleTimeline: '縦型タイムライン',
    mobileHomeStyleDashboard: 'クラシック表示',
    mobileHomeStyleHint: '縦型タイムラインは曲線・服用セッション・気分カードを1本の時間軸に統合します。デスクトップは常に3ペイン表示です。',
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
  ),
};

TimelineHomeMessages getTimelineHomeMessages(VlLocale locale) =>
    kTimelineHomeMessages[locale] ?? kTimelineHomeMessages[VlLocale.zhCN]!;
