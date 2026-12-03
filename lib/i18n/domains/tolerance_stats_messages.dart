import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';

/// Unified i18n bundle for Tolerance Analysis, Tolerance Detail, Insights
/// Tolerance section, Home Stats Preview Cards, Substance Statistics, and Day
/// Detail screens.
class ToleranceStatsMessages {
  const ToleranceStatsMessages({
    required this.nowLabel,
    required this.hereLabel,
    required this.useCompactDatesOnly,
    required this.monthLabel,
    required this.monthDayLabel,
    required this.buildSpeeds,
    required this.weekUnit,
    required this.dayUnit,
    required this.crossGroups,
    // Home stats preview cards
    required this.homeUsageEyebrow,
    required this.homeUsageEmptyTitle,
    required this.homeToleranceEyebrow,
    required this.homeToleranceWindowMeta,
    // Day detail view
    required this.dayPkTitle,
    required this.dayEffectTitle,
    required this.dayOccupancyTitle,
    required this.dayRecordedDosesTitle,
    required this.dayPkSub,
    required this.dayEffectSub,
    required this.dayPeakLabel,
    required this.dayAccumulatedToleranceTitle,
    required this.dayPast1MonthMeta,
    // Insights tolerance section
    required this.insightsTolTitle,
    required this.insightsTolActiveMeta,
    required this.rangeDays7,
    required this.rangeDays30,
    required this.rangeDays60,
    required this.insightsOdeSubtitle,
    required this.insightsTimelineSubtitle,
    required this.insightsEmptyTitle,
    required this.insightsEmptyBody,
    required this.openFullForecastBtn,
    required this.activeTolBadge,
    required this.baselineBadge,
    required this.receptorSensitivityText,
    required this.peakPctText,
    required this.halfDateText,
    required this.zeroDateText,
    required this.crossPeersText,
    required this.crossClassText,
    // Tolerance detail view
    required this.detailTitle,
    required this.windowMonth1,
    required this.windowMonth2,
    required this.windowMonth6,
    required this.detailOdeHeader,
    required this.detailTimelineHeader,
    required this.fullTolLabel,
    required this.halfTolLabel,
    required this.zeroTolLabel,
    required this.sensitivityShiftLabel,
    required this.odeParamsLabel,
    required this.crossWithGroupText,
    required this.etaDateSuffix,
    required this.detailEmptyTitle,
    required this.detailEmptyDesc,
    required this.legendFull,
    required this.legendHalf,
    required this.modelDisclaimer,
    // Substance stats view
    required this.metricCountLabel,
    required this.metricCommonDoseLabel,
    required this.statsWin14d,
    required this.statsWin30d,
    required this.statsWin8w,
    required this.statsWin26w,
    required this.statsWin12m,
    required this.statsSinceText,
    required this.statsEmptyTitle,
    required this.statsCountValue,
  });

  final String nowLabel;
  final String hereLabel;
  final bool useCompactDatesOnly;
  final String Function(int month) monthLabel;
  final String Function(int month, int day, {required bool compact})
  monthDayLabel;
  final Map<ToleranceBuildSpeed, String> buildSpeeds;
  final String Function(int count) weekUnit;
  final String dayUnit;
  final Map<String, String> crossGroups;

  final String homeUsageEyebrow;
  final String homeUsageEmptyTitle;
  final String homeToleranceEyebrow;
  final String homeToleranceWindowMeta;

  final String dayPkTitle;
  final String dayEffectTitle;
  final String dayOccupancyTitle;
  final String dayRecordedDosesTitle;
  final String Function(String peakTime, String avgText) dayPkSub;
  final String Function(String peakTime, int doseCount) dayEffectSub;
  final String dayPeakLabel;
  final String dayAccumulatedToleranceTitle;
  final String dayPast1MonthMeta;

  final String insightsTolTitle;
  final String Function(int active, int total) insightsTolActiveMeta;
  final String rangeDays7;
  final String rangeDays30;
  final String rangeDays60;
  final String insightsOdeSubtitle;
  final String insightsTimelineSubtitle;
  final String insightsEmptyTitle;
  final String insightsEmptyBody;
  final String openFullForecastBtn;
  final String Function(int pct) activeTolBadge;
  final String baselineBadge;
  final String Function(int rPct) receptorSensitivityText;
  final String Function(int pPct) peakPctText;
  final String Function(String date) halfDateText;
  final String Function(String date) zeroDateText;
  final String Function(String groupLabel, String peers) crossPeersText;
  final String Function(String groupLabel) crossClassText;

  final String detailTitle;
  final String windowMonth1;
  final String windowMonth2;
  final String windowMonth6;
  final String detailOdeHeader;
  final String detailTimelineHeader;
  final String fullTolLabel;
  final String halfTolLabel;
  final String zeroTolLabel;
  final String sensitivityShiftLabel;
  final String odeParamsLabel;
  final String Function(String groupLabel) crossWithGroupText;
  final String Function(String date) etaDateSuffix;
  final String detailEmptyTitle;
  final String detailEmptyDesc;
  final String legendFull;
  final String legendHalf;
  final String modelDisclaimer;

  final String metricCountLabel;
  final String metricCommonDoseLabel;
  final String statsWin14d;
  final String statsWin30d;
  final String statsWin8w;
  final String statsWin26w;
  final String statsWin12m;
  final String Function(String metricText, DateTime start) statsSinceText;
  final String statsEmptyTitle;
  final String Function(int count) statsCountValue;

  String buildSpeedLabel(ToleranceBuildSpeed speed) =>
      buildSpeeds[speed] ?? speed.name;

  String crossGroupLabel(String group) => crossGroups[group] ?? group;

  String formatDaysRange((double, double) range) {
    final lo = range.$1;
    final hi = range.$2;
    if (lo >= 7 && hi >= 7 && lo % 7 == 0 && hi % 7 == 0) {
      final wLo = (lo / 7).round();
      final wHi = (hi / 7).round();
      final unit = weekUnit(wHi);
      return wLo == wHi ? '$wLo $unit' : '$wLo - $wHi $unit';
    }
    final dLo = lo.round();
    final dHi = hi.round();
    return dLo == dHi ? '$dLo $dayUnit' : '$dLo - $dHi $dayUnit';
  }
}

final Map<VlLocale, ToleranceStatsMessages> kToleranceStatsMessages = {
  VlLocale.en: ToleranceStatsMessages(
    nowLabel: 'Now',
    hereLabel: 'Here',
    useCompactDatesOnly: true,
    monthLabel: (m) => '$m',
    monthDayLabel: (m, d, {required compact}) => '$m/$d',
    buildSpeeds: const {
      ToleranceBuildSpeed.immediate: 'Almost immediately after ingestion',
      ToleranceBuildSpeed.fewDays: 'Within a few days of continuous use',
      ToleranceBuildSpeed.oneWeek: 'Within a week of continuous use',
      ToleranceBuildSpeed.prolonged: 'Develops with prolonged repeated use',
      ToleranceBuildSpeed.rapidRepeated: 'Develops rapidly with redosing',
    },
    weekUnit: (c) => c > 1 ? 'weeks' : 'week',
    dayUnit: 'days',
    crossGroups: const {
      'dissociatives': 'Dissociatives',
      'benzodiazepines': 'Benzodiazepines',
      'psychedelics': 'Psychedelics',
      'opioids': 'Opioids',
      'stimulants': 'Dopaminergic stimulants',
      'empathogens': 'Empathogens / Serotonergics',
      'cannabinoids': 'Cannabinoids',
      'gabapentinoids': 'Gabapentinoids',
      'antipsychotics': 'Antipsychotics',
      'antidepressants': 'Antidepressants',
      'gabaergics': 'GABAergic depressants',
      'xanthines': 'Xanthines',
      'nicotinics': 'Nicotinic agonists',
      'deliriants': 'Deliriants',
    },
    homeUsageEyebrow: 'Substance Usage · Past 30 Days',
    homeUsageEmptyTitle: 'No recent doses',
    homeToleranceEyebrow: 'Current Tolerance',
    homeToleranceWindowMeta: 'Past 2 months',
    dayPkTitle: 'Blood Concentration',
    dayEffectTitle: 'Subjective Effect Curve',
    dayOccupancyTitle: 'Target Occupancy',
    dayRecordedDosesTitle: 'Recorded Doses',
    dayPkSub: (peakTime, avgText) => 'Peak $peakTime · Avg $avgText',
    dayEffectSub: (peakTime, doseCount) =>
        'Peak $peakTime · $doseCount dose(s)',
    dayPeakLabel: 'Peak',
    dayAccumulatedToleranceTitle: 'Accumulated Tolerance',
    dayPast1MonthMeta: 'Past 1 month',
    insightsTolTitle: 'Tolerance Analysis',
    insightsTolActiveMeta: (active, total) => '$active active / $total',
    rangeDays7: '7d',
    rangeDays30: '30d',
    rangeDays60: '60d',
    insightsOdeSubtitle: 'Receptor Downregulation · 1 - R(t)',
    insightsTimelineSubtitle: 'Tolerance Period Chart',
    insightsEmptyTitle: 'PK/PD Receptor Tolerance Model Ready',
    insightsEmptyBody:
        'Tracks single, repeated, and stacked dosing via dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R. Tolerance 1 - R(t) and EC50/R(t) right-shifted Hill effects appear automatically once tracked doses are recorded.',
    openFullForecastBtn: 'Open Full Tolerance Forecast',
    activeTolBadge: (pct) => 'Tol $pct%',
    baselineBadge: 'Baseline',
    receptorSensitivityText: (rPct) => 'R(t) $rPct%',
    peakPctText: (pPct) => 'Peak $pPct%',
    halfDateText: (d) => 'Half $d',
    zeroDateText: (d) => 'Zero $d',
    crossPeersText: (grp, peers) => 'Cross-tolerance ($grp): $peers',
    crossClassText: (grp) => 'Cross-tolerance class: $grp',
    detailTitle: 'Tolerance Analysis',
    windowMonth1: '1 Mo',
    windowMonth2: '2 Mo',
    windowMonth6: '6 Mo',
    detailOdeHeader: 'Receptor Tolerance Curve · 1 - R(t)',
    detailTimelineHeader: 'Tolerance Timeline',
    fullTolLabel: 'Full tolerance',
    halfTolLabel: 'Half tolerance',
    zeroTolLabel: 'Zero tolerance',
    sensitivityShiftLabel: 'Receptor R(t) · EC50 shift',
    odeParamsLabel: 'ODE parameters',
    crossWithGroupText: (grp) => 'Cross-tolerance with $grp',
    etaDateSuffix: (d) => ' · est. $d',
    detailEmptyTitle: 'No tolerance data yet',
    detailEmptyDesc:
        'Record psychoactive doses to simulate receptor downregulation 1 - R(t) and effect attenuation automatically.',
    legendFull: 'Full tolerance',
    legendHalf: 'Decaying to baseline',
    modelDisclaimer:
        'Model: dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R, linked to the PK/PD Hill effect curve via EC50/R(t) right-shift (preserving high-dose breakthrough). Estimates vary individually.',
    metricCountLabel: 'Ingestions',
    metricCommonDoseLabel: 'Doses (cd)',
    statsWin14d: '14d',
    statsWin30d: '30d',
    statsWin8w: '8w',
    statsWin26w: '26w',
    statsWin12m: '12m',
    statsSinceText: (m, start) =>
        '$m since ${start.year}-${start.month}-${start.day}',
    statsEmptyTitle: 'No records in this window',
    statsCountValue: (c) => '${c}x',
  ),
  VlLocale.zhTW: ToleranceStatsMessages(
    nowLabel: '現在',
    hereLabel: '這裡',
    useCompactDatesOnly: false,
    monthLabel: (m) => '$m月',
    monthDayLabel: (m, d, {required compact}) =>
        compact ? '$m/$d' : '$m月$d日',
    buildSpeeds: const {
      ToleranceBuildSpeed.immediate: '單次使用後幾乎立即形成',
      ToleranceBuildSpeed.fewDays: '連續使用數天內',
      ToleranceBuildSpeed.oneWeek: '連續使用一週內',
      ToleranceBuildSpeed.prolonged: '隨長期及反覆使用而形成',
      ToleranceBuildSpeed.rapidRepeated: '隨反覆使用迅速形成',
    },
    weekUnit: (_) => '週',
    dayUnit: '天',
    crossGroups: const {
      'dissociatives': '解離劑',
      'benzodiazepines': '苯二氮平類',
      'psychedelics': '致幻劑',
      'opioids': '阿片類',
      'stimulants': '興奮劑',
      'empathogens': '共情劑',
      'cannabinoids': '大麻素類',
      'gabapentinoids': '加巴噴丁類',
      'antipsychotics': '抗精神病藥',
      'antidepressants': '抗憂鬱藥',
      'gabaergics': 'GABA 能抑制劑',
      'xanthines': '黃嘌呤類',
      'nicotinics': '尼古丁受體激動劑',
      'deliriants': '譫妄劑',
    },
    homeUsageEyebrow: '物質使用分佈 · 近 30 天',
    homeUsageEmptyTitle: '近一個月暫無記錄',
    homeToleranceEyebrow: '目前耐受性',
    homeToleranceWindowMeta: '過去 2 個月',
    dayPkTitle: '當日血藥濃度曲線',
    dayEffectTitle: '當日主觀藥效曲線',
    dayOccupancyTitle: '當日靶點佔有率',
    dayRecordedDosesTitle: '當日用藥記錄',
    dayPkSub: (peakTime, avgText) => '峰值 $peakTime · 均濃 $avgText',
    dayEffectSub: (peakTime, doseCount) => '峰值 $peakTime · $doseCount 次用藥',
    dayPeakLabel: '當日峰值',
    dayAccumulatedToleranceTitle: '截至此處累積的耐受性',
    dayPast1MonthMeta: '過去 1 個月',
    insightsTolTitle: '耐受性分析',
    insightsTolActiveMeta: (active, total) => '活躍 $active / $total',
    rangeDays7: '7天',
    rangeDays30: '30天',
    rangeDays60: '60天',
    insightsOdeSubtitle: '受體下調耐藥曲線 · 1 - R(t)',
    insightsTimelineSubtitle: '耐受週期圖',
    insightsEmptyTitle: 'PK/PD 受體耐受模型已就緒',
    insightsEmptyBody:
        '基於飽和受體下調方程 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R 連續追蹤耐藥累積 1 - R(t)，並透過 EC50/R(t) 動態右移聯動 PK/PD 主觀藥效曲線。記錄用藥後即可檢視完整分析。',
    openFullForecastBtn: '展開完整耐受預測與明細',
    activeTolBadge: (pct) => '耐藥 $pct%',
    baselineBadge: '已消退',
    receptorSensitivityText: (rPct) => '受體敏感度 $rPct%',
    peakPctText: (pPct) => '峰值 $pPct%',
    halfDateText: (d) => '減半 $d',
    zeroDateText: (d) => '消退 $d',
    crossPeersText: (grp, peers) => '交叉耐受（$grp）：$peers',
    crossClassText: (grp) => '交叉耐受類別：$grp',
    detailTitle: '耐受性與受體下調分析',
    windowMonth1: '過去1個月',
    windowMonth2: '過去2個月',
    windowMonth6: '過去6個月',
    detailOdeHeader: 'PK/PD 受體下調耐藥曲線 · 1 - R(t)',
    detailTimelineHeader: '耐受週期時間軸',
    fullTolLabel: '完全耐受',
    halfTolLabel: '耐受性減半',
    zeroTolLabel: '耐受性完全消退',
    sensitivityShiftLabel: '受體敏感度 R(t) · EC50 倍率',
    odeParamsLabel: '模型參數 (k_down / k_rec)',
    crossWithGroupText: (grp) => '與 $grp 的交叉耐受性',
    etaDateSuffix: (d) => ' · 預計 $d',
    detailEmptyTitle: '暫無耐受性預測記錄',
    detailEmptyDesc:
        '記錄精神活性物質用藥後，系統將透過 PK/PD 受體下調模型自動模擬耐藥曲線並連動藥效折損。',
    legendFull: '高耐受期',
    legendHalf: '減半至消退期',
    modelDisclaimer:
        '模型方程：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R，透過 EC50/R(t) 量效右移聯動 PK/PD 主觀藥效曲線（保留高劑量突破風險）。數值僅供參考，存在個體差異。',
    metricCountLabel: '使用紀錄',
    metricCommonDoseLabel: '劑量',
    statsWin14d: '14天',
    statsWin30d: '30天',
    statsWin8w: '8週',
    statsWin26w: '26週',
    statsWin12m: '12個月',
    statsSinceText: (m, start) =>
        '$m 自 ${start.year}年${start.month}月${start.day}日',
    statsEmptyTitle: '此時段尚無用藥紀錄',
    statsCountValue: (c) => '$c 次',
  ),
  VlLocale.ja: ToleranceStatsMessages(
    nowLabel: '現在',
    hereLabel: 'ここ',
    useCompactDatesOnly: false,
    monthLabel: (m) => '$m月',
    monthDayLabel: (m, d, {required compact}) =>
        compact ? '$m/$d' : '$m月$d日',
    buildSpeeds: const {
      ToleranceBuildSpeed.immediate: '単回使用直後にほぼ完全に形成',
      ToleranceBuildSpeed.fewDays: '数日間の連続使用で形成',
      ToleranceBuildSpeed.oneWeek: '1週間の連続使用で形成',
      ToleranceBuildSpeed.prolonged: '長期・反復使用に伴い形成',
      ToleranceBuildSpeed.rapidRepeated: '反復使用で急速に形成',
    },
    weekUnit: (_) => '週間',
    dayUnit: '日',
    crossGroups: const {
      'dissociatives': '解離性物質',
      'benzodiazepines': 'ベンゾジアゼピン系',
      'psychedelics': 'サイケデリックス',
      'opioids': 'オピオイド',
      'stimulants': '精神刺激薬',
      'empathogens': 'エンパソゲン',
      'cannabinoids': 'カンナビノイド',
      'gabapentinoids': 'ガバペンチノイド',
      'antipsychotics': '抗精神病薬',
      'antidepressants': '抗うつ薬',
      'gabaergics': 'GABA作動性抑制薬',
      'xanthines': 'キサンチン系',
      'nicotinics': 'ニコチン受容体作動薬',
      'deliriants': 'せん妄誘発薬',
    },
    homeUsageEyebrow: '物質使用グラフ · 過去 30 日',
    homeUsageEmptyTitle: '直近1ヶ月の記録なし',
    homeToleranceEyebrow: '現在の耐性',
    homeToleranceWindowMeta: '過去 2 ヶ月',
    dayPkTitle: '当日の血中濃度曲線',
    dayEffectTitle: '当日の主観薬効曲線',
    dayOccupancyTitle: '当日の標的占有率',
    dayRecordedDosesTitle: '当日の服用記録',
    dayPkSub: (peakTime, avgText) => 'ピーク $peakTime · 平均 $avgText',
    dayEffectSub: (peakTime, doseCount) => 'ピーク $peakTime · $doseCount 回',
    dayPeakLabel: '当日ピーク',
    dayAccumulatedToleranceTitle: 'この時点までの累積耐性',
    dayPast1MonthMeta: '過去 1 ヶ月',
    insightsTolTitle: '耐性ダイナミクス分析',
    insightsTolActiveMeta: (active, total) => '有効 $active / $total',
    rangeDays7: '7日',
    rangeDays30: '30日',
    rangeDays60: '60日',
    insightsOdeSubtitle: '受容体ダウンレギュレーション · 1 - R(t)',
    insightsTimelineSubtitle: '耐性タイムライン',
    insightsEmptyTitle: 'PK/PD 受容体耐性モデル待機中',
    insightsEmptyBody:
        '飽和型受容体ダウンレギュレーション式 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R で耐性 1 - R(t) を連続計算し、EC50/R(t) シフトで PK/PD 主観薬効曲線へ連動します。',
    openFullForecastBtn: '詳細な耐性予測を開く',
    activeTolBadge: (pct) => '耐性 $pct%',
    baselineBadge: '基準値',
    receptorSensitivityText: (rPct) => '感受性 R(t) $rPct%',
    peakPctText: (pPct) => 'ピーク $pPct%',
    halfDateText: (d) => '半減 $d',
    zeroDateText: (d) => '消失 $d',
    crossPeersText: (grp, peers) => '交差耐性（$grp）：$peers',
    crossClassText: (grp) => '交差耐性グループ：$grp',
    detailTitle: '耐性・受容体ダウンレギュレーション分析',
    windowMonth1: '過去1ヶ月',
    windowMonth2: '過去2ヶ月',
    windowMonth6: '過去6ヶ月',
    detailOdeHeader: 'PK/PD 受容体耐性曲線 · 1 - R(t)',
    detailTimelineHeader: '耐性タイムライン',
    fullTolLabel: '完全耐性',
    halfTolLabel: '耐性半減',
    zeroTolLabel: '耐性完全消失',
    sensitivityShiftLabel: '受容体感受性 R(t) · EC50 倍率',
    odeParamsLabel: 'ODE パラメータ',
    crossWithGroupText: (grp) => '$grp との交差耐性',
    etaDateSuffix: (d) => ' · 目安 $d',
    detailEmptyTitle: '耐性予測データがありません',
    detailEmptyDesc:
        '向精神性物質の服用を記録すると、PK/PD受容体モデルで耐性推移と薬効減衰を自動計算します。',
    legendFull: '高耐性期',
    legendHalf: '半減〜回復期',
    modelDisclaimer:
        'モデル式：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R。EC50/R(t) の用量反応右シフトにより PK/PD 主観薬効曲線へ連動しています（高用量時の突破リスクを保持）。',
    metricCountLabel: '使用回数',
    metricCommonDoseLabel: '用量',
    statsWin14d: '14日',
    statsWin30d: '30日',
    statsWin8w: '8週',
    statsWin26w: '26週',
    statsWin12m: '12ヶ月',
    statsSinceText: (m, start) =>
        '$m ${start.year}年${start.month}月${start.day}日〜',
    statsEmptyTitle: 'この期間の記録がありません',
    statsCountValue: (c) => '$c 回',
  ),
  VlLocale.zhCN: ToleranceStatsMessages(
    nowLabel: '现在',
    hereLabel: '这里',
    useCompactDatesOnly: false,
    monthLabel: (m) => '$m月',
    monthDayLabel: (m, d, {required compact}) =>
        compact ? '$m/$d' : '$m月$d日',
    buildSpeeds: const {
      ToleranceBuildSpeed.immediate: '单次使用后几乎立即形成',
      ToleranceBuildSpeed.fewDays: '连续使用数天内',
      ToleranceBuildSpeed.oneWeek: '连续使用一周内',
      ToleranceBuildSpeed.prolonged: '随长期及反复使用而形成',
      ToleranceBuildSpeed.rapidRepeated: '随反复使用迅速形成',
    },
    weekUnit: (_) => '周',
    dayUnit: '天',
    crossGroups: const {
      'dissociatives': '解离剂',
      'benzodiazepines': '苯二氮䓬类',
      'psychedelics': '致幻剂',
      'opioids': '阿片类',
      'stimulants': '兴奋剂',
      'empathogens': '共情剂',
      'cannabinoids': '大麻素类',
      'gabapentinoids': '加巴喷丁类',
      'antipsychotics': '抗精神病药',
      'antidepressants': '抗抑郁药',
      'gabaergics': 'GABA 能抑制剂',
      'xanthines': '黄嘌呤类',
      'nicotinics': '尼古丁受体激动剂',
      'deliriants': '谵妄剂',
    },
    homeUsageEyebrow: '物质使用分布 · 近 30 天',
    homeUsageEmptyTitle: '近一个月暂无记录',
    homeToleranceEyebrow: '目前耐受性',
    homeToleranceWindowMeta: '过去 2 个月',
    dayPkTitle: '当日血药浓度曲线',
    dayEffectTitle: '当日主观药效曲线',
    dayOccupancyTitle: '当日靶点占有率',
    dayRecordedDosesTitle: '当日用药记录',
    dayPkSub: (peakTime, avgText) => '峰值 $peakTime · 均浓 $avgText',
    dayEffectSub: (peakTime, doseCount) => '峰值 $peakTime · $doseCount 次用药',
    dayPeakLabel: '当日峰值',
    dayAccumulatedToleranceTitle: '截至此处累积的耐受性',
    dayPast1MonthMeta: '过去 1 个月',
    insightsTolTitle: '耐受性分析',
    insightsTolActiveMeta: (active, total) => '活跃 $active / $total',
    rangeDays7: '7天',
    rangeDays30: '30天',
    rangeDays60: '60天',
    insightsOdeSubtitle: '受体下调耐药曲线 · 1 - R(t)',
    insightsTimelineSubtitle: '耐受周期图',
    insightsEmptyTitle: 'PK/PD 受体耐受模型已就绪',
    insightsEmptyBody:
        '基于饱和受体下调方程 dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R 连续追踪耐药累积 1 - R(t)，并通过 EC50/R(t) 动态右移联动 PK/PD 主观药效曲线。记录用药后即可查看详细分析。',
    openFullForecastBtn: '展开完整耐受预测与明细',
    activeTolBadge: (pct) => '耐药 $pct%',
    baselineBadge: '已消退',
    receptorSensitivityText: (rPct) => '受体敏感度 $rPct%',
    peakPctText: (pPct) => '峰值 $pPct%',
    halfDateText: (d) => '减半 $d',
    zeroDateText: (d) => '消退 $d',
    crossPeersText: (grp, peers) => '交叉耐受（$grp）：$peers',
    crossClassText: (grp) => '交叉耐受类别：$grp',
    detailTitle: '耐受性与受体下调分析',
    windowMonth1: '过去1个月',
    windowMonth2: '过去2个月',
    windowMonth6: '过去6个月',
    detailOdeHeader: 'PK/PD 受体下调耐药曲线 · 1 - R(t)',
    detailTimelineHeader: '耐受周期时间轴',
    fullTolLabel: '完全耐受',
    halfTolLabel: '耐受性减半',
    zeroTolLabel: '耐受性完全消退',
    sensitivityShiftLabel: '受体敏感度 R(t) · EC50 倍率',
    odeParamsLabel: '模型参数 (k_down / k_rec)',
    crossWithGroupText: (grp) => '与 $grp 的交叉耐受性',
    etaDateSuffix: (d) => ' · 预计 $d',
    detailEmptyTitle: '暂无耐受性预测记录',
    detailEmptyDesc:
        '记录精神活性物质用药后，系统将通过 PK/PD 受体下调模型自动模拟耐药曲线并联动药效折损。',
    legendFull: '高耐受期',
    legendHalf: '减半至消退期',
    modelDisclaimer:
        '模型方程：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R，通过 EC50/R(t) 量效右移联动 PK/PD 主观药效曲线（保留高剂量突破风险）。数值仅供参考，存在个体差异。',
    metricCountLabel: '使用记录',
    metricCommonDoseLabel: '剂量',
    statsWin14d: '14天',
    statsWin30d: '30天',
    statsWin8w: '8周',
    statsWin26w: '26周',
    statsWin12m: '12个月',
    statsSinceText: (m, start) =>
        '$m 自 ${start.year}年${start.month}月${start.day}日',
    statsEmptyTitle: '此时段尚无用药记录',
    statsCountValue: (c) => '$c 次',
  ),
};

ToleranceStatsMessages getToleranceStatsMessages(VlLocale locale) =>
    kToleranceStatsMessages[locale] ?? kToleranceStatsMessages[VlLocale.zhCN]!;
