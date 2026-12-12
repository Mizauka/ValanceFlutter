import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../features/feelings/domain/feeling_advice_engine.dart';
import '../../features/feelings/domain/feeling_correlator.dart';

part 'feelings_messages_zh_cn.dart';
part 'feelings_messages_zh_tw.dart';
part 'feelings_messages_en.dart';
part 'feelings_messages_ja.dart';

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


FeelingsMessages getFeelingsMessages(VlLocale locale) => switch (locale) {
  VlLocale.zhCN => kFeelingsZhCn,
  VlLocale.zhTW => kFeelingsZhTw,
  VlLocale.en => kFeelingsEn,
  VlLocale.ja => kFeelingsJa,
};
