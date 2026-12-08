import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/domain/feeling_advice_engine.dart';
import '../../features/feelings/domain/feeling_correlator.dart';

class FeelingsMessages {
  const FeelingsMessages({
    required this.localeCode,
    required this.dockModeDose,
    required this.dockModeFeeling,
    required this.sectionTitle,
    required this.quickLogTitle,
    required this.expandFullTooltip,
    required this.collapseHalfTooltip,
    required this.quadTopRight,
    required this.quadBottomRight,
    required this.quadTopLeft,
    required this.quadBottomLeft,
    required this.canvasEmptyHint,
    required this.valenceLabel,
    required this.arousalLabel,
    required this.spreadLabel,
    required this.undoBtn,
    required this.clearBtn,
    required this.fineTuneHeading,
    required this.tagsHeading,
    required this.noteLabel,
    required this.notePlaceholder,
    required this.timeLabel,
    required this.saveBtn,
    required this.updateBtn,
    required this.deleteBtn,
    required this.savedToast,
    required this.updatedToast,
    required this.deletedToast,
    required this.emptyCanvasToast,
    required this.insightsSectionTitle,
    required this.trajectoryTitle,
    required this.trajectorySubtitle,
    required this.trajectoryEmptyHint,
    required this.phaseStatsTitle,
    required this.phaseStatsEmptyHint,
    required this.adviceTitle,
    required this.adviceEmptyHint,
    required this.recentLogsTitle,
    required this.recentLogsEmptyHint,
    required this.copyPromptBtn,
    required this.promptCopiedToast,
    required this.activeContextPrefix,
    required this.noActiveSubstanceLabel,
    required this.liveSyncedBadge,
    required this.frozenSnapshotBadge,
    required this.chartMarkerTooltipTitle,
    required this.showChartMarkersLabel,
    required this.baselineLabel,
    required this.onsetLabel,
    required this.peakLabel,
    required this.comedownLabel,
    required this.steadyStateLabel,
    required this.zoneLabels,
    required this.tags,
    required this.promptHeader,
    required this.promptNoRecentData,
    required this.promptSummaryHeading,
    required this.promptMetricLegend,
    required this.promptEntryCount,
    required this.promptTopTagsPrefix,
    required this.promptTimelineHeading,
    required this.promptTableHeader,
    required this.promptNoActiveDrugs,
    required this.promptDdiHeading,
    required this.promptDdiFallbackSummary,
    required this.promptPhaseShiftsHeading,
    required this.promptResidentNoBaselineNote,
    required this.promptQuestionHeading,
    required this.promptInstructions,
    required this.ddiSeverityLabels,
    required this.doseTierLabels,
    required this.adviceCopy,
    required this.sampleCountBadge,
    required this.deltaVsBaseline,
    required this.fullCanvasTitle,
    required this.noteEditorTitle,
    required this.addNoteBtnPlaceholder,
    required this.doneBtn,
    required this.ddiNavLabel,
    required this.expandMoreAdvice,
    required this.collapseAdvice,
    required this.moreTagsBtn,
    required this.groupCountBadge,
    required this.nowShortLabel,
    required this.inspectFeelingTitle,
    required this.inspectFeelingTooltip,
    required this.confirmDeleteBtn,
    required this.emptyNoteHint,
    required this.trajectoryModeDay,
    required this.trajectoryModeWeek,
    required this.trajectoryModeDose,
    required this.trajectoryDaySubtitle,
    required this.trajectoryDayEmptyHint,
    required this.trajectoryDayEntriesCount,
    required this.moodInsightsAvgTitle,
    required this.moodInsightsAvgEmpty,
    required this.moodInsightsStabilityTitle,
    required this.moodInsightsStabilityEmpty,
    required this.moodInsightsDominantSub,
    required this.promptMoodTableHeader,
    required this.promptMoodInstructions,
    required this.tagGroupSomatic,
    required this.tagGroupContext,
    required this.tagGroupCustom,
    required this.addCustomTagBtn,
    required this.addCustomTagDialogTitle,
    required this.addCustomTagPlaceholder,
    required this.addCustomTagConfirmBtn,
    required this.moodTriggersTitle,
    required this.moodTriggersSub,
    required this.moodTriggersEmptyTitle,
    required this.moodTriggersEmptyDesc,
    required this.moodTriggersQuadrantHeader,
    required this.moodTriggersCircadianHeader,
    required this.moodTriggersTimeBuckets,
    required this.moodTriggersTagsHeader,
    required this.moodTriggersTagsEmptyHint,
    required this.moodTriggersAnchorBadge,
    required this.moodTriggersTriggerBadge,
    required this.moodTriggersMeanValenceLabel,
    required this.moodTriggersMeanArousalLabel,
    required this.moodTriggersMeanSpreadLabel,
    required this.moodReportTitle,
  });

  final String localeCode;
  final String dockModeDose;
  final String dockModeFeeling;
  final String sectionTitle;
  final String quickLogTitle;
  final String expandFullTooltip;
  final String collapseHalfTooltip;
  final String quadTopRight;
  final String quadBottomRight;
  final String quadTopLeft;
  final String quadBottomLeft;
  final String canvasEmptyHint;
  final String valenceLabel;
  final String arousalLabel;
  final String spreadLabel;
  final String undoBtn;
  final String clearBtn;
  final String fineTuneHeading;
  final String tagsHeading;
  final String noteLabel;
  final String notePlaceholder;
  final String timeLabel;
  final String saveBtn;
  final String updateBtn;
  final String deleteBtn;
  final String savedToast;
  final String updatedToast;
  final String deletedToast;
  final String emptyCanvasToast;
  final String insightsSectionTitle;
  final String trajectoryTitle;
  final String trajectorySubtitle;
  final String trajectoryEmptyHint;
  final String phaseStatsTitle;
  final String phaseStatsEmptyHint;
  final String adviceTitle;
  final String adviceEmptyHint;
  final String recentLogsTitle;
  final String recentLogsEmptyHint;
  final String copyPromptBtn;
  final String promptCopiedToast;
  final String activeContextPrefix;
  final String noActiveSubstanceLabel;
  final String liveSyncedBadge;
  final String frozenSnapshotBadge;
  final String chartMarkerTooltipTitle;
  final String showChartMarkersLabel;
  final String baselineLabel;
  final String onsetLabel;
  final String peakLabel;
  final String comedownLabel;
  final String steadyStateLabel;
  final Map<VlQuadrantZone, String> zoneLabels;
  final Map<String, String> tags;
  final String Function(int days) promptHeader;
  final String promptNoRecentData;
  final String promptSummaryHeading;
  final String promptMetricLegend;
  final String Function(int count) promptEntryCount;
  final String promptTopTagsPrefix;
  final String promptTimelineHeading;
  final String promptTableHeader;
  final String promptNoActiveDrugs;
  final String promptDdiHeading;
  final String promptDdiFallbackSummary;
  final String promptPhaseShiftsHeading;
  final String promptResidentNoBaselineNote;
  final String promptQuestionHeading;
  final String promptInstructions;
  final Map<DdiSeverity, String> ddiSeverityLabels;
  final Map<DoseSeverityTier, String> doseTierLabels;
  final ({String title, String body}) Function(FeelingAdviceItem item)
  adviceCopy;
  final String Function(int count) sampleCountBadge;
  final String Function(String deltaV, String deltaA) deltaVsBaseline;
  final String fullCanvasTitle;
  final String noteEditorTitle;
  final String addNoteBtnPlaceholder;
  final String doneBtn;
  final String ddiNavLabel;
  final String Function(int remaining) expandMoreAdvice;
  final String collapseAdvice;
  final String moreTagsBtn;
  final String Function(int count) groupCountBadge;
  final String nowShortLabel;
  final String inspectFeelingTitle;
  final String inspectFeelingTooltip;
  final String confirmDeleteBtn;
  final String emptyNoteHint;
  final String trajectoryModeDay;
  final String trajectoryModeWeek;
  final String trajectoryModeDose;
  final String trajectoryDaySubtitle;
  final String trajectoryDayEmptyHint;
  final String Function(int count) trajectoryDayEntriesCount;
  final String moodInsightsAvgTitle;
  final String moodInsightsAvgEmpty;
  final String moodInsightsStabilityTitle;
  final String moodInsightsStabilityEmpty;
  final String Function(String zoneLabel, int zonePct, int spreadPct)
  moodInsightsDominantSub;
  final String promptMoodTableHeader;
  final String promptMoodInstructions;
  final String tagGroupSomatic;
  final String tagGroupContext;
  final String tagGroupCustom;
  final String addCustomTagBtn;
  final String addCustomTagDialogTitle;
  final String addCustomTagPlaceholder;
  final String addCustomTagConfirmBtn;
  final String moodTriggersTitle;
  final String moodTriggersSub;
  final String moodTriggersEmptyTitle;
  final String moodTriggersEmptyDesc;
  final String moodTriggersQuadrantHeader;
  final String moodTriggersCircadianHeader;
  final List<String> moodTriggersTimeBuckets;
  final String moodTriggersTagsHeader;
  final String moodTriggersTagsEmptyHint;
  final String moodTriggersAnchorBadge;
  final String moodTriggersTriggerBadge;
  final String moodTriggersMeanValenceLabel;
  final String moodTriggersMeanArousalLabel;
  final String moodTriggersMeanSpreadLabel;
  final String moodReportTitle;

  String tagLabel(String id) => tags[id] ?? id;

  String zoneLabel(VlQuadrantZone zone) => zoneLabels[zone] ?? zone.name;

  String phaseLabel(FeelingPhaseKind phase) => switch (phase) {
    FeelingPhaseKind.baseline => baselineLabel,
    FeelingPhaseKind.onset => onsetLabel,
    FeelingPhaseKind.peak => peakLabel,
    FeelingPhaseKind.comedown => comedownLabel,
    FeelingPhaseKind.steadyState => steadyStateLabel,
  };

  String ddiSeverityLabel(DdiSeverity severity) =>
      ddiSeverityLabels[severity] ?? severity.name;

  String doseTierLabel(DoseSeverityTier tier) =>
      doseTierLabels[tier] ?? tier.name;
}

({String title, String body}) _adviceZhCn(FeelingAdviceItem item) {
  final sub = item.subjectName ?? '当前物质';
  final pct = item.metricPercent ?? 0;
  final n = item.sampleCount ?? 0;
  return switch (item.ruleId) {
    FeelingAdviceRuleId.highRiskDdiActiveDistress => (
      title: '高风险相互作用期间出现不适',
      body: '当前时间窗存在高风险药物相互作用，且主观感受偏向负效价或高唤醒。请停止追加剂量，密切观察心率、呼吸与意识状态；若症状加重请及时联系医疗协助。',
    ),
    FeelingAdviceRuleId.overdoseLoadAlert => (
      title: '24 小时累计剂量偏高（$sub）',
      body: '$sub 近 24 小时累计暴露已达到警示区间。建议优先休息、补水并避免叠加其他影响中枢神经的物质。',
    ),
    FeelingAdviceRuleId.stimulantOverstimulation => (
      title: '疑似兴奋剂过度刺激（$sub）',
      body:
          '$sub 正处于上升或峰值期，同时伴随高唤醒与焦躁/躯体激活。可尝试减少感官刺激、补充水分与电解质、进行慢速呼气放松，并记录此次剂量供后续减量参考。',
    ),
    FeelingAdviceRuleId.stimulantComedownCrash => (
      title: '兴奋剂回落期情绪低谷（$sub）',
      body: '$sub 进入回落阶段，常见短暂的情绪落差、易怒或疲惫。这属于药代消退期的生理过渡，请避免立刻“补药拉回”，优先进食、补水与休息。',
    ),
    FeelingAdviceRuleId.depressantSedationHeavy => (
      title: '镇静负荷较强（$sub）',
      body: '$sub 处于起效或峰值期，且唤醒度显著偏低。请避免驾驶或操作危险设备，切勿叠加酒精、阿片类或其他镇静药物。',
    ),
    FeelingAdviceRuleId.depressantReboundAnxiety => (
      title: '镇静消退期反跳焦虑（$sub）',
      body: '$sub 处于回落窗口并伴随紧绷或失眠，可能与短期反跳兴奋有关。可先尝试非药物舒缓并持续记录发生频率，必要时与医生讨论给药间隔。',
    ),
    FeelingAdviceRuleId.multiSubstanceHighSpread => (
      title: '多物质叠加导致感受信号混杂（$n 种活性物质）',
      body:
          '本次记录的离散度达到 $pct%，且当前有 $n 种不同通路物质同时活跃，容易产生交织或冲突的主观感受，复盘时可留意各物质错峰规律。',
    ),
    FeelingAdviceRuleId.highSpreadReflection => (
      title: '情绪信号混杂度较高（$pct%）',
      body: '你在四象限中覆盖了较宽的区域，说明当下同时存在矛盾或交织的感受。可以在全屏备注里写下触发事件，帮助后续识别情绪来源。',
    ),
    FeelingAdviceRuleId.dissociationActiveWarning => (
      title: '解离感着陆提示${item.subjectName != null ? '（$sub）' : ''}',
      body: '检测到解离/抽离标签。建议转移至安静安全环境，用 5-4-3-2-1 感官着陆法或触摸温水/固体物件帮助身体回到当下。',
    ),
    FeelingAdviceRuleId.ssriEarlyOnsetAdjustment => (
      title: '稳态治疗早期适应阶段（$sub · 起效进度约 $pct%）',
      body: '$sub 尚处于稳态适应初期，前期焦虑或情绪波动较常见。请按处方规律服药并持续追踪趋势，不要自行突然停药。',
    ),
    FeelingAdviceRuleId.maintenanceTherapeuticBelow => (
      title: '稳态暴露低于目标窗（$sub）',
      body: '当前时刻 $sub 估算处于治疗窗偏低区间，且主观效价偏负。可核对近期是否漏服或延后服药，并在复诊时结合趋势供医生评估。',
    ),
    FeelingAdviceRuleId.maintenanceAboveCaution => (
      title: '药物暴露高于警戒参考线（$sub）',
      body: '$sub 当前估算暴露强度高于警戒参考线，请留意不良反应信号，避免自行追加剂量，并优先咨询临床医师。',
    ),
    FeelingAdviceRuleId.hrtEstrogenTroughFatigue => (
      title: '雌激素谷值期疲惫关联（$sub）',
      body:
          '当前 $sub 估算浓度处于较低谷值区间，且出现低唤醒/低落。谷值波动常引起情绪低沉与乏力，可观察下次给药前是否反复出现并考虑在复诊时讨论给药周期。',
    ),
    FeelingAdviceRuleId.hrtEstrogenPeakIrritability => (
      title: '雌激素峰值期情绪敏感（$sub）',
      body: '当前 $sub 估算处于较高峰值水平并伴随易怒或高唤醒。记录此类峰值窗口有助于评估更平稳的给药间隔或剂型。',
    ),
    FeelingAdviceRuleId.highToleranceAttenuation => (
      title: '受体耐受衰减提示（$sub · 耐受约 $pct%）',
      body:
          '$sub 估算受体耐受度已升至约 $pct%，主观愉悦或起效感受可能被钝化。此时追加剂量收益递减且风险上升，建议评估休药/降频恢复期。',
    ),
    FeelingAdviceRuleId.palpitationsAutonomicCheck => (
      title: '心悸与高唤醒自主神经提示',
      body: '当前同时记录了心悸与较高唤醒度。建议静坐、深慢呼气、补充温水并避免咖啡因或尼古丁叠加；若伴随胸痛、晕厥或呼吸困难请立即就医。',
    ),
    FeelingAdviceRuleId.insomniaLateStimulant => (
      title: '失眠与兴奋性物质残留（$sub）',
      body: '记录了失眠且 $sub 仍有活性残留。可查看主图半衰期衰减曲线，后续尽量将末次给药时间提前。',
    ),
    FeelingAdviceRuleId.nauseaGiComfort => (
      title: '胃肠不适照护提示',
      body: '记录了恶心/反胃。建议少量多次饮用温水或淡盐水，保持半卧位休息，避免空腹叠加刺激性药物。',
    ),
    FeelingAdviceRuleId.headacheHydrationCheck => (
      title: '头痛与补水/电解质检查',
      body: '记录了头痛症状。回落期或兴奋剂/酒精暴露常伴随轻度脱水与血管波动，建议补充水分与电解质并减少强光屏幕刺激。',
    ),
    FeelingAdviceRuleId.brainFogRecovery => (
      title: '脑雾与低唤醒恢复提示',
      body: '当前处于脑雾与低能量状态。建议暂时降低高认知负荷任务，短暂闭目休息或轻度活动，待药代曲线趋稳后再处理复杂事务。',
    ),
    FeelingAdviceRuleId.statComedownPattern => (
      title: '个人统计规律：$sub 回落期效价明显下滑',
      body:
          '基于最近 $n 次记录，$sub 进入回落期后你的平均效价较基线下降约 $pct%。提前在回落窗口安排休息、进食与低压力环境可有效缓冲落差。',
    ),
    FeelingAdviceRuleId.statArousalBoostPattern => (
      title: '个人统计规律：$sub 上升/峰值期显著拉升唤醒度',
      body: '基于最近 $n 次记录，$sub 在上升/峰值期平均使你的唤醒度提升约 $pct%。若伴随紧绷或失眠，可关注剂量与服药时段。',
    ),
    FeelingAdviceRuleId.statCalmAnchorPattern => (
      title: '个人统计规律：$sub 稳态期表现平稳',
      body: '基于最近 $n 次记录，$sub 处于稳态期间你的效价保持正向且情绪离散度较低，说明当前节奏较为适配。',
    ),
    FeelingAdviceRuleId.calmPositiveBaseline => (
      title: '情绪平稳且正向（理想参考基线）',
      body: '当前效价积极、唤醒度温和且离散度低。这类稳定记录非常宝贵，可作为你日后对比用药波动的个人“舒适基线”。',
    ),
    FeelingAdviceRuleId.energizedPositiveFlow => (
      title: '积极高能量状态',
      body: '当前处于正向高唤醒区间且未触发高风险药代警戒。可趁状态良好完成重要任务，同时注意按时补水与晚间节律。',
    ),
    FeelingAdviceRuleId.lowMoodUnmedicatedCare => (
      title: '无活性药物下的低落疲惫',
      body: '当前无明显活性药物暴露，但情绪偏向低落疲惫。请优先关注睡眠、进食与压力负荷，对自己多一点耐心，必要时向信任的人或专业支持求助。',
    ),
    FeelingAdviceRuleId.moodSustainedLowStreak => (
      title: '近 3 天持续偏低落（共 $n 条 · 平均 -$pct%）',
      body: '近 72 小时跨多日的情绪效价持续处于负向区间。建议降低非必要日程负荷，优先照顾睡眠与饮食，并和信任的人聊聊或考虑寻求支持。',
    ),
    FeelingAdviceRuleId.moodLateNightAnxietyRhythm => (
      title: '深夜焦躁/失眠节律（近 14 天 $n 次）',
      body: '你在 22:00–04:00 时段多次记录到紧绷、高唤醒或失眠。睡前 1 小时减少蓝光与信息输入、留出固定缓冲仪式通常有助于平稳入睡。',
    ),
    FeelingAdviceRuleId.moodIntradaySwingHigh => (
      title: '今日情绪起伏幅度较大（$n 条 · 跨度约 $pct%）',
      body: '同一自然日内你的效价或唤醒度跨越了较大区间。回看今天不同时间点附带的标签与备注，能帮你找出引发落差的关键情境。',
    ),
    FeelingAdviceRuleId.moodTriggerLowCorrelation => (
      title: '情境线索：「${kFeelingsZhCn.tagLabel(sub)}」常伴随效价走低',
      body: '在附带「${kFeelingsZhCn.tagLabel(sub)}」的 $n 次记录中，你的平均情绪效价偏低约 $pct%。提前为这类场景准备休息缓冲或拆解压力往往更有效。',
    ),
    FeelingAdviceRuleId.moodPositiveAnchorTag => (
      title: '正向锚点：「${kFeelingsZhCn.tagLabel(sub)}」常伴随良好状态',
      body: '在附带「${kFeelingsZhCn.tagLabel(sub)}」的 $n 次记录中，你的平均正向效价达 +$pct%。情绪紧绷或低落时，可以优先把它当作温和的日常支点。',
    ),
  };
}

({String title, String body}) _adviceZhTw(FeelingAdviceItem item) {
  final sub = item.subjectName ?? '目前物質';
  final pct = item.metricPercent ?? 0;
  final n = item.sampleCount ?? 0;
  return switch (item.ruleId) {
    FeelingAdviceRuleId.highRiskDdiActiveDistress => (
      title: '高風險交互作用期間出現不適',
      body: '目前時間窗存在高風險藥物交互作用，且主觀感受偏向負效價或高喚醒。請停止追加劑量，密切觀察心率、呼吸與意識狀態；若症狀加重請及時聯繫醫療協助。',
    ),
    FeelingAdviceRuleId.overdoseLoadAlert => (
      title: '24 小時累計劑量偏高（$sub）',
      body: '$sub 近 24 小時累計暴露已達警示區間。建議優先休息、補水並避免疊加其他影響中樞神經的物質。',
    ),
    FeelingAdviceRuleId.stimulantOverstimulation => (
      title: '疑似興奮劑過度刺激（$sub）',
      body:
          '$sub 正處於上升或峰值期，同時伴隨高喚醒與焦躁／軀體激活。可嘗試減少感官刺激、補充水分與電解質、放慢呼氣，並記錄此次劑量供後續減量參考。',
    ),
    FeelingAdviceRuleId.stimulantComedownCrash => (
      title: '興奮劑回落期情緒低谷（$sub）',
      body: '$sub 進入回落階段，常見短暫的情緒落差、易怒或疲憊。這屬於藥代消退期的生理過渡，請避免立刻補藥拉回，優先進食、補水與休息。',
    ),
    FeelingAdviceRuleId.depressantSedationHeavy => (
      title: '鎮靜負荷較強（$sub）',
      body: '$sub 處於起效或峰值期，且喚醒度顯著偏低。請避免駕駛或操作危險設備，切勿疊加酒精、鴉片類或其他鎮靜藥物。',
    ),
    FeelingAdviceRuleId.depressantReboundAnxiety => (
      title: '鎮靜消退期反跳焦慮（$sub）',
      body: '$sub 處於回落視窗並伴隨緊繃或失眠，可能與短期反跳興奮有關。可先嘗試非藥物舒緩並持續記錄，必要時與醫師討論給藥間隔。',
    ),
    FeelingAdviceRuleId.multiSubstanceHighSpread => (
      title: '多物質疊加導致感受訊號混雜（$n 種活性物質）',
      body: '本次記錄離散度達 $pct%，且目前有 $n 種不同路徑物質同時活躍，容易產生交織或衝突的主觀感受，回顧時可留意錯峰規律。',
    ),
    FeelingAdviceRuleId.highSpreadReflection => (
      title: '情緒訊號混雜度較高（$pct%）',
      body: '你在四象限中覆蓋了較寬的區域，代表當下同時存在交織或矛盾的感受。可在全螢幕備註寫下觸發事件以利後續復盤。',
    ),
    FeelingAdviceRuleId.dissociationActiveWarning => (
      title: '解離感著陸提示${item.subjectName != null ? '（$sub）' : ''}',
      body: '偵測到解離／抽離標籤。建議移至安靜安全環境，以 5-4-3-2-1 感官著陸法或觸摸溫水／實體物件協助回到當下。',
    ),
    FeelingAdviceRuleId.ssriEarlyOnsetAdjustment => (
      title: '穩態治療早期適應階段（$sub · 起效約 $pct%）',
      body: '$sub 尚處於穩態適應初期，前期焦慮或波動較常見。請按醫囑規律服藥並持續追蹤趨勢，切勿自行突然停藥。',
    ),
    FeelingAdviceRuleId.maintenanceTherapeuticBelow => (
      title: '穩態暴露低於目標窗（$sub）',
      body: '目前時刻 $sub 估算低於治療窗且主觀效價偏負。可核對近期是否漏服或延後服藥，並於回診時供醫師評估。',
    ),
    FeelingAdviceRuleId.maintenanceAboveCaution => (
      title: '藥物暴露高於警戒參考線（$sub）',
      body: '$sub 目前估算暴露強度高於警戒參考線，請留意不良反應訊號，避免自行追加劑量，並優先諮詢臨床醫師。',
    ),
    FeelingAdviceRuleId.hrtEstrogenTroughFatigue => (
      title: '雌激素谷值期疲憊關聯（$sub）',
      body: '目前 $sub 估算處於較低谷值區間並伴隨低落或乏力。可觀察下次給藥前是否反覆出現，並於回診時討論給藥週期。',
    ),
    FeelingAdviceRuleId.hrtEstrogenPeakIrritability => (
      title: '雌激素峰值期情緒敏感（$sub）',
      body: '目前 $sub 估算處於較高峰值水準並伴隨易怒或高喚醒，記錄峰值視窗有助評估更平穩的給藥間隔。',
    ),
    FeelingAdviceRuleId.highToleranceAttenuation => (
      title: '受體耐受衰減提示（$sub · 耐受約 $pct%）',
      body: '$sub 估算耐受度已升至約 $pct%，主觀感受可能被鈍化。此時追加劑量效益遞減且風險上升，建議評估恢復間隔。',
    ),
    FeelingAdviceRuleId.palpitationsAutonomicCheck => (
      title: '心悸與高喚醒自主神經提示',
      body: '目前同時記錄心悸與較高喚醒度。建議靜坐慢呼氣、補充溫水並避免咖啡因或尼古丁疊加；若伴隨胸痛、暈厥或呼吸困難請立即就醫。',
    ),
    FeelingAdviceRuleId.insomniaLateStimulant => (
      title: '失眠與興奮性物質殘留（$sub）',
      body: '記錄了失眠且 $sub 仍有活性殘留，可對照主圖半衰期曲線，後續將末次給藥時間提前。',
    ),
    FeelingAdviceRuleId.nauseaGiComfort => (
      title: '胃腸不適照護提示',
      body: '記錄了噁心／反胃。建議少量多次飲用溫水或電解質水並保持休息，避免空腹疊加刺激性藥物。',
    ),
    FeelingAdviceRuleId.headacheHydrationCheck => (
      title: '頭痛與補水／電解質檢查',
      body: '記錄了頭痛。回落期或興奮劑／酒精暴露常伴隨輕度脫水，建議補水補充電解質並降低強光刺激。',
    ),
    FeelingAdviceRuleId.brainFogRecovery => (
      title: '腦霧與低喚醒恢復提示',
      body: '目前處於腦霧與低能量狀態，建議先降低高認知負荷工作並短暫休息，待曲線趨穩再處理複雜任務。',
    ),
    FeelingAdviceRuleId.statComedownPattern => (
      title: '個人統計規律：$sub 回落期效價明顯下滑',
      body: '基於最近 $n 次記錄，$sub 進入回落期後你的平均效價較基線下降約 $pct%。提前安排低壓環境與進食休息有助緩衝。',
    ),
    FeelingAdviceRuleId.statArousalBoostPattern => (
      title: '個人統計規律：$sub 上升／峰值期顯著拉升喚醒度',
      body: '基於最近 $n 次記錄，$sub 在上升／峰值期平均使喚醒度提升約 $pct%。若伴隨緊繃或失眠可調整劑量或時段。',
    ),
    FeelingAdviceRuleId.statCalmAnchorPattern => (
      title: '個人統計規律：$sub 穩態期表現平穩',
      body: '基於最近 $n 次記錄，$sub 穩態期間效價正向且離散度偏低，顯示目前節奏相對適配。',
    ),
    FeelingAdviceRuleId.calmPositiveBaseline => (
      title: '情緒平穩且正向（參考基線）',
      body: '目前效價積極、喚醒度溫和且離散度低，適合留作日後對比用藥波動的個人舒適基線。',
    ),
    FeelingAdviceRuleId.energizedPositiveFlow => (
      title: '積極高能量狀態',
      body: '目前處於正向高喚醒區間且未觸發高風險警戒，可善用專注狀態並記得定時補水與維持晚間節律。',
    ),
    FeelingAdviceRuleId.lowMoodUnmedicatedCare => (
      title: '無活性藥物下的低落疲憊',
      body: '目前無明顯活性藥物暴露但感受偏低落。請留意睡眠、飲食與壓力負荷，必要時向信任的人或專業支援求助。',
    ),
    FeelingAdviceRuleId.moodSustainedLowStreak => (
      title: '近 3 天持續偏低落（共 $n 條 · 平均 -$pct%）',
      body: '近 72 小時跨多日的情緒效價持續處於負向區間。建議放慢非必要安排，優先照顧睡眠與飲食，並向信任的人聊聊或尋求支持。',
    ),
    FeelingAdviceRuleId.moodLateNightAnxietyRhythm => (
      title: '深夜焦躁／失眠節律（近 14 天 $n 次）',
      body: '你在 22:00–04:00 時段多次記錄到緊繃、高喚醒或失眠。睡前 1 小時降低藍光與資訊負荷、建立固定放鬆流程常有幫助。',
    ),
    FeelingAdviceRuleId.moodIntradaySwingHigh => (
      title: '今日情緒起伏幅度較大（$n 條 · 跨度約 $pct%）',
      body: '同一自然日內你的效價或喚醒度跨越了較大區間。回顧今日不同時間點的標籤與備註，能幫助辨識觸發波動的關鍵情境。',
    ),
    FeelingAdviceRuleId.moodTriggerLowCorrelation => (
      title: '情境線索：「${kFeelingsZhTw.tagLabel(sub)}」常伴隨效價走低',
      body: '在附帶「${kFeelingsZhTw.tagLabel(sub)}」的 $n 次記錄中，你的平均情緒效價偏低約 $pct%。為這類情境預留緩衝與休息空間通常更有幫助。',
    ),
    FeelingAdviceRuleId.moodPositiveAnchorTag => (
      title: '正向錨點：「${kFeelingsZhTw.tagLabel(sub)}」常伴隨良好狀態',
      body: '在附帶「${kFeelingsZhTw.tagLabel(sub)}」的 $n 次記錄中，你的平均正向效價達 +$pct%。感到低落或緊繃時，可優先把它作為溫和的日常支點。',
    ),
  };
}

({String title, String body}) _adviceEn(FeelingAdviceItem item) {
  final sub = item.subjectName ?? 'Active substance';
  final pct = item.metricPercent ?? 0;
  final n = item.sampleCount ?? 0;
  return switch (item.ruleId) {
    FeelingAdviceRuleId.highRiskDdiActiveDistress => (
      title: 'Distress during high-risk interaction',
      body: 'A high-risk drug interaction is active while valence is negative or arousal is elevated. Avoid redosing, monitor heart rate, breathing, and alertness, and seek medical care if symptoms worsen.',
    ),
    FeelingAdviceRuleId.overdoseLoadAlert => (
      title: 'High 24h cumulative exposure ($sub)',
      body:
          'Cumulative 24-hour intake for $sub has entered the danger tier. Prioritize rest, hydration, and avoid stacking additional CNS-active substances.',
    ),
    FeelingAdviceRuleId.stimulantOverstimulation => (
      title: 'Possible stimulant overstimulation ($sub)',
      body:
          '$sub is in its rising or peak phase alongside high arousal or somatic tension. Reduce sensory load, hydrate with electrolytes, try slow exhalation breathing, and note this dose for future titration.',
    ),
    FeelingAdviceRuleId.stimulantComedownCrash => (
      title: 'Stimulant comedown dip ($sub)',
      body:
          '$sub is in its offset phase where transient low mood, fatigue, or irritability are common. Avoid chasing the dip with immediate redosing; prioritize food, hydration, and rest.',
    ),
    FeelingAdviceRuleId.depressantSedationHeavy => (
      title: 'Strong sedative load ($sub)',
      body:
          '$sub is active at peak/onset with low arousal. Avoid driving or hazardous tasks and never combine with alcohol, opioids, or additional depressants.',
    ),
    FeelingAdviceRuleId.depressantReboundAnxiety => (
      title: 'Offset rebound anxiety ($sub)',
      body:
          '$sub is wearing off alongside tension or insomnia, which can reflect rebound excitability. Try grounding techniques, track recurrence, and review dosing intervals with a clinician if prescribed.',
    ),
    FeelingAdviceRuleId.multiSubstanceHighSpread => (
      title: 'Mixed affect across $n overlapping substances',
      body:
          'Emotional spread is $pct% while $n substances across different pathways are simultaneously active, which can produce overlapping or conflicting subjective signals; review timing overlap when reflecting.',
    ),
    FeelingAdviceRuleId.highSpreadReflection => (
      title: 'High emotional spread ($pct%)',
      body: 'Your marks span a wide area of the circumplex, indicating mixed or conflicting feelings at once. Expanding to full screen to jot a brief context note can clarify what is pulling in opposite directions.',
    ),
    FeelingAdviceRuleId.dissociationActiveWarning => (
      title:
          'Grounding reminder for dissociation${item.subjectName != null ? ' ($sub)' : ''}',
      body: 'Dissociation was tagged. Move to a calm, safe space and try 5-4-3-2-1 sensory grounding or holding warm water / a textured object to reconnect with the present.',
    ),
    FeelingAdviceRuleId.ssriEarlyOnsetAdjustment => (
      title: 'Early steady-state adjustment ($sub · ~$pct% onset)',
      body:
          '$sub is still building toward steady clinical effect, when transient anxiety or mood shifts are common. Continue consistent prescribed dosing rather than stopping abruptly.',
    ),
    FeelingAdviceRuleId.maintenanceTherapeuticBelow => (
      title: 'Below target steady-state window ($sub)',
      body:
          'Estimated exposure for $sub is currently below the reference therapeutic window while valence is low. Check for missed/delayed doses and share trends with your prescriber.',
    ),
    FeelingAdviceRuleId.maintenanceAboveCaution => (
      title: 'Exposure above caution threshold ($sub)',
      body:
          'Estimated $sub exposure exceeds the caution reference band. Watch closely for side effects, avoid additional doses, and consult a clinician.',
    ),
    FeelingAdviceRuleId.hrtEstrogenTroughFatigue => (
      title: 'Estrogen trough & low energy correlation ($sub)',
      body:
          'Estimated $sub is near a low trough (<80 pg/mL) alongside low mood or fatigue. Tracking whether this recurs right before your next dose helps evaluate dosing intervals with your clinician.',
    ),
    FeelingAdviceRuleId.hrtEstrogenPeakIrritability => (
      title: 'High estrogen peak sensitivity ($sub)',
      body:
          'Estimated $sub is near a high peak (>450 pg/mL) alongside elevated arousal or irritability. Logging peak windows helps assess smoother dosing schedules.',
    ),
    FeelingAdviceRuleId.highToleranceAttenuation => (
      title: 'Receptor tolerance attenuation ($sub · ~$pct%)',
      body:
          'Estimated tolerance for $sub is around $pct%, which can blunt desired effects while raising side-effect risk on redosing. Consider allowing a recovery window.',
    ),
    FeelingAdviceRuleId.palpitationsAutonomicCheck => (
      title: 'Palpitations with elevated arousal',
      body: 'Sit comfortably, slow your exhale, hydrate, and skip caffeine or nicotine. Seek urgent medical evaluation immediately if chest pain, fainting, or shortness of breath occur.',
    ),
    FeelingAdviceRuleId.insomniaLateStimulant => (
      title: 'Insomnia with active stimulant tail ($sub)',
      body:
          'Insomnia was tagged while $sub still has residual activity. Check the main PK decay curve to shift future doses earlier in the day.',
    ),
    FeelingAdviceRuleId.nauseaGiComfort => (
      title: 'GI comfort check-in',
      body: 'Nausea was logged. Take small sips of water or oral rehydration fluid, rest upright/reclined, and avoid stacking irritating oral doses on an empty stomach.',
    ),
    FeelingAdviceRuleId.headacheHydrationCheck => (
      title: 'Headache & hydration check',
      body: 'Headaches frequently accompany comedowns or mild dehydration. Drink water with electrolytes and reduce harsh screen glare.',
    ),
    FeelingAdviceRuleId.brainFogRecovery => (
      title: 'Brain fog & low-energy pacing',
      body: 'Step back from heavy cognitive tasks for a short reset, hydrate, and revisit demanding work once levels stabilize.',
    ),
    FeelingAdviceRuleId.statComedownPattern => (
      title: 'Personal pattern: $sub comedown lowers valence',
      body:
          'Across $n logged entries, your mean valence during $sub comedown drops ~$pct% below baseline. Scheduling food, hydration, and low-demand rest during this window can soften the drop.',
    ),
    FeelingAdviceRuleId.statArousalBoostPattern => (
      title: 'Personal pattern: $sub peak raises arousal',
      body:
          'Across $n logged entries, $sub onset/peak lifts your mean arousal by ~$pct% over baseline. Keep timing and dose size in mind if tension or insomnia follow.',
    ),
    FeelingAdviceRuleId.statCalmAnchorPattern => (
      title: 'Personal pattern: stable valence on $sub',
      body:
          'Across $n logged entries during $sub steady state, valence stays positive with low spread—indicating a well-tolerated rhythm.',
    ),
    FeelingAdviceRuleId.calmPositiveBaseline => (
      title: 'Grounded & positive reference baseline',
      body: 'Positive valence with calm arousal and low spread makes an ideal personal reference baseline for future comparisons.',
    ),
    FeelingAdviceRuleId.energizedPositiveFlow => (
      title: 'Energized positive state',
      body: 'High positive energy with no active pharmacological hazard flags. Channel the focus while keeping hydration and evening wind-down on track.',
    ),
    FeelingAdviceRuleId.lowMoodUnmedicatedCare => (
      title: 'Low mood without active substance load',
      body: 'No active pharmacological load is present while mood feels heavy. Check sleep, nourishment, and stress load, and reach out to trusted support if low mood persists.',
    ),
    FeelingAdviceRuleId.moodSustainedLowStreak => (
      title: 'Sustained low-mood streak ($n entries · avg -$pct%)',
      body: 'Valence has remained negative across multiple days over the last 72 hours. Lighten non-essential demands, protect sleep and meals, and consider reaching out to trusted support.',
    ),
    FeelingAdviceRuleId.moodLateNightAnxietyRhythm => (
      title: 'Late-night tension pattern ($n times in 14d)',
      body: 'Tension, elevated arousal, or insomnia recurred between 22:00 and 04:00. A consistent screen-off wind-down hour before bed often softens late-night spikes.',
    ),
    FeelingAdviceRuleId.moodIntradaySwingHigh => (
      title: 'Wide intraday affect swing ($n entries · ~$pct% span)',
      body: 'Your valence or arousal spanned a broad range within a single calendar day. Reviewing tags and notes around each shift can clarify what pulled mood up or down.',
    ),
    FeelingAdviceRuleId.moodTriggerLowCorrelation => (
      title: 'Context clue: "${kFeelingsEn.tagLabel(sub)}" tracks with lower valence',
      body: 'Across $n entries tagged "${kFeelingsEn.tagLabel(sub)}", mean valence trends ~$pct% lower. Planning recovery buffers around this trigger can soften mood dips.',
    ),
    FeelingAdviceRuleId.moodPositiveAnchorTag => (
      title: 'Positive anchor: "${kFeelingsEn.tagLabel(sub)}" tracks with brighter mood',
      body: 'Across $n entries tagged "${kFeelingsEn.tagLabel(sub)}", mean valence averages +$pct%. Keep this activity in mind as a gentle anchor on heavier days.',
    ),
  };
}

({String title, String body}) _adviceJa(FeelingAdviceItem item) {
  final sub = item.subjectName ?? '活性物質';
  final pct = item.metricPercent ?? 0;
  final n = item.sampleCount ?? 0;
  return switch (item.ruleId) {
    FeelingAdviceRuleId.highRiskDdiActiveDistress => (
      title: '高リスク相互作用中の不調',
      body: '高リスクの薬物相互作用が有効な時間帯に負の感情価または高覚醒が記録されました。追加服用を避け、心拍・呼吸・意識を確認し、悪化時は医療機関へ連絡してください。',
    ),
    FeelingAdviceRuleId.overdoseLoadAlert => (
      title: '24時間累積用量の警告（$sub）',
      body: '$sub の直近24時間累積曝露が警告域に達しています。休息と水分補給を優先し、中枢作用物質の併用を避けてください。',
    ),
    FeelingAdviceRuleId.stimulantOverstimulation => (
      title: '刺激薬による過覚醒の可能性（$sub）',
      body:
          '$sub の上昇・ピーク期に高覚醒や焦燥・身体緊張が重なっています。刺激を減らし、水分・電解質補給とゆっくりした呼気で落ち着かせ、今後の用量調整の参考にしてください。',
    ),
    FeelingAdviceRuleId.stimulantComedownCrash => (
      title: '下降期の気分低下（$sub）',
      body:
          '$sub の消失期には一時的な気分の落ち込みや苛立ちが生じやすくなります。直後の追加服用は避け、食事・水分・休息を優先してください。',
    ),
    FeelingAdviceRuleId.depressantSedationHeavy => (
      title: '強い鎮静負荷（$sub）',
      body: '$sub の作用期に覚醒度が大きく低下しています。運転や危険作業を避け、アルコールや他の鎮静薬を決して併用しないでください。',
    ),
    FeelingAdviceRuleId.depressantReboundAnxiety => (
      title: '消失期の反跳不安（$sub）',
      body: '$sub の減衰期に緊張や不眠が見られます。非薬物的なリラックス法を試し、頻発する場合は処方医と服用間隔を相談してください。',
    ),
    FeelingAdviceRuleId.multiSubstanceHighSpread => (
      title: '複数物質の重複による感情の混在（$n 種）',
      body:
          '感情の広がりが $pct% で、現在 $n 種の物質が同時に作用しています。異なる作用の重複による引き裂かれ感を確認してみてください。',
    ),
    FeelingAdviceRuleId.highSpreadReflection => (
      title: '感情の混在度が高め（$pct%）',
      body: '四象限上で広い範囲が選択されており、複数の感情が同時に交錯しています。全画面メモにきっかけを書き留めると振り返りに役立ちます。',
    ),
    FeelingAdviceRuleId.dissociationActiveWarning => (
      title: '解離感のグラウンディング案内${item.subjectName != null ? '（$sub）' : ''}',
      body: '解離タグが記録されました。静かで安全な場所に移動し、5-4-3-2-1 感覚グラウンディングや温かい飲み物で現在の身体感覚に戻りましょう。',
    ),
    FeelingAdviceRuleId.ssriEarlyOnsetAdjustment => (
      title: '定常治療の初期適応フェーズ（$sub · 進行約 $pct%）',
      body:
          '$sub はまだ定常効果の立ち上がり段階にあり、一時的な不安や揺らぎが起こりやすい時期です。自己判断で急に中止せず継続記録してください。',
    ),
    FeelingAdviceRuleId.maintenanceTherapeuticBelow => (
      title: '治療域を下回る推定濃度（$sub）',
      body: '$sub の推定曝露が目標治療域より低い時間帯に気分の低下が見られます。飲み忘れの有無を確認し、診察時の参考にしてください。',
    ),
    FeelingAdviceRuleId.maintenanceAboveCaution => (
      title: '注意ラインを超える曝露（$sub）',
      body: '$sub の推定曝露強度が注意ラインを上回っています。副作用サインに注意し、追加服用を避けて医師に相談してください。',
    ),
    FeelingAdviceRuleId.hrtEstrogenTroughFatigue => (
      title: 'エストロゲン谷間期の倦怠感（$sub）',
      body:
          '$sub の推定値が低い谷間域（<80 pg/mL）で低エネルギーが見られます。次回投与前に繰り返すか観察し、診察時に間隔を相談する材料になります。',
    ),
    FeelingAdviceRuleId.hrtEstrogenPeakIrritability => (
      title: 'エストロゲンピーク期の過敏さ（$sub）',
      body:
          '$sub の推定値が高いピーク域（>450 pg/mL）で苛立ちや高覚醒が見られます。ピーク窓の記録はより穏やかな投与間隔の検討に役立ちます。',
    ),
    FeelingAdviceRuleId.highToleranceAttenuation => (
      title: '受容体耐性による減衰（$sub · 耐性約 $pct%）',
      body: '$sub の推定耐性が約 $pct% に達しており、主観効果が鈍りやすい状態です。追加増量より回復期間の設定を検討してください。',
    ),
    FeelingAdviceRuleId.palpitationsAutonomicCheck => (
      title: '動悸と高覚醒のセルフチェック',
      body: '座ってゆっくり息を吐き、水分を摂ってカフェインやニコチンを控えてください。胸痛・失神・呼吸困難がある場合は直ちに受診してください。',
    ),
    FeelingAdviceRuleId.insomniaLateStimulant => (
      title: '不眠と刺激物質の残留（$sub）',
      body: '不眠が記録された時点で $sub の活性が残っています。主グラフの減衰曲線を確認し、今後の最終服用時刻を早める目安にしてください。',
    ),
    FeelingAdviceRuleId.nauseaGiComfort => (
      title: '胃腸の不調ケア',
      body: '吐き気が記録されています。常温の水や経口補水液を少量ずつ摂り、空腹時の刺激物・追加服用を避けて安静にしてください。',
    ),
    FeelingAdviceRuleId.headacheHydrationCheck => (
      title: '頭痛と水分・電解質チェック',
      body: '下降期や脱水傾向で頭痛が出やすくなります。水分と電解質を補給し、強い画面光を避けて休んでください。',
    ),
    FeelingAdviceRuleId.brainFogRecovery => (
      title: 'ブレインフォグ時のペース調整',
      body: '認知負荷の高い作業を一度止め、短い休息と水分補給のあと、濃度が落ち着いてから再開しましょう。',
    ),
    FeelingAdviceRuleId.statComedownPattern => (
      title: '個人傾向：$sub の下降期に感情価が低下',
      body:
          '直近 $n 件の記録では、$sub の下降期に平均感情価がベースライン比で約 $pct% 低下しています。この時間帯に休息と食事を先に組み込むと負担を和らげられます。',
    ),
    FeelingAdviceRuleId.statArousalBoostPattern => (
      title: '個人傾向：$sub のピーク期に覚醒度が上昇',
      body:
          '直近 $n 件の記録では、$sub の上昇・ピーク期に平均覚醒度が約 $pct% 上昇しています。緊張や不眠が出る場合は用量と時刻を見直してください。',
    ),
    FeelingAdviceRuleId.statCalmAnchorPattern => (
      title: '個人傾向：$sub の定常期は安定推移',
      body: '直近 $n 件の記録では、$sub の定常期に感情価がプラスかつ混在度が低く保たれています。',
    ),
    FeelingAdviceRuleId.calmPositiveBaseline => (
      title: '穏やかで前向きなベースライン',
      body: '前向きな感情価・落ち着いた覚醒度・低い混在度という良好な状態です。今後の変動を比較する個人基準として役立ちます。',
    ),
    FeelingAdviceRuleId.energizedPositiveFlow => (
      title: '前向きな高エネルギー状態',
      body: '高リスク警告はなく良好な集中・活力帯にあります。水分補給と夜間のクールダウンを意識しつつ活用してください。',
    ),
    FeelingAdviceRuleId.lowMoodUnmedicatedCare => (
      title: '活性物質なしでの低調・疲労',
      body: '目立った薬理負荷がない状態で気分が落ち込んでいます。睡眠・食事・ストレス負荷を見直し、続く場合は信頼できる人や専門家へ相談してください。',
    ),
    FeelingAdviceRuleId.moodSustainedLowStreak => (
      title: '直近3日間の低調傾向（$n 件 · 平均 -$pct%）',
      body: '直近72時間にわたり複数日で感情価がマイナス圏に留まっています。予定の負担を少し減らし、睡眠と食事を優先しつつ信頼できる人へ相談することも検討してください。',
    ),
    FeelingAdviceRuleId.moodLateNightAnxietyRhythm => (
      title: '深夜帯の緊張・不眠傾向（直近14日で $n 回）',
      body: '22:00〜04:00 の時間帯に緊張・高覚醒・不眠が繰り返し記録されています。就寝1時間前の刺激や画面負荷を減らす習慣が助けになります。',
    ),
    FeelingAdviceRuleId.moodIntradaySwingHigh => (
      title: '同日内の気分変動幅が大きめ（$n 件 · 幅約 $pct%）',
      body: '同じ1日の中で感情価または覚醒度が大きく動いています。各記録のタグやメモを見返すと、上下のきっかけを整理しやすくなります。',
    ),
    FeelingAdviceRuleId.moodTriggerLowCorrelation => (
      title: '状況ヒント：「${kFeelingsJa.tagLabel(sub)}」の記録で感情価が低め',
      body: '「${kFeelingsJa.tagLabel(sub)}」を含む $n 件の記録では平均感情価が約 $pct% 低めです。この場面の前後に休息の余白を用意すると負担を和らげやすくなります。',
    ),
    FeelingAdviceRuleId.moodPositiveAnchorTag => (
      title: '安定アンカー：「${kFeelingsJa.tagLabel(sub)}」の記録は良好な傾向',
      body: '「${kFeelingsJa.tagLabel(sub)}」を含む $n 件の記録では平均感情価が +$pct% です。気分が揺らぐ日の穏やかな支えとして覚えておくと役立ちます。',
    ),
  };
}

final FeelingsMessages kFeelingsZhCn = FeelingsMessages(
  localeCode: 'zhCN',
  dockModeDose: '记用药',
  dockModeFeeling: '记感受',
  sectionTitle: '感受与关联',
  quickLogTitle: '此刻感受',
  expandFullTooltip: '全屏画布',
  collapseHalfTooltip: '收起至半屏',
  quadTopRight: '兴奋 · 愉悦',
  quadBottomRight: '平静 · 松弛',
  quadTopLeft: '焦虑 · 烦躁',
  quadBottomLeft: '低落 · 疲惫',
  canvasEmptyHint: '轻点打点，或直接划圈表达此刻感受',
  valenceLabel: '效价',
  arousalLabel: '唤醒度',
  spreadLabel: '混杂度',
  undoBtn: '撤销',
  clearBtn: '清空',
  fineTuneHeading: '坐标微调',
  tagsHeading: '体感与状态标签',
  noteLabel: '此刻备注',
  notePlaceholder: '写下触发情境、身体感受或想留给自己的提醒…',
  timeLabel: '记录时间',
  saveBtn: '保存感受',
  updateBtn: '更新感受',
  deleteBtn: '删除',
  savedToast: '已记录感受并同步药代快照',
  updatedToast: '已更新感受记录',
  deletedToast: '已删除感受记录',
  emptyCanvasToast: '请先在四象限画布上点选或圈画你的感受',
  insightsSectionTitle: '感受与药代关联',
  trajectoryTitle: '四象限用药轨迹',
  trajectorySubtitle: '按基线 → 上升 → 峰值 → 回落连接单次用药前后的感受漂移',
  trajectoryEmptyHint: '在某次用药前后累计记录至少 2 条感受后，这里会自动绘出情绪漂移轨迹。',
  phaseStatsTitle: '阶段情绪偏移',
  phaseStatsEmptyHint: '随着记录增加，这里会按药代阶段自动统计平均效价与唤醒度偏移。',
  adviceTitle: '状态留意',
  adviceEmptyHint: '记录至少一条感受后，系统会结合当前 PK/PD 状态生成本地规则提示。',
  recentLogsTitle: '近期感受记录',
  recentLogsEmptyHint: '还没有感受记录。上拉底部栏切换到「记感受」即可 3 秒完成记录。',
  copyPromptBtn: '复制最近 7 天脱敏分析 Prompt',
  promptCopiedToast: '已复制最近 7 天脱敏 Markdown 提示词，可直接粘贴到任意 AI 对话分析',
  activeContextPrefix: '关联药代：',
  noActiveSubstanceLabel: '无活性药物（基线）',
  liveSyncedBadge: '实时关联',
  frozenSnapshotBadge: '历史快照',
  chartMarkerTooltipTitle: '附近感受记录',
  showChartMarkersLabel: '在 PK 曲线上叠加感受标记',
  baselineLabel: '基线',
  onsetLabel: '上升',
  peakLabel: '峰值',
  comedownLabel: '回落',
  steadyStateLabel: '稳态',
  zoneLabels: const {
    VlQuadrantZone.highPositive: '兴奋 / 愉悦',
    VlQuadrantZone.lowPositive: '平静 / 松弛',
    VlQuadrantZone.highNegative: '焦虑 / 烦躁',
    VlQuadrantZone.lowNegative: '低落 / 疲惫',
    VlQuadrantZone.neutral: '中性 / 平淡',
  },
  tags: const {
    'palpitations': '心悸',
    'tremor': '手抖',
    'dry_mouth': '口干',
    'nausea': '恶心',
    'headache': '头痛',
    'insomnia': '失眠',
    'drowsy': '困倦',
    'body_heavy': '躯体沉重',
    'warmth': '温暖松弛',
    'focused': '专注清晰',
    'brain_fog': '脑雾',
    'anxious': '焦虑紧绷',
    'irritable': '易怒烦躁',
    'dissociation': '解离抽离',
    'euphoric': '愉悦雀跃',
    'grounded': '安定踏实',
    'poor_sleep': '睡眠不足',
    'good_sleep': '睡眠充足',
    'work_study': '工作学习',
    'social': '社交聚会',
    'alone_rest': '独处休息',
    'exercise': '运动活动',
    'caffeine_diet': '咖啡饮食',
    'outdoors': '户外日照',
    'stress_event': '压力事件',
    'cycle_weather': '天气生理',
  },
  promptHeader: (days) => '# The Valence Project · 最近 $days 天脱敏用药与感受联合分析请求',
  promptNoRecentData: '（最近时间窗内暂无感受记录）',
  promptSummaryHeading: '## 1. 周期概览',
  promptMetricLegend:
      '指标说明：效价 V（-1 负向 ~ +1 正向），唤醒度 A（-1 低落/平静 ~ +1 焦虑/兴奋），混杂度（0%~100%，由四象限打点/圈画空间分布算出的情绪离散/撕裂程度），eff 为估算药效强度，SERT/D2 等为受体占有率，tol 为估算受体耐受度。',
  promptEntryCount: (count) => '共 $count 条感受记录',
  promptTopTagsPrefix: '高频体感标签：',
  promptTimelineHeading: '## 2. 脱敏时间轴（相对天数 + 药代快照）',
  promptTableHeader:
      '| 时间 | 效价 (-1~+1) | 唤醒 (-1~+1) | 混杂度 | 体感标签 | 当刻药代/药效状态 |',
  promptNoActiveDrugs: '无活性药物（基线）',
  promptDdiHeading: '## 期间触发的联用风险',
  promptDdiFallbackSummary: '历史快照记录到本周期曾触发高风险药物相互作用警告（详见时间轴联用物质）。',
  promptPhaseShiftsHeading: '## 3. 按药代阶段分桶统计（相对个人基线偏移）',
  promptResidentNoBaselineNote: '全周期常驻，无非用药对照基线',
  promptQuestionHeading: '## 4. 请你帮我分析',
  promptInstructions:
      '请基于以上脱敏数据，帮我：\n'
      '1. 识别不同物质在上升期、峰值期、回落期或稳态期与情绪效价/唤醒度/混杂度的主要关联规律；\n'
      '2. 指出可能存在过量刺激、回落低谷、耐受钝化或多物质叠加冲突的时间模式；\n'
      '3. 给出克制、可执行的日常节律与减害观察建议（请勿做临床诊断或开具处方）；\n'
      '4. 若样本量较少（如 n < 5），请优先做定性观察并明确说明统计局限，避免强行归因或过度推断。',
  ddiSeverityLabels: const {
    DdiSeverity.danger: '危险',
    DdiSeverity.unsafe: '不安全',
    DdiSeverity.caution: '谨慎',
    DdiSeverity.synergy: '协同',
    DdiSeverity.lowRisk: '低风险',
  },
  doseTierLabels: const {
    DoseSeverityTier.light: '轻度',
    DoseSeverityTier.common: '常规',
    DoseSeverityTier.strong: '重度',
    DoseSeverityTier.danger: '危险',
  },
  adviceCopy: _adviceZhCn,
  sampleCountBadge: (count) => '$count 次',
  deltaVsBaseline: (dv, da) => '效价 $dv · 唤醒 $da',
  fullCanvasTitle: '全屏感受画布',
  noteEditorTitle: '描述此刻感受',
  addNoteBtnPlaceholder: '添加感受文字描述（可选）',
  doneBtn: '完成',
  ddiNavLabel: '联用查询',
  expandMoreAdvice: (n) => '展开其余 $n 条',
  collapseAdvice: '收起',
  moreTagsBtn: '更多',
  groupCountBadge: (n) => '$n 项',
  nowShortLabel: '此刻',
  inspectFeelingTitle: '检查感受记录',
  inspectFeelingTooltip: '检查与编辑感受',
  confirmDeleteBtn: '确认删除',
  emptyNoteHint: '暂未填写备注，可在此补充当时的情境或身体感受…',
  trajectoryModeDay: '按自然日',
  trajectoryModeWeek: '近 7 天',
  trajectoryModeDose: '按用药',
  trajectoryDaySubtitle: '按时间顺序连接单日四象限感受漂移，或查看近 7 天情绪落点分布',
  trajectoryDayEmptyHint: '记录感受后，这里会自动绘出你的每日情绪漂移轨迹与近 7 天象限分布。',
  trajectoryDayEntriesCount: (n) => '$n 条',
  moodInsightsAvgTitle: '近 7 天均值',
  moodInsightsAvgEmpty: '记录感受后显示均值',
  moodInsightsStabilityTitle: '主导象限与稳定度',
  moodInsightsStabilityEmpty: '暂无近 7 天样本',
  moodInsightsDominantSub: (zone, pct, spreadPct) =>
      '$zone $pct% · 混杂 $spreadPct%',
  promptMoodTableHeader: '| 时间 | 效价 V | 唤醒 A | 混杂度 | 标签与备注 |',
  promptMoodInstructions:
      '请基于以上脱敏情绪记录，帮我：\n'
      '1. 总结近几天的昼夜情绪节律（如晨间、午后、夜间在愉悦度与唤醒度上的变化规律）；\n'
      '2. 梳理高频标签或备注情境与低落、焦虑或平静状态的共现线索；\n'
      '3. 给出 2–3 条温和、可执行的日常自我观察或节律调整建议（无需医疗诊断）。',
  tagGroupSomatic: '状态与体感',
  tagGroupContext: '日常情境与触发',
  tagGroupCustom: '自定义标签',
  addCustomTagBtn: '自定义',
  addCustomTagDialogTitle: '新增自定义标签',
  addCustomTagPlaceholder: '例如 加班、散步、独处、咖啡…',
  addCustomTagConfirmBtn: '添加',
  moodTriggersTitle: '情绪节律与触发',
  moodTriggersSub: '昼夜波动、象限占比与标签影响',
  moodTriggersEmptyTitle: '所选时段暂无情绪记录',
  moodTriggersEmptyDesc: '记录四象限感受并附带日常情境或自定义标签后，这里会自动统计昼夜节律与高低落点线索。',
  moodTriggersQuadrantHeader: '象限分布',
  moodTriggersCircadianHeader: '昼夜节律（平均效价 V / 唤醒 A）',
  moodTriggersTimeBuckets: const ['晨 05–11', '午 11–17', '晚 17–22', '夜 22–05'],
  moodTriggersTagsHeader: '标签与情境共现影响',
  moodTriggersTagsEmptyHint: '使用同一标签记录至少 2 次后，这里会按效价偏移排行正向锚点与低落触发线索。',
  moodTriggersAnchorBadge: '正向锚点',
  moodTriggersTriggerBadge: '低落线索',
  moodTriggersMeanValenceLabel: '平均效价',
  moodTriggersMeanArousalLabel: '平均唤醒',
  moodTriggersMeanSpreadLabel: '平均混杂',
  moodReportTitle: '情绪复盘报告',
);

final FeelingsMessages kFeelingsZhTw = FeelingsMessages(
  localeCode: 'zhTW',
  dockModeDose: '記用藥',
  dockModeFeeling: '記感受',
  sectionTitle: '感受與關聯',
  quickLogTitle: '此刻感受',
  expandFullTooltip: '全螢幕畫布',
  collapseHalfTooltip: '收起至半螢幕',
  quadTopRight: '興奮 · 愉悅',
  quadBottomRight: '平靜 · 鬆弛',
  quadTopLeft: '焦慮 · 煩躁',
  quadBottomLeft: '低落 · 疲憊',
  canvasEmptyHint: '輕點打點，或直接畫圈表達此刻感受',
  valenceLabel: '效價',
  arousalLabel: '喚醒度',
  spreadLabel: '混雜度',
  undoBtn: '復原',
  clearBtn: '清空',
  fineTuneHeading: '座標微調',
  tagsHeading: '體感與狀態標籤',
  noteLabel: '此刻備註',
  notePlaceholder: '寫下觸發情境、身體感受或給自己的提醒…',
  timeLabel: '記錄時間',
  saveBtn: '儲存感受',
  updateBtn: '更新感受',
  deleteBtn: '刪除',
  savedToast: '已記錄感受並同步藥代快照',
  updatedToast: '已更新感受記錄',
  deletedToast: '已刪除感受記錄',
  emptyCanvasToast: '請先在四象限畫布上點選或圈畫你的感受',
  insightsSectionTitle: '感受與藥代關聯',
  trajectoryTitle: '四象限用藥軌跡',
  trajectorySubtitle: '按基線 → 上升 → 峰值 → 回落連接單次用藥前後的情緒漂移',
  trajectoryEmptyHint: '在某次用藥前後累計記錄至少 2 條感受後，這裡會自動繪出情緒漂移軌跡。',
  phaseStatsTitle: '階段情緒偏移',
  phaseStatsEmptyHint: '隨著記錄增加，這裡會依藥代階段自動統計平均效價與喚醒度偏移。',
  adviceTitle: '狀態留意',
  adviceEmptyHint: '記錄至少一條感受後，系統會結合目前 PK/PD 狀態產生本地規則提示。',
  recentLogsTitle: '近期感受記錄',
  recentLogsEmptyHint: '還沒有感受記錄。上拉底部欄切換至「記感受」即可 3 秒完成記錄。',
  copyPromptBtn: '複製最近 7 天去識別化分析 Prompt',
  promptCopiedToast: '已複製最近 7 天去識別化 Markdown 提示詞，可直接貼上至任意 AI 對話分析',
  activeContextPrefix: '關聯藥代：',
  noActiveSubstanceLabel: '無活性藥物（基線）',
  liveSyncedBadge: '即時關聯',
  frozenSnapshotBadge: '歷史快照',
  chartMarkerTooltipTitle: '附近感受記錄',
  showChartMarkersLabel: '在 PK 曲線上疊加感受標記',
  baselineLabel: '基線',
  onsetLabel: '上升',
  peakLabel: '峰值',
  comedownLabel: '回落',
  steadyStateLabel: '穩態',
  zoneLabels: const {
    VlQuadrantZone.highPositive: '興奮 / 愉悅',
    VlQuadrantZone.lowPositive: '平靜 / 鬆弛',
    VlQuadrantZone.highNegative: '焦慮 / 煩躁',
    VlQuadrantZone.lowNegative: '低落 / 疲憊',
    VlQuadrantZone.neutral: '中性 / 平淡',
  },
  tags: const {
    'palpitations': '心悸',
    'tremor': '手抖',
    'dry_mouth': '口乾',
    'nausea': '噁心',
    'headache': '頭痛',
    'insomnia': '失眠',
    'drowsy': '睏倦',
    'body_heavy': '軀體沉重',
    'warmth': '溫暖鬆弛',
    'focused': '專注清晰',
    'brain_fog': '腦霧',
    'anxious': '焦慮緊繃',
    'irritable': '易怒煩躁',
    'dissociation': '解離抽離',
    'euphoric': '愉悅雀躍',
    'grounded': '安定踏實',
    'poor_sleep': '睡眠不足',
    'good_sleep': '睡眠充足',
    'work_study': '工作學習',
    'social': '社交聚會',
    'alone_rest': '獨處休息',
    'exercise': '運動活動',
    'caffeine_diet': '咖啡飲食',
    'outdoors': '戶外日照',
    'stress_event': '壓力事件',
    'cycle_weather': '天氣生理',
  },
  promptHeader: (days) => '# The Valence Project · 最近 $days 天去識別化用藥與感受聯合分析請求',
  promptNoRecentData: '（最近時間窗內暫無感受記錄）',
  promptSummaryHeading: '## 1. 週期概覽',
  promptMetricLegend:
      '指標說明：效價 V（-1 負向 ~ +1 正向），喚醒度 A（-1 低落/平靜 ~ +1 焦慮/興奮），混雜度（0%~100%，由四象限打點/畫圈空間分佈算出的情緒離散/拉扯程度），eff 為估算藥效強度，SERT/D2 等為受體佔有率，tol 為估算受體耐受度。',
  promptEntryCount: (count) => '共 $count 條感受記錄',
  promptTopTagsPrefix: '高頻體感標籤：',
  promptTimelineHeading: '## 2. 去識別化時間軸（相對天數 + 藥代快照）',
  promptTableHeader:
      '| 時間 | 效價 (-1~+1) | 喚醒 (-1~+1) | 混雜度 | 體感標籤 | 當刻藥代/藥效狀態 |',
  promptNoActiveDrugs: '無活性藥物（基線）',
  promptDdiHeading: '## 期間觸發的聯用風險',
  promptDdiFallbackSummary: '歷史快照記錄到本週期曾觸發高風險藥物交互作用警告（詳見時間軸聯用物質）。',
  promptPhaseShiftsHeading: '## 3. 依藥代階段分桶統計（相對個人基線偏移）',
  promptResidentNoBaselineNote: '全週期常駐，無非用藥對照基線',
  promptQuestionHeading: '## 4. 請協助分析',
  promptInstructions:
      '請基於以上去識別化資料協助我：\n'
      '1. 辨識不同物質在上升期、峰值期、回落期或穩態期與情緒效價／喚醒度／混雜度的主要關聯；\n'
      '2. 指出可能存在過度刺激、回落低谷、耐受鈍化或多物質疊加衝突的時間模式；\n'
      '3. 提供克制、可執行的日常節律與減害觀察建議（請勿做臨床診斷或開立處方）；\n'
      '4. 若樣本量較少（如 n < 5），請優先做定性觀察並明確說明統計侷限，避免強行歸因或過度推論。',
  ddiSeverityLabels: const {
    DdiSeverity.danger: '危險',
    DdiSeverity.unsafe: '不安全',
    DdiSeverity.caution: '謹慎',
    DdiSeverity.synergy: '協同',
    DdiSeverity.lowRisk: '低風險',
  },
  doseTierLabels: const {
    DoseSeverityTier.light: '輕度',
    DoseSeverityTier.common: '常規',
    DoseSeverityTier.strong: '重度',
    DoseSeverityTier.danger: '危險',
  },
  adviceCopy: _adviceZhTw,
  sampleCountBadge: (count) => '$count 次',
  deltaVsBaseline: (dv, da) => '效價 $dv · 喚醒 $da',
  fullCanvasTitle: '全螢幕感受畫布',
  noteEditorTitle: '描述此刻感受',
  addNoteBtnPlaceholder: '新增感受文字描述（選填）',
  doneBtn: '完成',
  ddiNavLabel: '聯用查詢',
  expandMoreAdvice: (n) => '展開其餘 $n 條',
  collapseAdvice: '收起',
  moreTagsBtn: '更多',
  groupCountBadge: (n) => '$n 項',
  nowShortLabel: '此刻',
  inspectFeelingTitle: '檢查感受記錄',
  inspectFeelingTooltip: '檢查與編輯感受',
  confirmDeleteBtn: '確認刪除',
  emptyNoteHint: '尚未填寫備註，可在此補充當時的情境或身體感受…',
  trajectoryModeDay: '按自然日',
  trajectoryModeWeek: '近 7 天',
  trajectoryModeDose: '按用藥',
  trajectoryDaySubtitle: '依時間順序連接單日四象限感受漂移，或檢視近 7 天情緒落點分布',
  trajectoryDayEmptyHint: '記錄感受後，這裡會自動繪出你的每日情緒漂移軌跡與近 7 天象限分布。',
  trajectoryDayEntriesCount: (n) => '$n 條',
  moodInsightsAvgTitle: '近 7 天均值',
  moodInsightsAvgEmpty: '記錄感受後顯示均值',
  moodInsightsStabilityTitle: '主導象限與穩定度',
  moodInsightsStabilityEmpty: '暫無近 7 天樣本',
  moodInsightsDominantSub: (zone, pct, spreadPct) =>
      '$zone $pct% · 混雜 $spreadPct%',
  promptMoodTableHeader: '| 時間 | 效價 V | 喚醒 A | 混雜度 | 標籤與備註 |',
  promptMoodInstructions:
      '請基於以上去識別化情緒記錄協助我：\n'
      '1. 整理近幾天的晝夜情緒節律（晨間、午後、夜間在愉悅度與喚醒度上的趨勢）；\n'
      '2. 歸納高頻標籤或備註情境與低落、焦慮或平靜狀態的共現線索；\n'
      '3. 提供 2–3 條溫和、可執行的日常自我觀察或作息調整建議（不需醫療診斷）。',
  tagGroupSomatic: '狀態與體感',
  tagGroupContext: '日常情境與觸發',
  tagGroupCustom: '自訂標籤',
  addCustomTagBtn: '自訂',
  addCustomTagDialogTitle: '新增自訂標籤',
  addCustomTagPlaceholder: '例如 加班、散步、獨處、咖啡…',
  addCustomTagConfirmBtn: '新增',
  moodTriggersTitle: '情緒節律與觸發',
  moodTriggersSub: '晝夜波動、象限佔比與標籤影響',
  moodTriggersEmptyTitle: '所選時段暫無情緒記錄',
  moodTriggersEmptyDesc: '記錄四象限感受並附帶日常情境或自訂標籤後，這裡會自動統計晝夜節律與高低落點線索。',
  moodTriggersQuadrantHeader: '象限分佈',
  moodTriggersCircadianHeader: '晝夜節律（平均效價 V / 喚醒 A）',
  moodTriggersTimeBuckets: const ['晨 05–11', '午 11–17', '晚 17–22', '夜 22–05'],
  moodTriggersTagsHeader: '標籤與情境共現影響',
  moodTriggersTagsEmptyHint: '使用同一標籤記錄至少 2 次後，這裡會依效價偏移排行正向錨點與低落觸發線索。',
  moodTriggersAnchorBadge: '正向錨點',
  moodTriggersTriggerBadge: '低落線索',
  moodTriggersMeanValenceLabel: '平均效價',
  moodTriggersMeanArousalLabel: '平均喚醒',
  moodTriggersMeanSpreadLabel: '平均混雜',
  moodReportTitle: '情緒復盤報告',
);

final FeelingsMessages kFeelingsEn = FeelingsMessages(
  localeCode: 'en',
  dockModeDose: 'Log Dose',
  dockModeFeeling: 'Log Feeling',
  sectionTitle: 'Feelings & Insights',
  quickLogTitle: 'Current Feeling',
  expandFullTooltip: 'Full-screen canvas',
  collapseHalfTooltip: 'Collapse to half',
  quadTopRight: 'Energized · Pleasant',
  quadBottomRight: 'Calm · Grounded',
  quadTopLeft: 'Anxious · Agitated',
  quadBottomLeft: 'Low · Fatigued',
  canvasEmptyHint: 'Tap points or draw a circle to express how you feel',
  valenceLabel: 'Valence',
  arousalLabel: 'Arousal',
  spreadLabel: 'Spread',
  undoBtn: 'Undo',
  clearBtn: 'Clear',
  fineTuneHeading: 'Fine-tune coordinates',
  tagsHeading: 'Somatic & state tags',
  noteLabel: 'Context note',
  notePlaceholder:
      'Triggers, physical sensations, or notes to your future self…',
  timeLabel: 'Timestamp',
  saveBtn: 'Save Feeling',
  updateBtn: 'Update Feeling',
  deleteBtn: 'Delete',
  savedToast: 'Feeling saved with live PK/PD snapshot',
  updatedToast: 'Feeling entry updated',
  deletedToast: 'Feeling entry deleted',
  emptyCanvasToast: 'Tap or draw on the quadrant canvas first',
  insightsSectionTitle: 'Feelings × Pharmacology',
  trajectoryTitle: '4-Quadrant Dose Trajectory',
  trajectorySubtitle:
      'Connects feelings from baseline → onset → peak → comedown around a dose',
  trajectoryEmptyHint: 'Log at least 2 feelings before/after a dose to visualize its affect trajectory.',
  phaseStatsTitle: 'Phase Shifts',
  phaseStatsEmptyHint: 'As entries accumulate, mean valence and arousal shifts per drug phase appear here.',
  adviceTitle: 'State Notes',
  adviceEmptyHint: 'Log at least one feeling to generate offline rule-based harm-reduction notes.',
  recentLogsTitle: 'Recent Feelings',
  recentLogsEmptyHint: 'No feelings logged yet. Pull up the dock and switch to Log Feeling for a 3-second check-in.',
  copyPromptBtn: 'Copy 7-Day Anonymized Analysis Prompt',
  promptCopiedToast:
      '7-day anonymized Markdown prompt copied — paste into any AI chat',
  activeContextPrefix: 'Pharmacology: ',
  noActiveSubstanceLabel: 'No active substances (baseline)',
  liveSyncedBadge: 'Live-synced',
  frozenSnapshotBadge: 'Snapshot',
  chartMarkerTooltipTitle: 'Nearby Feelings',
  showChartMarkersLabel: 'Overlay feeling markers on PK chart',
  baselineLabel: 'Baseline',
  onsetLabel: 'Onset',
  peakLabel: 'Peak',
  comedownLabel: 'Comedown',
  steadyStateLabel: 'Steady',
  zoneLabels: const {
    VlQuadrantZone.highPositive: 'Energized / Pleasant',
    VlQuadrantZone.lowPositive: 'Calm / Grounded',
    VlQuadrantZone.highNegative: 'Anxious / Agitated',
    VlQuadrantZone.lowNegative: 'Low / Fatigued',
    VlQuadrantZone.neutral: 'Neutral / Balanced',
  },
  tags: const {
    'palpitations': 'Palpitations',
    'tremor': 'Tremor',
    'dry_mouth': 'Dry mouth',
    'nausea': 'Nausea',
    'headache': 'Headache',
    'insomnia': 'Insomnia',
    'drowsy': 'Drowsy',
    'body_heavy': 'Heavy body',
    'warmth': 'Warm / relaxed',
    'focused': 'Focused',
    'brain_fog': 'Brain fog',
    'anxious': 'Anxious',
    'irritable': 'Irritable',
    'dissociation': 'Dissociation',
    'euphoric': 'Euphoric',
    'grounded': 'Grounded',
    'poor_sleep': 'Poor sleep',
    'good_sleep': 'Good sleep',
    'work_study': 'Work / study',
    'social': 'Socializing',
    'alone_rest': 'Solo rest',
    'exercise': 'Exercise',
    'caffeine_diet': 'Caffeine / diet',
    'outdoors': 'Outdoors',
    'stress_event': 'Stressful event',
    'cycle_weather': 'Weather / cycle',
  },
  promptHeader: (days) =>
      '# The Valence Project · Last $days Days Anonymized Medication & Feeling Review',
  promptNoRecentData: '(No feeling entries logged in this window.)',
  promptSummaryHeading: '## 1. Window Summary',
  promptMetricLegend:
      'Metrics legend: Valence V (-1 negative to +1 positive), Arousal A (-1 low/calm to +1 anxious/energized), Spread (0%–100%, spatial dispersion across the 4-quadrant canvas reflecting mixed/conflicting affect), eff = estimated acute effect intensity, SERT/D2 etc. = target receptor occupancy, tol = estimated receptor tolerance.',
  promptEntryCount: (count) => '$count feeling entries',
  promptTopTagsPrefix: 'Top somatic/mood tags: ',
  promptTimelineHeading:
      '## 2. Anonymized Timeline (Relative Day + Live PK/PD Snapshot)',
  promptTableHeader: '| Time | Valence (-1..+1) | Arousal (-1..+1) | Spread | Tags | Active PK/PD State |',
  promptNoActiveDrugs: 'None (baseline)',
  promptDdiHeading: '## Triggered Interaction Warnings',
  promptDdiFallbackSummary:
      'Historical snapshot recorded a high-risk drug-drug interaction alert during this window (see overlapping substances in timeline).',
  promptPhaseShiftsHeading: '## 3. Phase-Bucketed Shifts vs Personal Baseline',
  promptResidentNoBaselineNote:
      'active across entire window; no drug-free baseline',
  promptQuestionHeading: '## 4. Analysis Request',
  promptInstructions:
      'Based on the anonymized timeline above, please help me:\n'
      '1. Identify recurring patterns between substance phases (onset, peak, comedown, steady state) and valence, arousal, or emotional spread;\n'
      '2. Flag timing patterns suggestive of overstimulation, comedown dips, tolerance blunting, or multi-substance overlap;\n'
      '3. Offer practical, restrained pacing and harm-reduction observations (do not diagnose or prescribe);\n'
      '4. If sample size is small (e.g., n < 5), focus on qualitative observations and clearly note statistical limitations rather than forcing causal conclusions.',
  ddiSeverityLabels: const {
    DdiSeverity.danger: 'Danger',
    DdiSeverity.unsafe: 'Unsafe',
    DdiSeverity.caution: 'Caution',
    DdiSeverity.synergy: 'Synergy',
    DdiSeverity.lowRisk: 'Low Risk',
  },
  doseTierLabels: const {
    DoseSeverityTier.light: 'light',
    DoseSeverityTier.common: 'common',
    DoseSeverityTier.strong: 'strong',
    DoseSeverityTier.danger: 'danger',
  },
  adviceCopy: _adviceEn,
  sampleCountBadge: (count) => 'n=$count',
  deltaVsBaseline: (dv, da) => 'V $dv · A $da',
  fullCanvasTitle: 'Full-Screen Canvas',
  noteEditorTitle: 'Describe Feeling',
  addNoteBtnPlaceholder: 'Add feeling description (optional)',
  doneBtn: 'Done',
  ddiNavLabel: 'Interactions',
  expandMoreAdvice: (n) => 'Show $n more',
  collapseAdvice: 'Show less',
  moreTagsBtn: 'More',
  groupCountBadge: (n) => '$n',
  nowShortLabel: 'Now',
  inspectFeelingTitle: 'Inspect Feeling',
  inspectFeelingTooltip: 'Inspect & edit feeling',
  confirmDeleteBtn: 'Confirm Delete',
  emptyNoteHint: 'No note yet — add context, triggers, or physical sensations…',
  trajectoryModeDay: 'By Day',
  trajectoryModeWeek: '7 Days',
  trajectoryModeDose: 'By Dose',
  trajectoryDaySubtitle:
      'Traces your 4-quadrant affect drift across each calendar day or plots your 7-day spread',
  trajectoryDayEmptyHint:
      'Log mood check-ins to visualize your daily affect path and 7-day quadrant spread.',
  trajectoryDayEntriesCount: (n) => '$n pts',
  moodInsightsAvgTitle: '7-Day Average',
  moodInsightsAvgEmpty: 'Log moods to see averages',
  moodInsightsStabilityTitle: 'Quadrant & Spread',
  moodInsightsStabilityEmpty: 'No 7-day samples yet',
  moodInsightsDominantSub: (zone, pct, spreadPct) =>
      '$zone $pct% · Spread $spreadPct%',
  promptMoodTableHeader: '| Time | Valence | Arousal | Spread | Tags & Note |',
  promptMoodInstructions:
      'Based on the anonymized mood log above, please help me:\n'
      '1. Summarize time-of-day mood & energy rhythms (morning, afternoon, evening, late night);\n'
      '2. Highlight which tags or noted contexts co-occur with calm, energized, tense, or low-mood states;\n'
      '3. Suggest 2–3 gentle, practical self-observation or routine reflection prompts (non-diagnostic).',
  tagGroupSomatic: 'Somatic & State',
  tagGroupContext: 'Context & Triggers',
  tagGroupCustom: 'Custom Tags',
  addCustomTagBtn: 'Custom',
  addCustomTagDialogTitle: 'Add Custom Tag',
  addCustomTagPlaceholder: 'e.g. Walk, Overtime, Reading…',
  addCustomTagConfirmBtn: 'Add',
  moodTriggersTitle: 'Mood Rhythm & Triggers',
  moodTriggersSub: 'Circadian waves, quadrants & tag impact',
  moodTriggersEmptyTitle: 'No mood entries in this window',
  moodTriggersEmptyDesc:
      'Log 4-quadrant check-ins with context or custom tags to inspect circadian rhythms and trigger co-occurrence.',
  moodTriggersQuadrantHeader: 'Quadrant Distribution',
  moodTriggersCircadianHeader: 'Time-of-Day Rhythm (Mean V / A)',
  moodTriggersTimeBuckets: const ['Morning', 'Afternoon', 'Evening', 'Late Night'],
  moodTriggersTagsHeader: 'Tag & Trigger Co-occurrence',
  moodTriggersTagsEmptyHint:
      'Log at least 2 entries with the same tag to rank positive anchors and low-mood triggers.',
  moodTriggersAnchorBadge: 'Anchor',
  moodTriggersTriggerBadge: 'Trigger',
  moodTriggersMeanValenceLabel: 'Mean V',
  moodTriggersMeanArousalLabel: 'Mean A',
  moodTriggersMeanSpreadLabel: 'Spread',
  moodReportTitle: 'Mood Reflection Report',
);

final FeelingsMessages kFeelingsJa = FeelingsMessages(
  localeCode: 'ja',
  dockModeDose: '服薬記録',
  dockModeFeeling: '気分記録',
  sectionTitle: '気分と薬理相関',
  quickLogTitle: 'いまの感覚',
  expandFullTooltip: '全画面キャンバス',
  collapseHalfTooltip: '半画面に戻す',
  quadTopRight: '高揚 · 快',
  quadBottomRight: '穏やか · 安定',
  quadTopLeft: '不安 · 焦燥',
  quadBottomLeft: '低調 · 疲労',
  canvasEmptyHint: 'タップで打点、または円で囲んで今の感覚を表現',
  valenceLabel: '感情価',
  arousalLabel: '覚醒度',
  spreadLabel: '混在度',
  undoBtn: '戻す',
  clearBtn: 'クリア',
  fineTuneHeading: '座標の微調整',
  tagsHeading: '身体感覚・状態タグ',
  noteLabel: 'メモ',
  notePlaceholder: 'きっかけや身体の感覚、あとで見返したいメモ…',
  timeLabel: '記録時刻',
  saveBtn: '気分を保存',
  updateBtn: '気分を更新',
  deleteBtn: '削除',
  savedToast: '気分と薬理スナップショットを保存しました',
  updatedToast: '気分記録を更新しました',
  deletedToast: '気分記録を削除しました',
  emptyCanvasToast: '先に四象限キャンバスをタップまたは描画してください',
  insightsSectionTitle: '気分 × 薬物動態インサイト',
  trajectoryTitle: '四象限・服薬軌跡マップ',
  trajectorySubtitle: 'ベースライン → 上昇 → ピーク → 下降の感情移動を矢印で可視化',
  trajectoryEmptyHint: '服薬前後に2件以上の気分を記録すると、ここに感情の軌跡が描かれます。',
  phaseStatsTitle: 'フェーズ別変化',
  phaseStatsEmptyHint: '記録が増えると、薬理フェーズごとの感情価・覚醒度変化が表示されます。',
  adviceTitle: '状態のメモ',
  adviceEmptyHint: '気分を1件以上記録すると、オフラインのルールベース助言が表示されます。',
  recentLogsTitle: '最近の気分記録',
  recentLogsEmptyHint: 'まだ記録がありません。下部ドックを引き上げて「気分記録」から3秒で記録できます。',
  copyPromptBtn: '直近7日間の匿名分析 Prompt をコピー',
  promptCopiedToast: '7日間の匿名 Markdown プロンプトをコピーしました（任意のAIへ貼り付け可能）',
  activeContextPrefix: '薬理状態：',
  noActiveSubstanceLabel: '活性物質なし（ベースライン）',
  liveSyncedBadge: 'リアルタイム同期',
  frozenSnapshotBadge: 'スナップショット',
  chartMarkerTooltipTitle: '付近の気分記録',
  showChartMarkersLabel: 'PKグラフに気分マーカーを重ねる',
  baselineLabel: '基準',
  onsetLabel: '上昇',
  peakLabel: 'ピーク',
  comedownLabel: '下降',
  steadyStateLabel: '定常',
  zoneLabels: const {
    VlQuadrantZone.highPositive: '高揚 / 快',
    VlQuadrantZone.lowPositive: '穏やか / 安定',
    VlQuadrantZone.highNegative: '不安 / 焦燥',
    VlQuadrantZone.lowNegative: '低調 / 疲労',
    VlQuadrantZone.neutral: '中立 / フラット',
  },
  tags: const {
    'palpitations': '動悸',
    'tremor': '震え',
    'dry_mouth': '口渇',
    'nausea': '吐き気',
    'headache': '頭痛',
    'insomnia': '不眠',
    'drowsy': '眠気',
    'body_heavy': '体のだるさ',
    'warmth': '温かさ・弛緩',
    'focused': '集中・明晰',
    'brain_fog': 'ブレインフォグ',
    'anxious': '不安・緊張',
    'irritable': '苛立ち',
    'dissociation': '解離感',
    'euphoric': '高揚感',
    'grounded': '落ち着き',
    'poor_sleep': '睡眠不足',
    'good_sleep': '良質な睡眠',
    'work_study': '仕事・勉強',
    'social': '社交・交流',
    'alone_rest': 'ひとりで休息',
    'exercise': '運動',
    'caffeine_diet': 'カフェイン・食事',
    'outdoors': '外出・日光',
    'stress_event': 'ストレス要因',
    'cycle_weather': '天気・体調周期',
  },
  promptHeader: (days) => '# The Valence Project · 直近 $days 日間の匿名服薬・気分統合レビュー',
  promptNoRecentData: '（この期間に気分記録はありません）',
  promptSummaryHeading: '## 1. 期間サマリー',
  promptMetricLegend:
      '指標の定義：感情価 V（-1 負 ～ +1 正）、覚醒度 A（-1 低調/穏やか ～ +1 不安/高揚）、混在度（0%〜100%、四象限キャンバス上の打点・描画分布から算出した感情の分散・混在度）、eff は推定薬効強度、SERT/D2 等は受容体占有率、tol は推定受容体耐性。',
  promptEntryCount: (count) => '計 $count 件の気分記録',
  promptTopTagsPrefix: '頻出タグ：',
  promptTimelineHeading: '## 2. 匿名タイムライン（相対日数 + 薬理スナップショット）',
  promptTableHeader:
      '| 時刻 | 感情価 (-1~+1) | 覚醒度 (-1~+1) | 混在度 | タグ | 当時のPK/PD状態 |',
  promptNoActiveDrugs: 'なし（ベースライン）',
  promptDdiHeading: '## 期間中に検出された併用リスク',
  promptDdiFallbackSummary: '履歴スナップショットにて高リスクの薬物相互作用警告が記録されています（タイムライン上の併用物質を参照）。',
  promptPhaseShiftsHeading: '## 3. 薬理フェーズ別シフト（ベースライン比）',
  promptResidentNoBaselineNote: '全期間常駐のため非服薬ベースラインなし',
  promptQuestionHeading: '## 4. 分析リクエスト',
  promptInstructions:
      '上記の匿名データをもとに、以下を整理してください：\n'
      '1. 各物質の上昇期・ピーク期・下降期・定常期と、感情価・覚醒度・混在度の主な関連傾向；\n'
      '2. 過刺激、下降期の落ち込み、耐性による鈍化、複数物質重複のサイン；\n'
      '3. 日常ペース配分とハームリダクション観点の控えめな観察ポイント（診断や処方は行わないでください）；\n'
      '4. サンプル数が少ない場合（例：n < 5）は、無理な因果帰属を避け、統計的限界を明記した上で定性的な観察を優先してください。',
  ddiSeverityLabels: const {
    DdiSeverity.danger: '危険',
    DdiSeverity.unsafe: '非推奨',
    DdiSeverity.caution: '注意',
    DdiSeverity.synergy: '相乗',
    DdiSeverity.lowRisk: '低リスク',
  },
  doseTierLabels: const {
    DoseSeverityTier.light: '軽度',
    DoseSeverityTier.common: '標準',
    DoseSeverityTier.strong: '強',
    DoseSeverityTier.danger: '危険',
  },
  adviceCopy: _adviceJa,
  sampleCountBadge: (count) => '$count 件',
  deltaVsBaseline: (dv, da) => 'V $dv · A $da',
  fullCanvasTitle: '全画面キャンバス',
  noteEditorTitle: '感覚を記述',
  addNoteBtnPlaceholder: '感覚のメモを追加（任意）',
  doneBtn: '完了',
  ddiNavLabel: '相互作用',
  expandMoreAdvice: (n) => '残り $n 件を表示',
  collapseAdvice: '折りたたむ',
  moreTagsBtn: 'もっと',
  groupCountBadge: (n) => '$n 件',
  nowShortLabel: 'いま',
  inspectFeelingTitle: '気分記録の確認',
  inspectFeelingTooltip: '気分を確認・編集',
  confirmDeleteBtn: '削除を確定',
  emptyNoteHint: 'メモはまだありません。状況や身体感覚を追記できます…',
  trajectoryModeDay: '日別',
  trajectoryModeWeek: '直近7日',
  trajectoryModeDose: '服薬別',
  trajectoryDaySubtitle: '同じ1日の感情移動を時系列で結ぶか、直近7日間の象限分布を表示します',
  trajectoryDayEmptyHint: '気分を記録すると、1日の感情軌跡や直近7日間の象限分布がここに描かれます。',
  trajectoryDayEntriesCount: (n) => '$n 件',
  moodInsightsAvgTitle: '直近7日平均',
  moodInsightsAvgEmpty: '記録後に平均を表示',
  moodInsightsStabilityTitle: '主な象限と安定度',
  moodInsightsStabilityEmpty: '直近7日の記録なし',
  moodInsightsDominantSub: (zone, pct, spreadPct) =>
      '$zone $pct% · 混在 $spreadPct%',
  promptMoodTableHeader: '| 時刻 | 感情価 V | 覚醒度 A | 混在度 | タグ・メモ |',
  promptMoodInstructions:
      '上記の匿名気分ログをもとに、以下を整理してください：\n'
      '1. 時間帯別（朝・昼・夕方・夜間）の感情価と覚醒度のリズム傾向；\n'
      '2. 頻出タグやメモの状況と、落ち着き・高揚・不安・落ち込みの共起パターン；\n'
      '3. 日常の振り返りに役立つ穏やかで実践的な観察ポイントを2〜3点（医療診断不要）。',
  tagGroupSomatic: '身体・状態',
  tagGroupContext: '日常・トリガー',
  tagGroupCustom: 'カスタムタグ',
  addCustomTagBtn: '追加',
  addCustomTagDialogTitle: 'カスタムタグを追加',
  addCustomTagPlaceholder: '例: 散歩、残業、読書…',
  addCustomTagConfirmBtn: '追加',
  moodTriggersTitle: '気分リズムとトリガー',
  moodTriggersSub: '時間帯リズム・象限比率・タグ影響',
  moodTriggersEmptyTitle: 'この期間の気分記録がありません',
  moodTriggersEmptyDesc:
      '四象限の気分と日常・カスタムタグを記録すると、時間帯リズムやトリガー傾向が自動で集計されます。',
  moodTriggersQuadrantHeader: '象限分布',
  moodTriggersCircadianHeader: '時間帯リズム（平均 V / A）',
  moodTriggersTimeBuckets: const ['朝 05–11', '昼 11–17', '夕 17–22', '夜 22–05'],
  moodTriggersTagsHeader: 'タグ・トリガーの共起影響',
  moodTriggersTagsEmptyHint:
      '同じタグを2件以上記録すると、前向きアンカーと低調トリガーの傾向が順位表示されます。',
  moodTriggersAnchorBadge: '安定要素',
  moodTriggersTriggerBadge: '低下要因',
  moodTriggersMeanValenceLabel: '平均 V',
  moodTriggersMeanArousalLabel: '平均 A',
  moodTriggersMeanSpreadLabel: '平均混在',
  moodReportTitle: '気分振り返りレポート',
);

FeelingsMessages getFeelingsMessages(VlLocale locale) => switch (locale) {
  VlLocale.zhCN => kFeelingsZhCn,
  VlLocale.zhTW => kFeelingsZhTw,
  VlLocale.en => kFeelingsEn,
  VlLocale.ja => kFeelingsJa,
};
