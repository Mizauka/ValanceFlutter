import 'package:valance_ui/valance_ui.dart';

/// Localized UI copy for Home Dashboard, FlClash layout editor, Shell chrome,
/// Quick Record Dock, and shared workspace tab titles.
class DashboardMessages {
  const DashboardMessages({
    required this.doneLabel,
    required this.layoutActionLabel,
    required this.customizeLayoutTitle,
    required this.resetDefaultLabel,
    required this.addCardsLabel,
    required this.dockExpand,
    required this.dockFull,
    required this.dockCollapse,
    required this.spanFull,
    required this.spanHalf,
    required this.breakpointCompact,
    required this.breakpointMedium,
    required this.breakpointWide,
    required this.cardTitles,
    required this.pkHeaderMeta,
    required this.usageMeta30d,
    required this.toleranceMeta60d,
    required this.emptyCardHint,
    required this.myStatsTitle,
    required this.toleranceTitle,
    required this.recentThreeDoses,
    required this.targetRangeSettingsTitle,
  });

  final String doneLabel;
  final String layoutActionLabel;
  final String customizeLayoutTitle;
  final String resetDefaultLabel;
  final String addCardsLabel;
  final String dockExpand;
  final String dockFull;
  final String dockCollapse;
  final String spanFull;
  final String spanHalf;
  final String breakpointCompact;
  final String breakpointMedium;
  final String breakpointWide;
  final Map<String, String> cardTitles;
  final String Function(int activeCount) pkHeaderMeta;
  final String usageMeta30d;
  final String toleranceMeta60d;
  final String emptyCardHint;
  final String myStatsTitle;
  final String toleranceTitle;
  final String recentThreeDoses;
  final String targetRangeSettingsTitle;

  String cardTitle(String cardId) => cardTitles[cardId] ?? cardId;
}

final Map<VlLocale, DashboardMessages> kDashboardMessages = {
  VlLocale.en: DashboardMessages(
    doneLabel: 'Done',
    layoutActionLabel: 'Layout',
    customizeLayoutTitle: 'Customize Layout',
    resetDefaultLabel: 'Reset',
    addCardsLabel: 'Add cards',
    dockExpand: 'Expand',
    dockFull: 'Full',
    dockCollapse: 'Collapse',
    spanFull: 'Full',
    spanHalf: '1/2',
    breakpointCompact: '1-Col',
    breakpointMedium: '2-Col',
    breakpointWide: '3-Col',
    cardTitles: const {
      'pk': 'Blood Concentration',
      'subjective_effect': 'Subjective Effect',
      'target_occupancy': 'Target Occupancy',
      'state_notes': 'State Notes',
      'today_doses': "Today's Doses",
      'usage_stats': 'Substance Usage',
      'tolerance_preview': 'Tolerance',
    },
    pkHeaderMeta: (n) => n == 0 ? 'PK' : 'PK · $n',
    usageMeta30d: '30d',
    toleranceMeta60d: '60d',
    emptyCardHint: 'No active data yet · appears automatically',
    myStatsTitle: 'My Statistics',
    toleranceTitle: 'Tolerance',
    recentThreeDoses: 'Recent 3 doses',
    targetRangeSettingsTitle: 'Target Range Settings',
  ),
  VlLocale.zhTW: DashboardMessages(
    doneLabel: '完成',
    layoutActionLabel: '調整佈局',
    customizeLayoutTitle: '調整佈局',
    resetDefaultLabel: '恢復預設',
    addCardsLabel: '添加卡片',
    dockExpand: '展開',
    dockFull: '全螢幕',
    dockCollapse: '收起',
    spanFull: '全寬',
    spanHalf: '半寬',
    breakpointCompact: '單欄',
    breakpointMedium: '雙欄',
    breakpointWide: '三欄',
    cardTitles: const {
      'pk': '血藥濃度',
      'subjective_effect': '主觀藥效',
      'target_occupancy': '靶點佔有率',
      'state_notes': '狀態留意',
      'today_doses': '當日用藥',
      'usage_stats': '物質使用分佈',
      'tolerance_preview': '耐受性預測',
    },
    pkHeaderMeta: (n) => n == 0 ? 'PK' : 'PK · $n 種',
    usageMeta30d: '近 30 天',
    toleranceMeta60d: '近 2 個月',
    emptyCardHint: '暫無資料 · 記錄對應藥物後自動顯示',
    myStatsTitle: '我的統計資料',
    toleranceTitle: '耐受性預測',
    recentThreeDoses: '最近三次用藥',
    targetRangeSettingsTitle: '目標區間設定',
  ),
  VlLocale.ja: DashboardMessages(
    doneLabel: '完了',
    layoutActionLabel: 'レイアウト',
    customizeLayoutTitle: 'レイアウト編集',
    resetDefaultLabel: 'リセット',
    addCardsLabel: 'カードを追加',
    dockExpand: '展開',
    dockFull: '全画面',
    dockCollapse: '閉じる',
    spanFull: '全幅',
    spanHalf: '半幅',
    breakpointCompact: '1列',
    breakpointMedium: '2列',
    breakpointWide: '3列',
    cardTitles: const {
      'pk': '血中濃度',
      'subjective_effect': '主観薬効',
      'target_occupancy': '標的占有率',
      'state_notes': '状態の目安',
      'today_doses': '本日の服用',
      'usage_stats': '物質使用分布',
      'tolerance_preview': '耐性予測',
    },
    pkHeaderMeta: (n) => n == 0 ? 'PK' : 'PK · $n 種',
    usageMeta30d: '過去 30 日',
    toleranceMeta60d: '過去 2 ヶ月',
    emptyCardHint: 'データなし · 記録すると自動で表示されます',
    myStatsTitle: '統計データ',
    toleranceTitle: '耐性予測',
    recentThreeDoses: '直近3回の記録',
    targetRangeSettingsTitle: '目標範囲設定',
  ),
  VlLocale.zhCN: DashboardMessages(
    doneLabel: '完成',
    layoutActionLabel: '调整布局',
    customizeLayoutTitle: '调整布局',
    resetDefaultLabel: '恢复默认',
    addCardsLabel: '添加卡片',
    dockExpand: '展开',
    dockFull: '全屏',
    dockCollapse: '收起',
    spanFull: '全宽',
    spanHalf: '半宽',
    breakpointCompact: '单栏',
    breakpointMedium: '双栏',
    breakpointWide: '三栏',
    cardTitles: const {
      'pk': '血药浓度',
      'subjective_effect': '主观药效',
      'target_occupancy': '靶点占有率',
      'state_notes': '状态留意',
      'today_doses': '当日用药',
      'usage_stats': '物质使用分布',
      'tolerance_preview': '耐受性预测',
    },
    pkHeaderMeta: (n) => n == 0 ? 'PK' : 'PK · $n 种',
    usageMeta30d: '近 30 天',
    toleranceMeta60d: '近 2 个月',
    emptyCardHint: '暂无数据 · 记录对应药物后自动显示',
    myStatsTitle: '我的统计资料',
    toleranceTitle: '耐受性预测',
    recentThreeDoses: '最近三次用药',
    targetRangeSettingsTitle: '目标区间设置',
  ),
};

DashboardMessages getDashboardMessages(VlLocale locale) =>
    kDashboardMessages[locale] ?? kDashboardMessages[VlLocale.zhCN]!;
