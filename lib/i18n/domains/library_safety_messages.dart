import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';

class JournalCategoryCopy {
  const JournalCategoryCopy({
    required this.label,
    required this.subtitle,
    required this.points,
  });

  final String label;
  final String subtitle;
  final List<String> points;
}

/// Localized copy for Drug Library categories, Journal group safety disclaimers,
/// and Settings panel extra sections.
class LibrarySafetyMessages {
  const LibrarySafetyMessages({
    required this.sourceGeneralLabel,
    required this.sourceJournalLabel,
    required this.generalOtcCategory,
    required this.generalRxCategory,
    required this.journalShortLabels,
    required this.journalCategories,
    required this.understandContinueBtn,
    required this.cancelBtn,
    // Settings sections
    required this.colorPaletteLabel,
    required this.chartsEffectSectionLabel,
    required this.showEffectCurveTitle,
    required this.showEffectCurveDesc,
    required this.toleranceAttenuationTitle,
    required this.toleranceAttenuationDesc,
    required this.dataManagementLabel,
    required this.detailedCreditsBtnLabel,
  });

  final String sourceGeneralLabel;
  final String sourceJournalLabel;
  final String generalOtcCategory;
  final String generalRxCategory;
  final Map<JournalGroup, String> journalShortLabels;
  final Map<JournalGroup, JournalCategoryCopy> journalCategories;
  final String understandContinueBtn;
  final String cancelBtn;

  final String colorPaletteLabel;
  final String chartsEffectSectionLabel;
  final String showEffectCurveTitle;
  final String showEffectCurveDesc;
  final String toleranceAttenuationTitle;
  final String toleranceAttenuationDesc;
  final String dataManagementLabel;
  final String detailedCreditsBtnLabel;

  JournalCategoryCopy categoryCopy(JournalGroup group) =>
      journalCategories[group]!;

  String journalShortLabel(JournalGroup group) =>
      journalShortLabels[group] ?? categoryCopy(group).label;
}

const _kZhJournalCategories = <JournalGroup, JournalCategoryCopy>{
  JournalGroup.common: JournalCategoryCopy(
    label: '常规精神活性物质',
    subtitle: '咖啡因、酒精、尼古丁等日常精神活性物质。',
    points: [
      '本分类只用于个人记录与危害降低，不构成使用建议。',
      '酒精与镇静剂、阿片类合并使用可能造成致命呼吸抑制。',
      '驾驶、操作机械或孕期/哺乳期使用前请咨询专业人员。',
    ],
  ),
  JournalGroup.prescription: JournalCategoryCopy(
    label: '一般处方精神类药物',
    subtitle: '加巴喷丁类、抗抑郁药、抗精神病药等处方药物。',
    points: [
      '必须由具备处方权的医生评估、开具并随访，不可自行调整剂量。',
      '突然停药可能导致反跳、癫痫或撤药反应；请遵循医嘱减量。',
      '本数据仅作药代动力学记录，不替代处方说明书与临床监测。',
    ],
  ),
  JournalGroup.chinaClass1: JournalCategoryCopy(
    label: '一类物质',
    subtitle: '第一类精神药品参考分组；具体以最新法规为准。',
    points: [
      '本分组仅为参考，不构成法律意见；不同司法辖区、版本和个案认定可能不同。',
      '第一类精神药品通常受到严格管制，非法持有、交易或使用可能承担刑事责任。',
      '如存在依赖、过量或精神危机，请立即联系当地急救与专业机构。',
    ],
  ),
  JournalGroup.chinaClass2: JournalCategoryCopy(
    label: '二类物质',
    subtitle: '第二类精神药品参考分组；具体以最新法规为准。',
    points: [
      '本分组仅为参考，不构成法律意见；处方、携带和跨境运输均可能受限。',
      '第二类精神药品仍需凭处方使用，禁止转售、分享或自行加量。',
      '与酒精、阿片类或其他镇静剂合用会增加呼吸抑制和跌倒风险。',
    ],
  ),
  JournalGroup.blackZone: JournalCategoryCopy(
    label: '未分类',
    subtitle: '包含未分类、研究化学品及高风险物质。',
    points: [
      '本分组包含缺乏可靠人体数据、法律状态复杂或高风险的物质。',
      '不提供剂量建议、使用指导、采购渠道或法律规避建议；任何使用决定均由你自己承担。',
      '本应用不保证条目分类、法律状态、药代参数或安全性信息的完整性或准确性。',
      '如出现意识改变、胸痛、呼吸困难、抽搐或自杀念头，请立即联系急救服务。',
      '继续开启即表示你理解并自行承担全部风险。',
    ],
  ),
};

const _kJaJournalCategories = <JournalGroup, JournalCategoryCopy>{
  JournalGroup.common: JournalCategoryCopy(
    label: '一般向精神活性物質',
    subtitle: 'カフェイン、アルコール、ニコチンなど。',
    points: [
      '個人的な記録とハームリダクションのみを目的とし、使用を推奨するものではありません。',
      'アルコールと鎮静剤・オピオイドの併用は致死的な呼吸抑制を起こす可能性があります。',
      '運転・機械操作・妊娠中・授乳中は専門家に相談してください。',
    ],
  ),
  JournalGroup.prescription: JournalCategoryCopy(
    label: '一般処方向精神薬',
    subtitle: 'ガバペンチノイド、抗うつ薬、抗精神病薬など。',
    points: [
      '処方権を持つ医師の評価・処方・フォローアップが必要で、自己判断で用量を変更しないでください。',
      '急な中止は反跳・けいれん・離脱を起こすことがあります。医師の指示に従って減量してください。',
      'このデータは PK 記録用であり、添付文書や臨床モニタリングの代替ではありません。',
    ],
  ),
  JournalGroup.chinaClass1: JournalCategoryCopy(
    label: '第一類物質',
    subtitle: '第一類精神薬の参考分類です。最新法令を確認してください。',
    points: [
      '参考分類であり法的助言ではありません。地域・法令・個別判断により異なります。',
      '第一類精神薬は厳格な規制対象で、不法所持・取引・使用は刑事責任を負う場合があります。',
      '依存・過量・精神危機がある場合は地域の救急・専門機関へ連絡してください。',
    ],
  ),
  JournalGroup.chinaClass2: JournalCategoryCopy(
    label: '第二類物質',
    subtitle: '第二類精神薬の参考分類です。最新法令を確認してください。',
    points: [
      '参考分類であり法的助言ではありません。処方・携帯・越境輸送に制限があります。',
      '第二類精神薬も処方が必要で、転売・共有・自己判断の増量は禁止です。',
      'アルコール、オピオイド、他の鎮静剤との併用は呼吸抑制や転倒リスクを高めます。',
    ],
  ),
  JournalGroup.blackZone: JournalCategoryCopy(
    label: 'ブラックゾーン',
    subtitle: '未分類・研究用化学物質・高リスク物質を含みます。',
    points: [
      '信頼できる人体データが乏しい、法的地位が複雑、または高リスクな物質を含みます。',
      '用量・使用・入手・法的回避の助言は提供しません。使用の判断と責任はすべて利用者にあります。',
      '分類・法的地位・PK パラメータ・安全性情報の完全性や正確性は保証されません。',
      '意識変容、胸痛、呼吸困難、けいれん、自殺念慮がある場合は直ちに救急へ連絡してください。',
      '有効化を続けることで、上記を理解し全リスクを負うことに同意したものとみなします。',
    ],
  ),
};

const _kEnJournalCategories = <JournalGroup, JournalCategoryCopy>{
  JournalGroup.common: JournalCategoryCopy(
    label: 'General psychoactive substances',
    subtitle: 'Caffeine, alcohol, nicotine and similar everyday substances.',
    points: [
      'For personal logging and harm reduction only; not usage advice.',
      'Alcohol combined with sedatives or opioids can cause fatal respiratory depression.',
      'Consult a professional before driving, operating machinery, pregnancy or breastfeeding.',
    ],
  ),
  JournalGroup.prescription: JournalCategoryCopy(
    label: 'Prescription psychiatric medicines',
    subtitle: 'Gabapentinoids, antidepressants, antipsychotics and related prescriptions.',
    points: [
      'Requires a licensed prescriber, evaluation and follow-up; never adjust doses yourself.',
      'Abrupt discontinuation can cause rebound, seizures or withdrawal; taper under medical advice.',
      'This pharmacokinetic data does not replace the label or clinical monitoring.',
    ],
  ),
  JournalGroup.chinaClass1: JournalCategoryCopy(
    label: 'Class I substances',
    subtitle: 'Reference grouping for Class I psychotropic substances; always check current regulations.',
    points: [
      'Reference grouping only, not legal advice; rules vary by jurisdiction and date.',
      'Class I psychotropics are tightly controlled; possession, trade or use can be criminal.',
      'Contact local emergency and professional services for dependence, overdose or crisis.',
    ],
  ),
  JournalGroup.chinaClass2: JournalCategoryCopy(
    label: 'Class II substances',
    subtitle: 'Reference grouping for Class II psychotropic substances; always check current regulations.',
    points: [
      'Reference grouping only, not legal advice; prescriptions, carrying and border transport may be restricted.',
      'Class II psychotropics still require a prescription; do not resell, share or self-escalate doses.',
      'Combining with alcohol, opioids or other sedatives increases respiratory depression and fall risk.',
    ],
  ),
  JournalGroup.blackZone: JournalCategoryCopy(
    label: 'Undefined',
    subtitle: 'Contains unclassified, research-chemical and high-risk entries.',
    points: [
      'This group contains substances with limited human data, complex legal status or high risk.',
      'No dosing, usage, sourcing or legal-avoidance advice is provided; every decision and consequence is yours.',
      'Classification, legal status, PK parameters and safety information are not guaranteed complete or accurate.',
      'Seek emergency care immediately for altered consciousness, chest pain, breathing difficulty, seizures or suicidal thoughts.',
      'Enabling this group confirms that you understand and accept all risks.',
    ],
  ),
};

const _kZhShortLabels = <JournalGroup, String>{
  JournalGroup.common: '一般',
  JournalGroup.prescription: '一般处方',
  JournalGroup.chinaClass2: '二类',
  JournalGroup.chinaClass1: '一类',
  JournalGroup.blackZone: '未分类',
};

const _kEnShortLabels = <JournalGroup, String>{
  JournalGroup.common: 'General',
  JournalGroup.prescription: 'Prescription',
  JournalGroup.chinaClass2: 'Class II',
  JournalGroup.chinaClass1: 'Class I',
  JournalGroup.blackZone: 'Undefined',
};

const _kJaShortLabels = <JournalGroup, String>{
  JournalGroup.common: 'General',
  JournalGroup.prescription: 'Prescription',
  JournalGroup.chinaClass2: 'Class II',
  JournalGroup.chinaClass1: 'Class I',
  JournalGroup.blackZone: 'ブラックゾーン',
};

const Map<VlLocale, LibrarySafetyMessages> kLibrarySafetyMessages = {
  VlLocale.en: LibrarySafetyMessages(
    sourceGeneralLabel: 'General',
    sourceJournalLabel: 'Psychoactive',
    generalOtcCategory: 'General OTC & Supplements',
    generalRxCategory: 'General Prescriptions',
    journalShortLabels: _kEnShortLabels,
    journalCategories: _kEnJournalCategories,
    understandContinueBtn: 'I understand and continue',
    cancelBtn: 'Cancel',
    colorPaletteLabel: 'Color Palette',
    chartsEffectSectionLabel: 'Charts & Effect Curves',
    showEffectCurveTitle: 'Show subjective effect curve',
    showEffectCurveDesc:
        'Show subjective effect curves and status cards on Home and Day Detail views.',
    toleranceAttenuationTitle: 'Tolerance-linked effect attenuation',
    toleranceAttenuationDesc:
        'Enabled by default: shifts EC50 by 1/R(t) in the PK/PD Hill effect curve with a dashed naive baseline.',
    dataManagementLabel: 'Data management',
    detailedCreditsBtnLabel: 'Detailed Open-Source Credits',
  ),
  VlLocale.zhTW: LibrarySafetyMessages(
    sourceGeneralLabel: '一般',
    sourceJournalLabel: '精神类',
    generalOtcCategory: '一般非处方与补剂',
    generalRxCategory: '一般处方药',
    journalShortLabels: _kZhShortLabels,
    journalCategories: _kZhJournalCategories,
    understandContinueBtn: '我理解并继续',
    cancelBtn: '取消',
    colorPaletteLabel: '配色',
    chartsEffectSectionLabel: '圖表與藥效曲線',
    showEffectCurveTitle: '顯示主觀藥效曲線',
    showEffectCurveDesc: '在首頁與單日詳情中顯示精神活性物質的主觀藥效曲線與狀態卡片。',
    toleranceAttenuationTitle: '耐受聯動藥效折損',
    toleranceAttenuationDesc:
        '預設開啟：透過 EC50/R(t) 右移聯動 PK/PD Hill 主觀藥效曲線，並以淡虛線對比未耐受基準藥效。',
    dataManagementLabel: '数据管理',
    detailedCreditsBtnLabel: '詳細開源資訊',
  ),
  VlLocale.ja: LibrarySafetyMessages(
    sourceGeneralLabel: '一般',
    sourceJournalLabel: '精神',
    generalOtcCategory: '一般OTC・サプリメント',
    generalRxCategory: '一般処方薬',
    journalShortLabels: _kJaShortLabels,
    journalCategories: _kJaJournalCategories,
    understandContinueBtn: '理解して続行',
    cancelBtn: 'キャンセル',
    colorPaletteLabel: 'カラーパレット',
    chartsEffectSectionLabel: 'チャートと薬効曲線',
    showEffectCurveTitle: '主観薬効曲線を表示',
    showEffectCurveDesc: 'ホームと日別詳細に向精神性物質の主観薬効曲線と状態カードを表示します。',
    toleranceAttenuationTitle: '耐性連動の薬効減衰',
    toleranceAttenuationDesc:
        'デフォルト有効：EC50/R(t) のシフトにより PK/PD Hill 主観薬効曲線へ連動し、点線で基準薬効を比較表示します。',
    dataManagementLabel: 'データ管理',
    detailedCreditsBtnLabel: '詳細なオープンソース情報',
  ),
  VlLocale.zhCN: LibrarySafetyMessages(
    sourceGeneralLabel: '一般',
    sourceJournalLabel: '精神类',
    generalOtcCategory: '一般非处方与补剂',
    generalRxCategory: '一般处方药',
    journalShortLabels: _kZhShortLabels,
    journalCategories: _kZhJournalCategories,
    understandContinueBtn: '我理解并继续',
    cancelBtn: '取消',
    colorPaletteLabel: '配色',
    chartsEffectSectionLabel: '图表与药效曲线',
    showEffectCurveTitle: '展示主观药效曲线',
    showEffectCurveDesc: '在首页和单日详情中展示精神活性物质的主观药效曲线与状态卡片。',
    toleranceAttenuationTitle: '耐受联动药效折损',
    toleranceAttenuationDesc:
        '默认开启：通过 EC50/R(t) 右移联动 PK/PD Hill 主观药效曲线，并以淡虚线对比未耐受基准药效。',
    dataManagementLabel: '数据管理',
    detailedCreditsBtnLabel: '详细开源信息',
  ),
};

LibrarySafetyMessages getLibrarySafetyMessages(VlLocale locale) =>
    kLibrarySafetyMessages[locale] ?? kLibrarySafetyMessages[VlLocale.zhCN]!;
