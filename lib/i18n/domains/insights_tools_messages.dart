import 'package:valance_ui/valance_ui.dart';

class InsightsToolsMessages {
  const InsightsToolsMessages({
    required this.isZh,
    required this.receptorSystemLabels,
    required this.endocrineAxisLabel,
    required this.formatDurationMin,
    required this.formatDurationHour,
    required this.formatDurationDay,
    // Nav labels
    required this.toolsNavLabel,
    required this.inventoryNavLabel,
    // Insights Hub (7 modules matching Piru)
    required this.insightsHubHeader,
    required this.usageTitle,
    required this.usageEmptySub,
    required this.usageSummarySub,
    required this.adherenceTitle,
    required this.adherenceEmptySub,
    required this.adherenceSummarySub,
    required this.inBodyTitle,
    required this.inBodyEmptySub,
    required this.inBodySummarySub,
    required this.modeledTolTitle,
    required this.modeledTolEmptyHeadline,
    required this.modeledTolEmptySub,
    required this.modeledTolActiveSub,
    required this.receptorLoadTitle,
    required this.receptorLoadSub,
    required this.receptorLoadActiveSub,
    required this.patternsTitle,
    required this.patternsSub,
    required this.reportsTitle,
    required this.reportsSub,
    // Adherence detail
    required this.adherenceOverallRate,
    required this.adherenceStreakDays,
    required this.adherenceCompletedVsScheduled,
    required this.adherencePerPlanHeader,
    required this.adherenceHeatmapHeader,
    required this.adherenceNoPlansTitle,
    required this.adherenceNoPlansDesc,
    // In Body detail
    required this.inBodyPkHeader,
    required this.inBodyPdHeader,
    required this.inBodyClearanceEta,
    required this.inBodyRemainingTime,
    required this.inBodyNothingActiveTitle,
    required this.inBodyNothingActiveDesc,
    // Receptor Load detail
    required this.receptorLoadWindow24h,
    required this.receptorLoadWindow7d,
    required this.receptorLoadWindow30d,
    required this.receptorLoadChartTitle,
    required this.receptorLoadCurrentLabel,
    required this.receptorLoadPeakLabel,
    required this.receptorLoadAvgLabel,
    required this.receptorLoadEmptyTitle,
    required this.receptorLoadEmptyDesc,
    // Patterns detail
    required this.patternsTimeOfDayHeader,
    required this.patternsWeekdayHeader,
    required this.patternsIntervalsHeader,
    required this.patternsTimeBuckets,
    required this.patternsAvgInterval,
    required this.patternsDoseCount,
    required this.patternsEmptyTitle,
    required this.patternsEmptyDesc,
    // Reports detail
    required this.reportRange7d,
    required this.reportRange30d,
    required this.reportRange90d,
    required this.reportRangeAll,
    required this.reportSectionsHeader,
    required this.reportIncludeUsage,
    required this.reportIncludeAdherence,
    required this.reportIncludeInBody,
    required this.reportIncludeLabs,
    required this.reportIncludeFeelings,
    required this.reportIncludeInventory,
    required this.reportCopyBtn,
    required this.reportExportBtn,
    required this.reportCopiedToast,
    required this.reportExportedToast,
    required this.reportPreviewHeader,
    // Tools Hub (9 tools matching Piru + Inventory card)
    required this.toolsHubTitle,
    required this.toolsHubSubtitle,
    required this.inventoryShortcutDesc,
    required this.toolInteractionsDesc,
    required this.toolPillboxTitle,
    required this.toolPillboxDesc,
    required this.toolHalfLifeTitle,
    required this.toolHalfLifeDesc,
    required this.toolSteadyStateTitle,
    required this.toolSteadyStateDesc,
    required this.toolInjectionTitle,
    required this.toolInjectionDesc,
    required this.toolPharmSearchTitle,
    required this.toolPharmSearchDesc,
    required this.toolReceptorSearchTitle,
    required this.toolReceptorSearchDesc,
    required this.toolDiazepamTitle,
    required this.toolDiazepamDesc,
    required this.toolOpioidMmeTitle,
    required this.toolOpioidMmeDesc,
    required this.toolSolutionTitle,
    required this.toolSolutionDesc,
    // Tool shared / specifics
    required this.toolDisclaimerBanner,
    required this.pillboxSearchHint,
    required this.pillboxOfflineNote,
    required this.pillboxFormAll,
    required this.pillboxFormOral,
    required this.pillboxFormInjection,
    required this.pillboxFormTopical,
    required this.pillboxQuickLogBtn,
    required this.pillboxDetailBtn,
    required this.hlPresetDrugLabel,
    required this.hlInitialDoseLabel,
    required this.hlHalfLifeLabel,
    required this.hlElapsedLabel,
    required this.hlRemainingNow,
    required this.hlEliminationRate,
    required this.hlMilestonesHeader,
    required this.ssDoseLabel,
    required this.ssIntervalLabel,
    required this.ssHalfLifeLabel,
    required this.ssBioavailLabel,
    required this.ssAccumulationFactor,
    required this.ssPeakTroughRatio,
    required this.ssTimeTo90,
    required this.ssTimeTo97,
    required this.ssPeakBodyAmount,
    required this.ssTroughBodyAmount,
    required this.ssAvgBodyAmount,
    required this.ssLoadingRef,
    required this.injEsterLabel,
    required this.injDoseLabel,
    required this.injIntervalDaysLabel,
    required this.injWeightLabel,
    required this.injModeSingle,
    required this.injModeSteady,
    required this.injPeakLabel,
    required this.injTroughLabel,
    required this.injMeanLabel,
    required this.injTmaxLabel,
    required this.pharmFilterRouteAll,
    required this.pharmFilterHlAll,
    required this.pharmSortName,
    required this.pharmSortHlAsc,
    required this.pharmSortHlDesc,
    required this.pharmSortBioDesc,
    required this.receptorFilterAll,
    required this.bzdSourceLabel,
    required this.bzdDoseLabel,
    required this.bzdEquivalentResult,
    required this.bzdTableHeader,
    required this.bzdWarningText,
    required this.mmeDrugLabel,
    required this.mmeDailyDoseLabel,
    required this.mmeAddEntryBtn,
    required this.mmeTotalDailyLabel,
    required this.mmeTierStandard,
    required this.mmeTierCaution,
    required this.mmeTierHigh,
    required this.mmeWarningText,
    required this.mmeTableHeader,
    required this.solModeConc,
    required this.solModeDose,
    required this.solModeDilute,
    required this.solMassMgLabel,
    required this.solVolumeMlLabel,
    required this.solConcLabel,
    required this.solTargetDoseLabel,
    required this.solStockConcLabel,
    required this.solTargetConcLabel,
    required this.solFinalVolLabel,
    required this.solResultConc,
    required this.solResultVol,
    required this.solResultUnits100,
    required this.solResultTotalDoses,
    required this.solResultStockVol,
    required this.solResultDiluentVol,
    required this.solSafetyNote,
  });

  final bool isZh;
  final Map<String, String> receptorSystemLabels;
  final String Function(String name, String gid) endocrineAxisLabel;
  final String Function(int minutes) formatDurationMin;
  final String Function(String hours) formatDurationHour;
  final String Function(String days) formatDurationDay;

  String receptorLabel(String id) => receptorSystemLabels[id] ?? id;

  final String toolsNavLabel;
  final String inventoryNavLabel;

  final String insightsHubHeader;
  final String usageTitle;
  final String usageEmptySub;
  final String Function(int doses, int substances) usageSummarySub;
  final String adherenceTitle;
  final String adherenceEmptySub;
  final String Function(int pct, int streak) adherenceSummarySub;
  final String inBodyTitle;
  final String inBodyEmptySub;
  final String Function(int activeCount, String topSummary) inBodySummarySub;
  final String modeledTolTitle;
  final String modeledTolEmptyHeadline;
  final String modeledTolEmptySub;
  final String Function(int activeCount, int maxPct) modeledTolActiveSub;
  final String receptorLoadTitle;
  final String receptorLoadSub;
  final String Function(int systems, String topSystem, int pct)
  receptorLoadActiveSub;
  final String patternsTitle;
  final String patternsSub;
  final String reportsTitle;
  final String reportsSub;

  final String adherenceOverallRate;
  final String Function(int days) adherenceStreakDays;
  final String Function(int done, int total) adherenceCompletedVsScheduled;
  final String adherencePerPlanHeader;
  final String adherenceHeatmapHeader;
  final String adherenceNoPlansTitle;
  final String adherenceNoPlansDesc;

  final String inBodyPkHeader;
  final String inBodyPdHeader;
  final String Function(String eta) inBodyClearanceEta;
  final String Function(String dur) inBodyRemainingTime;
  final String inBodyNothingActiveTitle;
  final String inBodyNothingActiveDesc;

  final String receptorLoadWindow24h;
  final String receptorLoadWindow7d;
  final String receptorLoadWindow30d;
  final String receptorLoadChartTitle;
  final String receptorLoadCurrentLabel;
  final String receptorLoadPeakLabel;
  final String receptorLoadAvgLabel;
  final String receptorLoadEmptyTitle;
  final String receptorLoadEmptyDesc;

  final String patternsTimeOfDayHeader;
  final String patternsWeekdayHeader;
  final String patternsIntervalsHeader;
  final List<String> patternsTimeBuckets;
  final String Function(String interval) patternsAvgInterval;
  final String Function(int count) patternsDoseCount;
  final String patternsEmptyTitle;
  final String patternsEmptyDesc;

  final String reportRange7d;
  final String reportRange30d;
  final String reportRange90d;
  final String reportRangeAll;
  final String reportSectionsHeader;
  final String reportIncludeUsage;
  final String reportIncludeAdherence;
  final String reportIncludeInBody;
  final String reportIncludeLabs;
  final String reportIncludeFeelings;
  final String reportIncludeInventory;
  final String reportCopyBtn;
  final String reportExportBtn;
  final String reportCopiedToast;
  final String reportExportedToast;
  final String reportPreviewHeader;

  final String toolsHubTitle;
  final String toolsHubSubtitle;
  final String Function(int total, int low) inventoryShortcutDesc;
  final String Function(int count) toolInteractionsDesc;
  final String toolPillboxTitle;
  final String toolPillboxDesc;
  final String toolHalfLifeTitle;
  final String toolHalfLifeDesc;
  final String toolSteadyStateTitle;
  final String toolSteadyStateDesc;
  final String toolInjectionTitle;
  final String toolInjectionDesc;
  final String toolPharmSearchTitle;
  final String toolPharmSearchDesc;
  final String toolReceptorSearchTitle;
  final String toolReceptorSearchDesc;
  final String toolDiazepamTitle;
  final String toolDiazepamDesc;
  final String toolOpioidMmeTitle;
  final String toolOpioidMmeDesc;
  final String toolSolutionTitle;
  final String toolSolutionDesc;

  final String toolDisclaimerBanner;
  final String pillboxSearchHint;
  final String pillboxOfflineNote;
  final String pillboxFormAll;
  final String pillboxFormOral;
  final String pillboxFormInjection;
  final String pillboxFormTopical;
  final String pillboxQuickLogBtn;
  final String pillboxDetailBtn;

  final String hlPresetDrugLabel;
  final String hlInitialDoseLabel;
  final String hlHalfLifeLabel;
  final String hlElapsedLabel;
  final String hlRemainingNow;
  final String hlEliminationRate;
  final String hlMilestonesHeader;

  final String ssDoseLabel;
  final String ssIntervalLabel;
  final String ssHalfLifeLabel;
  final String ssBioavailLabel;
  final String ssAccumulationFactor;
  final String ssPeakTroughRatio;
  final String ssTimeTo90;
  final String ssTimeTo97;
  final String ssPeakBodyAmount;
  final String ssTroughBodyAmount;
  final String ssAvgBodyAmount;
  final String ssLoadingRef;

  final String injEsterLabel;
  final String injDoseLabel;
  final String injIntervalDaysLabel;
  final String injWeightLabel;
  final String injModeSingle;
  final String injModeSteady;
  final String injPeakLabel;
  final String injTroughLabel;
  final String injMeanLabel;
  final String injTmaxLabel;

  final String pharmFilterRouteAll;
  final String pharmFilterHlAll;
  final String pharmSortName;
  final String pharmSortHlAsc;
  final String pharmSortHlDesc;
  final String pharmSortBioDesc;

  final String receptorFilterAll;

  final String bzdSourceLabel;
  final String bzdDoseLabel;
  final String bzdEquivalentResult;
  final String bzdTableHeader;
  final String bzdWarningText;

  final String mmeDrugLabel;
  final String mmeDailyDoseLabel;
  final String mmeAddEntryBtn;
  final String mmeTotalDailyLabel;
  final String mmeTierStandard;
  final String mmeTierCaution;
  final String mmeTierHigh;
  final String mmeWarningText;
  final String mmeTableHeader;

  final String solModeConc;
  final String solModeDose;
  final String solModeDilute;
  final String solMassMgLabel;
  final String solVolumeMlLabel;
  final String solConcLabel;
  final String solTargetDoseLabel;
  final String solStockConcLabel;
  final String solTargetConcLabel;
  final String solFinalVolLabel;
  final String solResultConc;
  final String solResultVol;
  final String solResultUnits100;
  final String solResultTotalDoses;
  final String solResultStockVol;
  final String solResultDiluentVol;
  final String solSafetyNote;
}

final Map<VlLocale, InsightsToolsMessages> kInsightsToolsMessages = {
  VlLocale.zhCN: InsightsToolsMessages(
    isZh: true,
    receptorSystemLabels: const {
      'sert': '5-HT / SERT',
      'net': 'NET (去甲肾上腺素)',
      'd2': 'D2 多巴胺受体',
      'gaba_bzd': 'GABA-A / BZD',
      'nmda': 'NMDA / 解离',
      'ht2a': '5-HT2A',
      'opioid': 'μ-阿片受体',
      'stimulant': 'DAT / NET 兴奋',
      'endocrine': '内分泌受体 (ER/AR/PR)',
      'mood_stabilizer': '离子通道 / 心境稳定',
    },
    endocrineAxisLabel: (name, gid) => '$name 受体轴 ($gid)',
    formatDurationMin: (m) => '$m 分钟',
    formatDurationHour: (h) => '$h 小时',
    formatDurationDay: (d) => '$d 天',
    toolsNavLabel: '工具',
    inventoryNavLabel: '库存',
    insightsHubHeader: '药理与记录洞察',
    usageTitle: '使用',
    usageEmptySub: '尚未新增记录',
    usageSummarySub: (d, s) => '近 30 天 $d 次记录 · $s 种物质',
    adherenceTitle: '依从性',
    adherenceEmptySub: '新增你的用药计划以查看依从性',
    adherenceSummarySub: (pct, st) => '近 14 天完成率 $pct% · 连续达标 $st 天',
    inBodyTitle: '体内',
    inBodyEmptySub: '目前无活性物质',
    inBodySummarySub: (n, top) => '$n 项当前活跃 · $top',
    modeledTolTitle: '模型推算耐受',
    modeledTolEmptyHeadline: '模型中没有值得注意的内容',
    modeledTolEmptySub: '仅根据日记中的记录估计。',
    modeledTolActiveSub: (n, pct) => '$n 项活跃耐受 · 最高 $pct%',
    receptorLoadTitle: '受体负荷',
    receptorLoadSub: '各机制随时间被驱动的程度',
    receptorLoadActiveSub: (n, top, pct) => '$n 个系统活跃 · 峰值 $top $pct%',
    patternsTitle: '规律',
    patternsSub: '时段节律与感受联动',
    reportsTitle: '报告',
    reportsSub: '导出结构化临床摘要',
    adherenceOverallRate: '周期依从率',
    adherenceStreakDays: (d) => '连续 $d 天达标',
    adherenceCompletedVsScheduled: (done, total) => '已记录 $done / 计划 $total 次',
    adherencePerPlanHeader: '各计划完成情况',
    adherenceHeatmapHeader: '近 14 日依从热图',
    adherenceNoPlansTitle: '暂无已配置的用药计划',
    adherenceNoPlansDesc: '前往「规划」新建每周用药计划后，系统将自动统计每日完成率与连续达标天数。',
    inBodyPkHeader: '血药浓度估算（PK）',
    inBodyPdHeader: '活性药效 / 靶点占用（PD）',
    inBodyClearanceEta: (eta) => '预计清除：$eta',
    inBodyRemainingTime: (dur) => '剩余约 $dur',
    inBodyNothingActiveTitle: '当前体内无显著活性物质',
    inBodyNothingActiveDesc: '所有已记录剂量的估算血药浓度与药效已回落至基线附近。',
    receptorLoadWindow24h: '24小时',
    receptorLoadWindow7d: '7天',
    receptorLoadWindow30d: '30天',
    receptorLoadChartTitle: '受体/转运体系统驱动轨迹 (0–100%)',
    receptorLoadCurrentLabel: '当前负荷',
    receptorLoadPeakLabel: '区间峰值',
    receptorLoadAvgLabel: '均值',
    receptorLoadEmptyTitle: '区间内暂无受体负荷数据',
    receptorLoadEmptyDesc: '记录具有药理或靶点占用模型的药物后，此处将按系统汇总各机制被驱动的程度。',
    patternsTimeOfDayHeader: '一日用药时段分布',
    patternsWeekdayHeader: '星期分布',
    patternsIntervalsHeader: '常见给药间隔',
    patternsTimeBuckets: const ['凌晨 0-6', '上午 6-12', '下午 12-18', '晚间 18-24'],
    patternsAvgInterval: (s) => '平均间隔 $s',
    patternsDoseCount: (n) => '$n 次记录',
    patternsEmptyTitle: '记录不足，暂未发现明显规律',
    patternsEmptyDesc: '持续记录用药与感受坐标后，此处将展示你的时段节律、星期分布与间隔规律。',
    reportRange7d: '7天',
    reportRange30d: '30天',
    reportRange90d: '90天',
    reportRangeAll: '全部',
    reportSectionsHeader: '包含内容',
    reportIncludeUsage: '用药频率与剂量汇总',
    reportIncludeAdherence: '计划依从性统计',
    reportIncludeInBody: '当前体内水平与耐受',
    reportIncludeLabs: '血检与校准记录',
    reportIncludeFeelings: '感受坐标摘要',
    reportIncludeInventory: '当前药物库存余量',
    reportCopyBtn: '复制报告文本',
    reportExportBtn: '导出 Markdown 文件',
    reportCopiedToast: '报告已复制到剪贴板',
    reportExportedToast: '报告文件已导出',
    reportPreviewHeader: '报告预览',
    toolsHubTitle: '药理工具',
    toolsHubSubtitle: '离线药代计算、受体与药理检索、等效换算与库存管理。',
    inventoryShortcutDesc: (tot, low) =>
        tot == 0
            ? '管理药物规格、余量、效期与用药自动扣减'
            : '共 $tot 项库存${low > 0 ? ' · $low 项低库存预警' : ' · 余量状态正常'}',
    toolInteractionsDesc: (count) => '两两组合检查与 $count 条相互作用检索',
    toolPillboxTitle: '识别药盒',
    toolPillboxDesc: '按商品名、别名、刻字或成分检索药盒内容',
    toolHalfLifeTitle: '半衰期计算器',
    toolHalfLifeDesc: '估算活性水平随时间的衰减变化',
    toolSteadyStateTitle: '稳态',
    toolSteadyStateDesc: '重复用药最终稳定在何处，以及需要多久',
    toolInjectionTitle: '注射后血药水平',
    toolInjectionDesc: '根据注射用酯类推算激素水平',
    toolPharmSearchTitle: '药理搜寻',
    toolPharmSearchDesc: '浏览每种物质的药物动力学参数',
    toolReceptorSearchTitle: '受体搜寻',
    toolReceptorSearchDesc: '依标靶和结合/占用机制查找物质',
    toolDiazepamTitle: '地西泮等效量',
    toolDiazepamDesc: '已发表的苯二氮平等效量参考表',
    toolOpioidMmeTitle: '鸦片类 MME',
    toolOpioidMmeDesc: '已发表的口服吗啡毫克当量参考系数',
    toolSolutionTitle: '溶液计算',
    toolSolutionDesc: '溶液浓度、体积与稀释比例换算',
    toolDisclaimerBanner: '以下计算基于公开群体药代/临床参考系数，仅供学习记录参考，不构成处方或换药建议。',
    pillboxSearchHint: '输入商品名、英文名、别名或成分（如 补佳乐 / Xanax / 舍曲林）...',
    pillboxOfflineNote: '纯离线检索本地药库（涵盖商品名、通用名与别名），不上传任何隐私数据。',
    pillboxFormAll: '全部剂型',
    pillboxFormOral: '口服/舌下',
    pillboxFormInjection: '注射剂',
    pillboxFormTopical: '透皮/凝胶',
    pillboxQuickLogBtn: '快速记录',
    pillboxDetailBtn: '查看详情',
    hlPresetDrugLabel: '从药库载入半衰期（选填）',
    hlInitialDoseLabel: '初始剂量 (mg)',
    hlHalfLifeLabel: '半衰期 t½ (小时)',
    hlElapsedLabel: '已过时间 t (小时)',
    hlRemainingNow: '当前估算剩余',
    hlEliminationRate: '消除速率 ke',
    hlMilestonesHeader: '衰减里程碑',
    ssDoseLabel: '单次剂量 D (mg)',
    ssIntervalLabel: '给药间隔 τ (小时)',
    ssHalfLifeLabel: '半衰期 t½ (小时)',
    ssBioavailLabel: '生物利用度 F (%)',
    ssAccumulationFactor: '蓄积指数 R',
    ssPeakTroughRatio: '峰谷比',
    ssTimeTo90: '90% 稳态',
    ssTimeTo97: '97% 稳态 (5×t½)',
    ssPeakBodyAmount: '稳态峰值体内量',
    ssTroughBodyAmount: '稳态谷值体内量',
    ssAvgBodyAmount: '稳态平均体内量',
    ssLoadingRef: '理论负荷剂量参考',
    injEsterLabel: '注射用酯类',
    injDoseLabel: '单次注射剂量 (mg)',
    injIntervalDaysLabel: '注射间隔 (天)',
    injWeightLabel: '体重 (kg)',
    injModeSingle: '单次注射',
    injModeSteady: '周期稳态',
    injPeakLabel: '峰值 Cmax',
    injTroughLabel: '谷值 Cmin',
    injMeanLabel: '周期均值',
    injTmaxLabel: '达峰时间',
    pharmFilterRouteAll: '全部途径',
    pharmFilterHlAll: '全部半衰期',
    pharmSortName: '按名称',
    pharmSortHlAsc: '半衰期↑',
    pharmSortHlDesc: '半衰期↓',
    pharmSortBioDesc: '生物利用度↓',
    receptorFilterAll: '全部靶点系统',
    bzdSourceLabel: '选择苯二氮平 / Z类药物',
    bzdDoseLabel: '当前剂量 (mg)',
    bzdEquivalentResult: '约合口服地西泮等效量',
    bzdTableHeader: '全类别参考等效换算（Ashton / 临床参考）',
    bzdWarningText:
        '不同个体代谢速率、半衰期及不完全交叉耐受差异显著，严禁仅凭等效表自行停药或直接等量换药，减量方案请咨询专科医生。',
    mmeDrugLabel: '选择阿片类药物',
    mmeDailyDoseLabel: '每日总剂量',
    mmeAddEntryBtn: '加入每日清单',
    mmeTotalDailyLabel: '合计每日口服 MME',
    mmeTierStandard: '常规评估区间 (<50 MME/日)',
    mmeTierCaution: '需谨慎重新评估 (50–89 MME/日)',
    mmeTierHigh: '高过量/呼吸抑制风险 (≥90 MME/日)',
    mmeWarningText:
        '基于 CDC 2022 临床指南口服 MME 参考系数。MME 仅用于风险评估，绝对不可直接用于阿片轮换计算（尤其是美沙酮呈非线性蓄积）。',
    mmeTableHeader: '已发表口服 MME 转换系数表',
    solModeConc: '求浓度',
    solModeDose: '剂量→体积',
    solModeDilute: '母液稀释',
    solMassMgLabel: '溶质总质量 (mg)',
    solVolumeMlLabel: '溶剂总体积 (mL)',
    solConcLabel: '溶液浓度 (mg/mL)',
    solTargetDoseLabel: '目标单次剂量 (mg)',
    solStockConcLabel: '母液浓度 C1 (mg/mL)',
    solTargetConcLabel: '目标浓度 C2 (mg/mL)',
    solFinalVolLabel: '目标终体积 V2 (mL)',
    solResultConc: '配制浓度',
    solResultVol: '所需体积',
    solResultUnits100: 'U-100 刻度',
    solResultTotalDoses: '整瓶约含剂次',
    solResultStockVol: '取用母液体积 V1',
    solResultDiluentVol: '补加溶剂体积',
    solSafetyNote: '请反复核对毫克 (mg) 与微克 (mcg = 0.001 mg) 数量级，并做好标签与避光存放。',
  ),
  VlLocale.zhTW: InsightsToolsMessages(
    isZh: true,
    receptorSystemLabels: const {
      'sert': '5-HT / SERT',
      'net': 'NET (正腎上腺素)',
      'd2': 'D2 多巴胺受體',
      'gaba_bzd': 'GABA-A / BZD',
      'nmda': 'NMDA / 解離',
      'ht2a': '5-HT2A',
      'opioid': 'μ-鴉片受體',
      'stimulant': 'DAT / NET 興奮',
      'endocrine': '內分泌受體 (ER/AR/PR)',
      'mood_stabilizer': '離子通道 / 心境穩定',
    },
    endocrineAxisLabel: (name, gid) => '$name 受體軸 ($gid)',
    formatDurationMin: (m) => '$m 分鐘',
    formatDurationHour: (h) => '$h 小時',
    formatDurationDay: (d) => '$d 天',
    toolsNavLabel: '工具',
    inventoryNavLabel: '庫存',
    insightsHubHeader: '藥理與記錄洞察',
    usageTitle: '使用',
    usageEmptySub: '尚未新增記錄',
    usageSummarySub: (d, s) => '近 30 天 $d 次記錄 · $s 種物質',
    adherenceTitle: '依從性',
    adherenceEmptySub: '新增你的用藥計畫以查看依從性',
    adherenceSummarySub: (pct, st) => '近 14 天完成率 $pct% · 連續達標 $st 天',
    inBodyTitle: '體內',
    inBodyEmptySub: '目前無活性物質',
    inBodySummarySub: (n, top) => '$n 項目前活躍 · $top',
    modeledTolTitle: '模型推算耐受',
    modeledTolEmptyHeadline: '模型中沒有值得注意的內容',
    modeledTolEmptySub: '僅根據日記中的記錄估計。',
    modeledTolActiveSub: (n, pct) => '$n 項活躍耐受 · 最高 $pct%',
    receptorLoadTitle: '受體負荷',
    receptorLoadSub: '各機制隨時間被驅動的程度',
    receptorLoadActiveSub: (n, top, pct) => '$n 個系統活躍 · 峰值 $top $pct%',
    patternsTitle: '規律',
    patternsSub: '時段節律與感受聯動',
    reportsTitle: '報告',
    reportsSub: '匯出結構化臨床摘要',
    adherenceOverallRate: '週期依從率',
    adherenceStreakDays: (d) => '連續 $d 天達標',
    adherenceCompletedVsScheduled: (done, total) => '已記錄 $done / 計畫 $total 次',
    adherencePerPlanHeader: '各計畫完成情況',
    adherenceHeatmapHeader: '近 14 日依從熱圖',
    adherenceNoPlansTitle: '尚無已設定的用藥計畫',
    adherenceNoPlansDesc: '前往「規劃」建立每週用藥計畫後，系統將自動統計每日完成率與連續達標天數。',
    inBodyPkHeader: '血藥濃度估算（PK）',
    inBodyPdHeader: '活性藥效 / 標靶佔用（PD）',
    inBodyClearanceEta: (eta) => '預計清除：$eta',
    inBodyRemainingTime: (dur) => '剩餘約 $dur',
    inBodyNothingActiveTitle: '目前體內無顯著活性物質',
    inBodyNothingActiveDesc: '所有已記錄劑量的估算血藥濃度與藥效已回落至基線附近。',
    receptorLoadWindow24h: '24小時',
    receptorLoadWindow7d: '7天',
    receptorLoadWindow30d: '30天',
    receptorLoadChartTitle: '受體/轉運體系統驅動軌跡 (0–100%)',
    receptorLoadCurrentLabel: '目前負荷',
    receptorLoadPeakLabel: '區間峰值',
    receptorLoadAvgLabel: '均值',
    receptorLoadEmptyTitle: '區間內尚無受體負荷資料',
    receptorLoadEmptyDesc: '記錄具有藥理或標靶佔用模型的藥物後，此處將按系統彙總各機制被驅動的程度。',
    patternsTimeOfDayHeader: '一日用藥時段分佈',
    patternsWeekdayHeader: '星期分佈',
    patternsIntervalsHeader: '常見給藥間隔',
    patternsTimeBuckets: const ['凌晨 0-6', '上午 6-12', '下午 12-18', '晚間 18-24'],
    patternsAvgInterval: (s) => '平均間隔 $s',
    patternsDoseCount: (n) => '$n 次記錄',
    patternsEmptyTitle: '記錄不足，暫未發現明顯規律',
    patternsEmptyDesc: '持續記錄用藥與感受座標後，此處將展示你的時段節律、星期分佈與間隔規律。',
    reportRange7d: '7天',
    reportRange30d: '30天',
    reportRange90d: '90天',
    reportRangeAll: '全部',
    reportSectionsHeader: '包含內容',
    reportIncludeUsage: '用藥頻率與劑量彙總',
    reportIncludeAdherence: '計畫依從性統計',
    reportIncludeInBody: '目前體內水準與耐受',
    reportIncludeLabs: '抽血與校準記錄',
    reportIncludeFeelings: '感受座標摘要',
    reportIncludeInventory: '目前藥物庫存餘量',
    reportCopyBtn: '複製報告文字',
    reportExportBtn: '匯出 Markdown 檔案',
    reportCopiedToast: '報告已複製到剪貼簿',
    reportExportedToast: '報告檔案已匯出',
    reportPreviewHeader: '報告預覽',
    toolsHubTitle: '藥理工具',
    toolsHubSubtitle: '離線藥代計算、受體與藥理檢索、等效換算與庫存管理。',
    inventoryShortcutDesc: (tot, low) =>
        tot == 0
            ? '管理藥物規格、餘量、效期與用藥自動扣減'
            : '共 $tot 項庫存${low > 0 ? ' · $low 項低庫存預警' : ' · 餘量狀態正常'}',
    toolInteractionsDesc: (count) => '兩兩組合檢查與 $count 條交互作用檢索',
    toolPillboxTitle: '識別藥盒',
    toolPillboxDesc: '依商品名、別名、刻字或成分檢索藥盒內容',
    toolHalfLifeTitle: '半衰期計算器',
    toolHalfLifeDesc: '估算活性水準隨時間的變化',
    toolSteadyStateTitle: '穩態',
    toolSteadyStateDesc: '重複用藥最終穩定在何處，以及需要多久',
    toolInjectionTitle: '注射後血藥水準',
    toolInjectionDesc: '根據注射用酯類推算荷爾蒙水準',
    toolPharmSearchTitle: '藥理搜尋',
    toolPharmSearchDesc: '瀏覽每種物質的藥物動力學',
    toolReceptorSearchTitle: '受體搜尋',
    toolReceptorSearchDesc: '依標靶和結合強度查找物質',
    toolDiazepamTitle: '地西泮等效量',
    toolDiazepamDesc: '已發表的苯二氮平等效量表',
    toolOpioidMmeTitle: '鴉片類 MME',
    toolOpioidMmeDesc: '已發表的口服 MME 參考係數',
    toolSolutionTitle: '溶液計算',
    toolSolutionDesc: '溶液的濃度與溶劑體積',
    toolDisclaimerBanner: '以下計算基於公開群體藥代與臨床參考係數，僅供學習與個人記錄參考，不構成處方或換藥建議。',
    pillboxSearchHint: '輸入商品名、英文名、別名或成分...',
    pillboxOfflineNote: '純離線檢索本地藥庫（涵蓋商品名、通用名與別名），不上傳任何隱私資料。',
    pillboxFormAll: '全部劑型',
    pillboxFormOral: '口服/舌下',
    pillboxFormInjection: '注射劑',
    pillboxFormTopical: '透皮/凝膠',
    pillboxQuickLogBtn: '快速記錄',
    pillboxDetailBtn: '查看詳情',
    hlPresetDrugLabel: '從藥庫載入半衰期（選填）',
    hlInitialDoseLabel: '初始劑量 (mg)',
    hlHalfLifeLabel: '半衰期 t½ (小時)',
    hlElapsedLabel: '經過時間 t (小時)',
    hlRemainingNow: '目前估算剩餘',
    hlEliminationRate: '消除速率 ke',
    hlMilestonesHeader: '衰減里程碑',
    ssDoseLabel: '單次劑量 D (mg)',
    ssIntervalLabel: '給藥間隔 τ (小時)',
    ssHalfLifeLabel: '半衰期 t½ (小時)',
    ssBioavailLabel: '生體可用率 F (%)',
    ssAccumulationFactor: '蓄積指數 R',
    ssPeakTroughRatio: '峰谷比',
    ssTimeTo90: '90% 穩態',
    ssTimeTo97: '97% 穩態 (5×t½)',
    ssPeakBodyAmount: '穩態峰值體內量',
    ssTroughBodyAmount: '穩態谷值體內量',
    ssAvgBodyAmount: '穩態平均體內量',
    ssLoadingRef: '理論負荷劑量參考',
    injEsterLabel: '注射用酯類',
    injDoseLabel: '單次注射劑量 (mg)',
    injIntervalDaysLabel: '注射間隔 (天)',
    injWeightLabel: '體重 (kg)',
    injModeSingle: '單次注射',
    injModeSteady: '週期穩態',
    injPeakLabel: '峰值 Cmax',
    injTroughLabel: '谷值 Cmin',
    injMeanLabel: '週期均值',
    injTmaxLabel: '達峰時間',
    pharmFilterRouteAll: '全部途徑',
    pharmFilterHlAll: '全部半衰期',
    pharmSortName: '依名稱',
    pharmSortHlAsc: '半衰期↑',
    pharmSortHlDesc: '半衰期↓',
    pharmSortBioDesc: '可用率↓',
    receptorFilterAll: '全部標靶系統',
    bzdSourceLabel: '選擇苯二氮平 / Z類藥物',
    bzdDoseLabel: '目前劑量 (mg)',
    bzdEquivalentResult: '約合口服地西泮等效量',
    bzdTableHeader: '全類別參考等效換算（Ashton / 臨床參考）',
    bzdWarningText: '個體代謝與不完全交叉耐受差異顯著，嚴禁僅憑等效表自行停藥或直接等量換藥，請諮詢專科醫師。',
    mmeDrugLabel: '選擇鴉片類藥物',
    mmeDailyDoseLabel: '每日總劑量',
    mmeAddEntryBtn: '加入每日清單',
    mmeTotalDailyLabel: '合計每日口服 MME',
    mmeTierStandard: '常規評估區間 (<50 MME/日)',
    mmeTierCaution: '需謹慎重新評估 (50–89 MME/日)',
    mmeTierHigh: '高過量/呼吸抑制風險 (≥90 MME/日)',
    mmeWarningText:
        '基於 CDC 2022 臨床指南口服 MME 參考係數。MME 僅供風險評估，絕對不可直接用於鴉片輪換計算（美沙酮呈非線性蓄積）。',
    mmeTableHeader: '已發表口服 MME 轉換係數表',
    solModeConc: '求濃度',
    solModeDose: '劑量→體積',
    solModeDilute: '母液稀釋',
    solMassMgLabel: '溶質總質量 (mg)',
    solVolumeMlLabel: '溶劑總體積 (mL)',
    solConcLabel: '溶液濃度 (mg/mL)',
    solTargetDoseLabel: '目標單次劑量 (mg)',
    solStockConcLabel: '母液濃度 C1 (mg/mL)',
    solTargetConcLabel: '目標濃度 C2 (mg/mL)',
    solFinalVolLabel: '目標終體積 V2 (mL)',
    solResultConc: '配製濃度',
    solResultVol: '所需體積',
    solResultUnits100: 'U-100 刻度',
    solResultTotalDoses: '整瓶約含劑次',
    solResultStockVol: '取用母液體積 V1',
    solResultDiluentVol: '補加溶劑體積',
    solSafetyNote: '請反覆核對毫克 (mg) 與微克 (mcg = 0.001 mg) 數量級，並做好標示與避光保存。',
  ),
  VlLocale.en: InsightsToolsMessages(
    isZh: false,
    receptorSystemLabels: const {
      'sert': '5-HT / SERT',
      'net': 'NET (Norepinephrine)',
      'd2': 'D2 Dopamine',
      'gaba_bzd': 'GABA-A / BZD',
      'nmda': 'NMDA / Dissociative',
      'ht2a': '5-HT2A',
      'opioid': 'μ-Opioid',
      'stimulant': 'DAT / NET Stimulant',
      'endocrine': 'Endocrine (ER/AR/PR)',
      'mood_stabilizer': 'Ion Channel / Mood',
    },
    endocrineAxisLabel: (name, gid) => '$name Axis ($gid)',
    formatDurationMin: (m) => '${m}m',
    formatDurationHour: (h) => '${h}h',
    formatDurationDay: (d) => '${d}d',
    toolsNavLabel: 'Tools',
    inventoryNavLabel: 'Stock',
    insightsHubHeader: 'Pharmacology & Journal Insights',
    usageTitle: 'Usage',
    usageEmptySub: 'No logs added yet',
    usageSummarySub: (d, s) => '$d logs in 30d · $s substances',
    adherenceTitle: 'Adherence',
    adherenceEmptySub: 'Add a medication plan to track adherence',
    adherenceSummarySub: (pct, st) => '$pct% over 14d · ${st}d streak',
    inBodyTitle: 'In Body',
    inBodyEmptySub: 'No active substances right now',
    inBodySummarySub: (n, top) => '$n active now · $top',
    modeledTolTitle: 'Modeled Tolerance',
    modeledTolEmptyHeadline: 'Nothing notable in the model',
    modeledTolEmptySub: 'Estimated solely from your logged history.',
    modeledTolActiveSub: (n, pct) => '$n active · peak $pct%',
    receptorLoadTitle: 'Receptor Load',
    receptorLoadSub: 'How strongly each mechanism is driven over time',
    receptorLoadActiveSub: (n, top, pct) => '$n systems · $top $pct%',
    patternsTitle: 'Patterns',
    patternsSub: 'Timing cadence & mood links',
    reportsTitle: 'Reports',
    reportsSub: 'Export clinical summary',
    adherenceOverallRate: 'Period Adherence',
    adherenceStreakDays: (d) => '$d-day streak',
    adherenceCompletedVsScheduled: (done, total) => '$done / $total scheduled',
    adherencePerPlanHeader: 'Per-Plan Completion',
    adherenceHeatmapHeader: '14-Day Adherence Strip',
    adherenceNoPlansTitle: 'No scheduled plans configured',
    adherenceNoPlansDesc:
        'Create a weekly plan in Planning to automatically track completion percentages and daily streaks.',
    inBodyPkHeader: 'Estimated Plasma Levels (PK)',
    inBodyPdHeader: 'Active Effects & Target Occupancy (PD)',
    inBodyClearanceEta: (eta) => 'Clearance ETA: $eta',
    inBodyRemainingTime: (dur) => '~$dur remaining',
    inBodyNothingActiveTitle: 'No active substances right now',
    inBodyNothingActiveDesc:
        'Estimated plasma concentrations and effects from logged doses have returned to baseline.',
    receptorLoadWindow24h: '24h',
    receptorLoadWindow7d: '7d',
    receptorLoadWindow30d: '30d',
    receptorLoadChartTitle: 'Receptor / Transporter Drive Over Time (0–100%)',
    receptorLoadCurrentLabel: 'Current',
    receptorLoadPeakLabel: 'Peak',
    receptorLoadAvgLabel: 'Avg',
    receptorLoadEmptyTitle: 'No receptor load data in window',
    receptorLoadEmptyDesc:
        'Log substances with PK/PD or occupancy profiles to visualize receptor drive over time.',
    patternsTimeOfDayHeader: 'Time-of-Day Distribution',
    patternsWeekdayHeader: 'Day-of-Week Cadence',
    patternsIntervalsHeader: 'Typical Dosing Intervals',
    patternsTimeBuckets: const ['00–06', '06–12', '12–18', '18–24'],
    patternsAvgInterval: (s) => 'Avg every $s',
    patternsDoseCount: (n) => '$n logs',
    patternsEmptyTitle: 'Not enough data for patterns yet',
    patternsEmptyDesc:
        'Keep logging doses and feelings to surface cadence, timing windows, and typical intervals.',
    reportRange7d: '7d',
    reportRange30d: '30d',
    reportRange90d: '90d',
    reportRangeAll: 'All',
    reportSectionsHeader: 'Sections to Include',
    reportIncludeUsage: 'Usage frequency & totals',
    reportIncludeAdherence: 'Plan adherence summary',
    reportIncludeInBody: 'Current active levels & tolerance',
    reportIncludeLabs: 'Lab results & calibration',
    reportIncludeFeelings: 'Feelings summary',
    reportIncludeInventory: 'Medication stock snapshot',
    reportCopyBtn: 'Copy Report',
    reportExportBtn: 'Export Markdown',
    reportCopiedToast: 'Report copied to clipboard',
    reportExportedToast: 'Report exported',
    reportPreviewHeader: 'Report Preview',
    toolsHubTitle: 'Pharmacology Tools',
    toolsHubSubtitle:
        'Offline PK calculators, pharmacology & receptor search, clinical equivalency references, and stock management.',
    inventoryShortcutDesc: (tot, low) =>
        tot == 0
            ? 'Track quantities, strength, expiry dates & auto-deduct'
            : '$tot tracked${low > 0 ? ' · $low low-stock alert' : ' · stock healthy'}',
    toolInteractionsDesc: (count) => 'Pairwise checker & $count interaction rules',
    toolPillboxTitle: 'Identify Pillbox',
    toolPillboxDesc: 'Look up medications by brand, alias, or ingredient',
    toolHalfLifeTitle: 'Half-Life Calculator',
    toolHalfLifeDesc: 'Estimate active level decay over time',
    toolSteadyStateTitle: 'Steady State',
    toolSteadyStateDesc: 'Where repeated dosing settles and how long it takes',
    toolInjectionTitle: 'Post-Injection Levels',
    toolInjectionDesc: 'Estimate hormone levels from injectable esters',
    toolPharmSearchTitle: 'Pharmacology Search',
    toolPharmSearchDesc: 'Browse PK parameters across substances',
    toolReceptorSearchTitle: 'Receptor Search',
    toolReceptorSearchDesc: 'Find substances by target & binding mechanism',
    toolDiazepamTitle: 'Diazepam Equivalent',
    toolDiazepamDesc: 'Published benzodiazepine equivalency table',
    toolOpioidMmeTitle: 'Opioid MME',
    toolOpioidMmeDesc: 'Published oral MME conversion factors',
    toolSolutionTitle: 'Solution Calculator',
    toolSolutionDesc: 'Concentration, dose volume & dilution math',
    toolDisclaimerBanner:
        'Calculations use published population PK and clinical reference factors for educational logging only — never medical or switching advice.',
    pillboxSearchHint: 'Enter brand, generic, alias, or ingredient...',
    pillboxOfflineNote:
        '100% offline search over your local drug library (brands, generics, aliases) with zero data uploaded.',
    pillboxFormAll: 'All Forms',
    pillboxFormOral: 'Oral / SL',
    pillboxFormInjection: 'Injectable',
    pillboxFormTopical: 'Topical / Gel',
    pillboxQuickLogBtn: 'Quick Log',
    pillboxDetailBtn: 'Details',
    hlPresetDrugLabel: 'Pre-fill t½ from library (optional)',
    hlInitialDoseLabel: 'Initial Dose (mg)',
    hlHalfLifeLabel: 'Half-Life t½ (hours)',
    hlElapsedLabel: 'Elapsed Time t (hours)',
    hlRemainingNow: 'Estimated Remaining',
    hlEliminationRate: 'Elimination ke',
    hlMilestonesHeader: 'Decay Milestones',
    ssDoseLabel: 'Dose D (mg)',
    ssIntervalLabel: 'Interval τ (hours)',
    ssHalfLifeLabel: 'Half-Life t½ (hours)',
    ssBioavailLabel: 'Bioavailability F (%)',
    ssAccumulationFactor: 'Accumulation R',
    ssPeakTroughRatio: 'Peak / Trough',
    ssTimeTo90: '90% Steady State',
    ssTimeTo97: '97% (5×t½)',
    ssPeakBodyAmount: 'Steady-State Peak Load',
    ssTroughBodyAmount: 'Steady-State Trough Load',
    ssAvgBodyAmount: 'Steady-State Mean Load',
    ssLoadingRef: 'Theoretical Loading Ref',
    injEsterLabel: 'Injectable Ester',
    injDoseLabel: 'Injection Dose (mg)',
    injIntervalDaysLabel: 'Interval (days)',
    injWeightLabel: 'Body Weight (kg)',
    injModeSingle: 'Single Dose',
    injModeSteady: 'Steady Cycle',
    injPeakLabel: 'Peak Cmax',
    injTroughLabel: 'Trough Cmin',
    injMeanLabel: 'Cycle Mean',
    injTmaxLabel: 'Time to Peak',
    pharmFilterRouteAll: 'All Routes',
    pharmFilterHlAll: 'All Half-Lives',
    pharmSortName: 'Name',
    pharmSortHlAsc: 't½ ↑',
    pharmSortHlDesc: 't½ ↓',
    pharmSortBioDesc: 'F% ↓',
    receptorFilterAll: 'All Target Systems',
    bzdSourceLabel: 'Benzodiazepine / Z-Drug',
    bzdDoseLabel: 'Dose (mg)',
    bzdEquivalentResult: 'Approx. Oral Diazepam Equivalent',
    bzdTableHeader: 'Published Reference Equivalencies (Ashton / Clinical)',
    bzdWarningText:
        'Individual metabolism, half-lives, and incomplete cross-tolerance vary greatly. Never self-switch or abruptly stop; consult a prescriber.',
    mmeDrugLabel: 'Opioid Medication',
    mmeDailyDoseLabel: 'Total Daily Dose',
    mmeAddEntryBtn: 'Add to Daily Total',
    mmeTotalDailyLabel: 'Total Daily Oral MME',
    mmeTierStandard: 'Standard Range (<50 MME/day)',
    mmeTierCaution: 'Caution Threshold (50–89 MME/day)',
    mmeTierHigh: 'Elevated Overdose Risk (≥90 MME/day)',
    mmeWarningText:
        'Uses CDC 2022 oral MME reference factors for risk awareness only. Never use directly for opioid rotation (methadone accumulates non-linearly).',
    mmeTableHeader: 'Published Oral MME Conversion Table',
    solModeConc: 'Concentration',
    solModeDose: 'Dose → Vol',
    solModeDilute: 'Dilution',
    solMassMgLabel: 'Solute Mass (mg)',
    solVolumeMlLabel: 'Solvent Volume (mL)',
    solConcLabel: 'Concentration (mg/mL)',
    solTargetDoseLabel: 'Target Dose (mg)',
    solStockConcLabel: 'Stock Conc C1 (mg/mL)',
    solTargetConcLabel: 'Target Conc C2 (mg/mL)',
    solFinalVolLabel: 'Final Volume V2 (mL)',
    solResultConc: 'Concentration',
    solResultVol: 'Volume Needed',
    solResultUnits100: 'U-100 Syringe Units',
    solResultTotalDoses: 'Doses per Container',
    solResultStockVol: 'Stock Volume V1',
    solResultDiluentVol: 'Diluent to Add',
    solSafetyNote:
        'Always double-check mg vs mcg (0.001 mg) orders of magnitude and label prepared solutions clearly.',
  ),
  VlLocale.ja: InsightsToolsMessages(
    isZh: false,
    receptorSystemLabels: const {
      'sert': '5-HT / SERT',
      'net': 'NET (ノルアドレナリン)',
      'd2': 'D2 ドパミン受容体',
      'gaba_bzd': 'GABA-A / BZD',
      'nmda': 'NMDA / 解離',
      'ht2a': '5-HT2A',
      'opioid': 'μ-オピオイド受容体',
      'stimulant': 'DAT / NET 覚醒',
      'endocrine': '内分泌受容体 (ER/AR/PR)',
      'mood_stabilizer': 'イオンチャネル / 気分安定',
    },
    endocrineAxisLabel: (name, gid) => '$name 受容体軸 ($gid)',
    formatDurationMin: (m) => '$m分',
    formatDurationHour: (h) => '$h時間',
    formatDurationDay: (d) => '$d日',
    toolsNavLabel: 'ツール',
    inventoryNavLabel: '在庫',
    insightsHubHeader: '薬理・記録インサイト',
    usageTitle: '使用',
    usageEmptySub: '記録がまだありません',
    usageSummarySub: (d, s) => '直近30日 $d 件 · $s 物質',
    adherenceTitle: 'アドヒアランス',
    adherenceEmptySub: '予定を追加して達成率を確認',
    adherenceSummarySub: (pct, st) => '直近14日 $pct% · $st日連続達成',
    inBodyTitle: '体内',
    inBodyEmptySub: '現在活性のある物質はありません',
    inBodySummarySub: (n, top) => '$n 件が活性中 · $top',
    modeledTolTitle: 'モデル推算耐性',
    modeledTolEmptyHeadline: '特筆すべき耐性は検出されていません',
    modeledTolEmptySub: '記録された履歴のみに基づく推算です。',
    modeledTolActiveSub: (n, pct) => '$n 件の耐性 · 最大 $pct%',
    receptorLoadTitle: '受容体負荷',
    receptorLoadSub: '各作用機序が時間とともに駆動される度合い',
    receptorLoadActiveSub: (n, top, pct) => '$n 系統が活性 · $top $pct%',
    patternsTitle: 'パターン',
    patternsSub: '時間帯リズムと気分の傾向',
    reportsTitle: 'レポート',
    reportsSub: '臨床向けサマリーを出力',
    adherenceOverallRate: '期間達成率',
    adherenceStreakDays: (d) => '$d日連続達成',
    adherenceCompletedVsScheduled: (done, total) => '$done / 予定 $total 回',
    adherencePerPlanHeader: '予定ごとの達成状況',
    adherenceHeatmapHeader: '直近14日ヒートマップ',
    adherenceNoPlansTitle: '服薬予定が未設定です',
    adherenceNoPlansDesc: '「予定」タブで週間スケジュールを作成すると、達成率と連続記録が自動集計されます。',
    inBodyPkHeader: '血中濃度推算（PK）',
    inBodyPdHeader: '活性薬効・標的占有率（PD）',
    inBodyClearanceEta: (eta) => '消失目安：$eta',
    inBodyRemainingTime: (dur) => '残り約 $dur',
    inBodyNothingActiveTitle: '現在体内に活性物質はありません',
    inBodyNothingActiveDesc: '記録済み用量の推算血中濃度と作用はベースラインに戻っています。',
    receptorLoadWindow24h: '24時間',
    receptorLoadWindow7d: '7日',
    receptorLoadWindow30d: '30日',
    receptorLoadChartTitle: '受容体/トランスポーター駆動推移 (0–100%)',
    receptorLoadCurrentLabel: '現在負荷',
    receptorLoadPeakLabel: '期間最大',
    receptorLoadAvgLabel: '平均',
    receptorLoadEmptyTitle: '対象期間に受容体負荷データがありません',
    receptorLoadEmptyDesc: 'PK/PD・占有率モデルを持つ物質を記録すると、系統別の負荷推移が表示されます。',
    patternsTimeOfDayHeader: '時間帯別分布',
    patternsWeekdayHeader: '曜日別分布',
    patternsIntervalsHeader: '主な投与間隔',
    patternsTimeBuckets: const ['0-6時', '6-12時', '12-18時', '18-24時'],
    patternsAvgInterval: (s) => '平均間隔 $s',
    patternsDoseCount: (n) => '$n 回',
    patternsEmptyTitle: 'パターン抽出に十分な記録がありません',
    patternsEmptyDesc: '服薬と気分の記録を続けると、時間帯リズムや投与間隔の傾向が表示されます。',
    reportRange7d: '7日',
    reportRange30d: '30日',
    reportRange90d: '90日',
    reportRangeAll: '全期間',
    reportSectionsHeader: '含める項目',
    reportIncludeUsage: '使用回数・用量サマリー',
    reportIncludeAdherence: '予定アドヒアランス',
    reportIncludeInBody: '体内活性と耐性',
    reportIncludeLabs: '血液検査と校正',
    reportIncludeFeelings: '気分記録サマリー',
    reportIncludeInventory: '薬の在庫状況',
    reportCopyBtn: 'レポートをコピー',
    reportExportBtn: 'Markdown 出力',
    reportCopiedToast: 'レポートをコピーしました',
    reportExportedToast: 'レポートを出力しました',
    reportPreviewHeader: 'プレビュー',
    toolsHubTitle: '薬理ツール',
    toolsHubSubtitle: 'オフライン PK 計算、薬理・受容体検索、等価換算、在庫管理。',
    inventoryShortcutDesc: (tot, low) =>
        tot == 0
            ? '残量・規格・期限管理と服薬時の自動引き落とし'
            : '$tot 件登録中${low > 0 ? ' · $low 件残量少' : ' · 在庫良好'}',
    toolInteractionsDesc: (count) => '併用チェックと $count 件の相互作用検索',
    toolPillboxTitle: '薬箱を識別',
    toolPillboxDesc: '商品名・別名・成分からオフライン検索',
    toolHalfLifeTitle: '半減期計算機',
    toolHalfLifeDesc: '時間経過に伴う残存レベルを推算',
    toolSteadyStateTitle: '定常状態',
    toolSteadyStateDesc: '反復投与の到達水準と所要時間',
    toolInjectionTitle: '注射後血中レベル',
    toolInjectionDesc: '注射用エステル製剤のホルモン推移を推算',
    toolPharmSearchTitle: '薬理検索',
    toolPharmSearchDesc: '物質ごとの薬物動態パラメータを閲覧',
    toolReceptorSearchTitle: '受容体検索',
    toolReceptorSearchDesc: '標的受容体・作用機序から物質を検索',
    toolDiazepamTitle: 'ジアゼパム換算',
    toolDiazepamDesc: '公表されたベンゾジアゼピン等価換算表',
    toolOpioidMmeTitle: 'オピオイド MME',
    toolOpioidMmeDesc: '公表された経口 MME 換算係数',
    toolSolutionTitle: '溶液計算',
    toolSolutionDesc: '溶液濃度・採取体積・希釈計算',
    toolDisclaimerBanner:
        '公開文献の母集団 PK・臨床参考係数に基づく推算です。学習・記録目的のみであり、処方や切替助言ではありません。',
    pillboxSearchHint: '商品名・一般名・別名・成分を入力...',
    pillboxOfflineNote: 'ローカル薬庫を完全オフラインで検索します。外部送信は行いません。',
    pillboxFormAll: 'すべて',
    pillboxFormOral: '経口/舌下',
    pillboxFormInjection: '注射',
    pillboxFormTopical: '外用/ゲル',
    pillboxQuickLogBtn: 'すぐ記録',
    pillboxDetailBtn: '詳細',
    hlPresetDrugLabel: '薬庫から半減期を入力（任意）',
    hlInitialDoseLabel: '初回用量 (mg)',
    hlHalfLifeLabel: '半減期 t½ (時間)',
    hlElapsedLabel: '経過時間 t (時間)',
    hlRemainingNow: '推算残存量',
    hlEliminationRate: '消失速度 ke',
    hlMilestonesHeader: '減衰マイルストーン',
    ssDoseLabel: '1回用量 D (mg)',
    ssIntervalLabel: '投与間隔 τ (時間)',
    ssHalfLifeLabel: '半減期 t½ (時間)',
    ssBioavailLabel: '生物学的利用率 F (%)',
    ssAccumulationFactor: '蓄積係数 R',
    ssPeakTroughRatio: 'ピーク/トラフ比',
    ssTimeTo90: '90% 定常',
    ssTimeTo97: '97% (5×t½)',
    ssPeakBodyAmount: '定常ピーク体内量',
    ssTroughBodyAmount: '定常トラフ体内量',
    ssAvgBodyAmount: '定常平均体内量',
    ssLoadingRef: '理論初回負荷量参考',
    injEsterLabel: '注射用エステル',
    injDoseLabel: '1回注射量 (mg)',
    injIntervalDaysLabel: '注射間隔 (日)',
    injWeightLabel: '体重 (kg)',
    injModeSingle: '単回注射',
    injModeSteady: '周期定常',
    injPeakLabel: 'ピーク Cmax',
    injTroughLabel: 'トラフ Cmin',
    injMeanLabel: '周期平均',
    injTmaxLabel: 'ピーク到達',
    pharmFilterRouteAll: '全経路',
    pharmFilterHlAll: '全半減期',
    pharmSortName: '名前順',
    pharmSortHlAsc: '半減期↑',
    pharmSortHlDesc: '半減期↓',
    pharmSortBioDesc: '利用率↓',
    receptorFilterAll: '全標的系統',
    bzdSourceLabel: 'ベンゾジアゼピン / Z薬',
    bzdDoseLabel: '用量 (mg)',
    bzdEquivalentResult: '経口ジアゼパム換算目安',
    bzdTableHeader: '公表等価換算参考表（Ashton 等）',
    bzdWarningText:
        '代謝差や不完全交差耐性があるため、換算表のみでの自己切替・急な中止は危険です。必ず医師に相談してください。',
    mmeDrugLabel: 'オピオイド製剤',
    mmeDailyDoseLabel: '1日総用量',
    mmeAddEntryBtn: '日次合計へ追加',
    mmeTotalDailyLabel: '1日合計経口 MME',
    mmeTierStandard: '標準評価範囲 (<50 MME/日)',
    mmeTierCaution: '慎重な再評価が必要 (50–89 MME/日)',
    mmeTierHigh: '過量・呼吸抑制リスク高 (≥90 MME/日)',
    mmeWarningText:
        'CDC 2022 経口 MME 参考係数を使用。リスク把握専用であり、オピオイドローテーション計算には直接使用しないでください。',
    mmeTableHeader: '公表経口 MME 換算係数表',
    solModeConc: '濃度計算',
    solModeDose: '用量→体積',
    solModeDilute: '希釈計算',
    solMassMgLabel: '溶質質量 (mg)',
    solVolumeMlLabel: '溶媒液量 (mL)',
    solConcLabel: '溶液濃度 (mg/mL)',
    solTargetDoseLabel: '目標用量 (mg)',
    solStockConcLabel: '原液濃度 C1 (mg/mL)',
    solTargetConcLabel: '目標濃度 C2 (mg/mL)',
    solFinalVolLabel: '最終液量 V2 (mL)',
    solResultConc: '調製濃度',
    solResultVol: '必要液量',
    solResultUnits100: 'U-100 目盛',
    solResultTotalDoses: 'ボトル総回数',
    solResultStockVol: '原液採取量 V1',
    solResultDiluentVol: '希釈液追加量',
    solSafetyNote: 'mg と mcg (0.001 mg) の桁を必ず再確認し、調製容器へ明記してください。',
  ),
};

InsightsToolsMessages getInsightsToolsMessages(VlLocale locale) =>
    kInsightsToolsMessages[locale] ?? kInsightsToolsMessages[VlLocale.zhCN]!;
