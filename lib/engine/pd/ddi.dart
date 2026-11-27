import '../types.dart';
import '../units.dart';

enum DoseSeverityTier { light, common, strong, danger }

class DosageTiers {
  const DosageTiers({
    required this.unit,
    required this.light,
    required this.common,
    required this.strong,
    required this.danger,
    this.estimated = false,
  });

  final String unit;
  final double light;
  final double common;
  final double strong;
  final double danger;
  final bool estimated;
}

class DoseSeverityEvaluation {
  const DoseSeverityEvaluation({
    required this.tier,
    required this.dots,
    required this.dangerRatio,
    required this.color,
    required this.tiers,
  });

  final DoseSeverityTier tier;
  final int dots;
  final double dangerRatio;
  final String color;
  final DosageTiers tiers;
}

const Map<DoseSeverityTier, String> kDoseTierColors = {
  DoseSeverityTier.light: '#16A34A',
  DoseSeverityTier.common: '#0284C7',
  DoseSeverityTier.strong: '#D97706',
  DoseSeverityTier.danger: '#DC2626',
};

const Map<String, DosageTiers> _kCuratedDosageTiers = {
  'journal_dextromethorphan': DosageTiers(unit: 'mg', light: 100, common: 200, strong: 400, danger: 700),
  'journal_caffeine': DosageTiers(unit: 'mg', light: 50, common: 100, strong: 250, danger: 400),
  'journal_alcohol': DosageTiers(unit: 'g', light: 14, common: 28, strong: 56, danger: 85),
  'journal_ketamine': DosageTiers(unit: 'mg', light: 30, common: 75, strong: 150, danger: 250),
  'journal_lsd': DosageTiers(unit: 'µg', light: 50, common: 100, strong: 200, danger: 350),
  'journal_mdma': DosageTiers(unit: 'mg', light: 60, common: 100, strong: 150, danger: 200),
  'journal_mda': DosageTiers(unit: 'mg', light: 50, common: 80, strong: 120, danger: 160),
  'journal_amphetamine': DosageTiers(unit: 'mg', light: 10, common: 20, strong: 40, danger: 65),
  'journal_dexedrine': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 50),
  'journal_vyvanse': DosageTiers(unit: 'mg', light: 20, common: 40, strong: 70, danger: 100),
  'journal_methamphetamine': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 50),
  'journal_cocaine': DosageTiers(unit: 'mg', light: 20, common: 50, strong: 90, danger: 140),
  'journal_methylphenidate': DosageTiers(unit: 'mg', light: 10, common: 20, strong: 40, danger: 60),
  'journal_modafinil': DosageTiers(unit: 'mg', light: 50, common: 150, strong: 300, danger: 450),
  'journal_codeine': DosageTiers(unit: 'mg', light: 30, common: 90, strong: 180, danger: 270),
  'journal_morphine': DosageTiers(unit: 'mg', light: 10, common: 25, strong: 50, danger: 80),
  'journal_oxycodone': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 45),
  'journal_hydrocodone': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 50),
  'journal_tramadol': DosageTiers(unit: 'mg', light: 50, common: 150, strong: 250, danger: 350),
  'journal_methadone': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 45),
  'journal_heroin': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 45),
  'journal_kratom': DosageTiers(unit: 'g', light: 2, common: 4, strong: 7, danger: 10),
  'journal_alprazolam': DosageTiers(unit: 'mg', light: 0.25, common: 0.75, strong: 1.5, danger: 2.5),
  'journal_clonazepam': DosageTiers(unit: 'mg', light: 0.25, common: 0.75, strong: 1.5, danger: 3),
  'journal_diazepam': DosageTiers(unit: 'mg', light: 5, common: 10, strong: 25, danger: 40),
  'journal_lorazepam': DosageTiers(unit: 'mg', light: 0.5, common: 1.5, strong: 3, danger: 5),
  'journal_oxazepam': DosageTiers(unit: 'mg', light: 10, common: 25, strong: 45, danger: 75),
  'journal_clonazolam': DosageTiers(unit: 'µg', light: 100, common: 250, strong: 500, danger: 800),
  'journal_zolpidem': DosageTiers(unit: 'mg', light: 5, common: 10, strong: 20, danger: 30),
  'journal_zopiclone': DosageTiers(unit: 'mg', light: 3.75, common: 7.5, strong: 15, danger: 22.5),
  'journal_pregabalin': DosageTiers(unit: 'mg', light: 150, common: 300, strong: 600, danger: 900),
  'journal_ghb': DosageTiers(unit: 'g', light: 1, common: 2, strong: 3, danger: 4),
  'journal_gbl': DosageTiers(unit: 'mL', light: 0.5, common: 1.2, strong: 2, danger: 2.8),
  'journal_diphenhydramine': DosageTiers(unit: 'mg', light: 50, common: 150, strong: 300, danger: 500),
  'journal_nicotine': DosageTiers(unit: 'mg', light: 1, common: 2, strong: 4, danger: 8),
  'journal_cannabis': DosageTiers(unit: 'mg', light: 5, common: 15, strong: 30, danger: 60),
  'journal_2c_b': DosageTiers(unit: 'mg', light: 10, common: 20, strong: 30, danger: 45),
  'journal_2c_e': DosageTiers(unit: 'mg', light: 8, common: 15, strong: 22, danger: 30),
  'journal_mushrooms': DosageTiers(unit: 'g', light: 1, common: 2.5, strong: 4, danger: 6),
  'journal_dmt': DosageTiers(unit: 'mg', light: 10, common: 25, strong: 45, danger: 70),
  'journal_4_aco_dmt': DosageTiers(unit: 'mg', light: 10, common: 20, strong: 35, danger: 50),
  'journal_4_ho_met': DosageTiers(unit: 'mg', light: 10, common: 20, strong: 30, danger: 45),
  'journal_3_meo_pcp': DosageTiers(unit: 'mg', light: 3, common: 8, strong: 14, danger: 20),
  'journal_mescaline': DosageTiers(unit: 'mg', light: 150, common: 300, strong: 500, danger: 700),
  'journal_25i_nbome': DosageTiers(unit: 'µg', light: 250, common: 500, strong: 800, danger: 1200),
  'journal_25c_nbome': DosageTiers(unit: 'µg', light: 200, common: 400, strong: 700, danger: 1000),
  'journal_doc': DosageTiers(unit: 'mg', light: 1, common: 2.5, strong: 4, danger: 6),
  'journal_dom': DosageTiers(unit: 'mg', light: 2.5, common: 5, strong: 8, danger: 12),
};

const Map<String, double> _kCategoryDefaultCommonMg = {
  'Stimulant': 25,
  'Depressant': 15,
  'Opioid': 20,
  'Dissociative': 60,
  'Psychedelic': 20,
  'Empathogen': 80,
  'Cannabinoid': 15,
  'Nootropic': 100,
  'Endocrine': 2,
};

double _toPrecision3(double v) => double.parse(v.toStringAsPrecision(3));

DosageTiers? getDosageTiers(DrugRecord? drug, [String? route]) {
  if (drug == null) return null;
  final curated = _kCuratedDosageTiers[drug.drugId];
  if (curated != null) {
    final r = (route ?? '').toLowerCase();
    final scale = r == 'intravenous'
        ? 0.5
        : (r == 'insufflated' ||
                r == 'rectal' ||
                r == 'smoked' ||
                r == 'vaporized')
            ? 0.75
            : 1.0;
    if (scale == 1.0) return curated;
    return DosageTiers(
      unit: curated.unit,
      light: _toPrecision3(curated.light * scale),
      common: _toPrecision3(curated.common * scale),
      strong: _toPrecision3(curated.strong * scale),
      danger: _toPrecision3(curated.danger * scale),
    );
  }

  RouteInfo? matchedRoute;
  if (route != null) {
    final rl = route.toLowerCase();
    for (final r in drug.routes) {
      if (r.route.toLowerCase() == rl) {
        matchedRoute = r;
        break;
      }
    }
  } else if (drug.routes.isNotEmpty) {
    matchedRoute = drug.routes.first;
  }
  final unit = matchedRoute?.unit ??
      (drug.doseUnit.isNotEmpty ? drug.doseUnit : 'mg');
  final density = drug.parameters['density_g_per_ml'] ?? 1.0;

  double commonDisplay;
  final cm = drug.parameters['common_dose_mg'];
  if (cm != null && cm > 0) {
    commonDisplay = mgToDoseUnit(cm, unit, densityGPerMl: density);
  } else {
    final unitLower = unit.toLowerCase().replaceAll('μ', 'µ');
    if (unitLower == 'µg' || unitLower == 'ug' || unitLower == 'mcg') {
      commonDisplay = 150;
    } else if (unitLower == 'g') {
      commonDisplay = 3;
    } else if (unitLower == 'ml') {
      commonDisplay = 1.5;
    } else {
      commonDisplay = _kCategoryDefaultCommonMg[drug.category ?? ''] ?? 30;
    }
  }

  return DosageTiers(
    unit: unit,
    light: _toPrecision3(commonDisplay * 0.5),
    common: _toPrecision3(commonDisplay),
    strong: _toPrecision3(commonDisplay * 1.75),
    danger: _toPrecision3(commonDisplay * 2.5),
    estimated: true,
  );
}

DoseSeverityEvaluation evaluateDoseSeverity(
  double doseInTierUnit,
  DosageTiers tiers,
) {
  final amt = doseInTierUnit.isFinite && doseInTierUnit > 0 ? doseInTierUnit : 0.0;
  final dangerRatio = tiers.danger > 0 ? amt / tiers.danger : 0.0;

  if (amt >= tiers.danger) {
    final dots = (dangerRatio * 4).round().clamp(4, 999);
    return DoseSeverityEvaluation(
      tier: DoseSeverityTier.danger,
      dots: dots,
      dangerRatio: dangerRatio,
      color: kDoseTierColors[DoseSeverityTier.danger]!,
      tiers: tiers,
    );
  }
  if (amt >= tiers.strong) {
    return DoseSeverityEvaluation(
      tier: DoseSeverityTier.strong,
      dots: 3,
      dangerRatio: dangerRatio,
      color: kDoseTierColors[DoseSeverityTier.strong]!,
      tiers: tiers,
    );
  }
  if (amt >= tiers.common) {
    return DoseSeverityEvaluation(
      tier: DoseSeverityTier.common,
      dots: 2,
      dangerRatio: dangerRatio,
      color: kDoseTierColors[DoseSeverityTier.common]!,
      tiers: tiers,
    );
  }
  return DoseSeverityEvaluation(
    tier: DoseSeverityTier.light,
    dots: 1,
    dangerRatio: dangerRatio,
    color: kDoseTierColors[DoseSeverityTier.light]!,
    tiers: tiers,
  );
}

enum DdiSeverity { danger, unsafe, caution, synergy, lowRisk }

enum DdiClassId {
  opioid,
  benzodiazepine,
  alcoholGhb,
  dxm,
  dissociative,
  stimulant,
  mdmaEmpathogen,
  psychedelic,
  cannabis,
  tramadol,
  maoi,
  ssri,
  caffeine,
  hrtEndocrine,
}

class DdiClassInfo {
  const DdiClassInfo({
    required this.id,
    required this.zh,
    required this.en,
    required this.examples,
  });

  final DdiClassId id;
  final String zh;
  final String en;
  final String examples;
}

class DdiInteraction {
  const DdiInteraction({
    required this.a,
    required this.b,
    required this.severity,
    required this.zhSummary,
    required this.enSummary,
  });

  final DdiClassId a;
  final DdiClassId b;
  final DdiSeverity severity;
  final String zhSummary;
  final String enSummary;
}

class ActiveDdiWarning {
  const ActiveDdiWarning({
    required this.id,
    required this.drugAId,
    required this.drugBId,
    required this.drugAName,
    required this.drugBName,
    required this.classA,
    required this.classB,
    required this.severity,
    required this.zhSummary,
    required this.enSummary,
  });

  final String id;
  final String drugAId;
  final String drugBId;
  final String drugAName;
  final String drugBName;
  final DdiClassId classA;
  final DdiClassId classB;
  final DdiSeverity severity;
  final String zhSummary;
  final String enSummary;
}

const List<DdiClassInfo> kDdiClasses = [
  DdiClassInfo(id: DdiClassId.opioid, zh: '阿片类', en: 'Opioids', examples: '可待因 · 吗啡 · 羟考酮 · 美沙酮'),
  DdiClassInfo(id: DdiClassId.benzodiazepine, zh: '苯二氮䓬 / 镇静助眠', en: 'Benzodiazepines / Z-drugs', examples: '阿普唑仑 · 地西泮 · 奥沙西泮 · 唑吡坦'),
  DdiClassInfo(id: DdiClassId.alcoholGhb, zh: '酒精 / GHB / 中枢抑制剂', en: 'Alcohol / GHB / Depressants', examples: '乙醇 · GHB · GBL · 普瑞巴林'),
  DdiClassInfo(id: DdiClassId.dxm, zh: '右美沙芬 (DXM)', en: 'DXM', examples: '右美沙芬（具强血清素再摄取抑制）'),
  DdiClassInfo(id: DdiClassId.dissociative, zh: '其他解离剂', en: 'Dissociatives', examples: '氯胺酮 · 3-MeO-PCP · 笑气'),
  DdiClassInfo(id: DdiClassId.stimulant, zh: '兴奋剂', en: 'Stimulants', examples: '苯丙胺 · 哌甲酯 · 可卡因 · 莫达非尼'),
  DdiClassInfo(id: DdiClassId.mdmaEmpathogen, zh: 'MDMA / 共情剂', en: 'MDMA / Empathogens', examples: 'MDMA · MDA · 4-FA · Methylone'),
  DdiClassInfo(id: DdiClassId.psychedelic, zh: '致幻剂', en: 'Psychedelics', examples: 'LSD · 蘑菇 · DMT · 2C-B · 麦司卡林'),
  DdiClassInfo(id: DdiClassId.cannabis, zh: '大麻类', en: 'Cannabis', examples: 'THC · 大麻提取物'),
  DdiClassInfo(id: DdiClassId.tramadol, zh: '曲马多', en: 'Tramadol', examples: '曲马多（阿片 + SNRI 降癫痫阈值）'),
  DdiClassInfo(id: DdiClassId.maoi, zh: '单胺氧化酶抑制剂 (MAOI)', en: 'MAOIs', examples: '司来吉兰 · 吗氯贝胺 · 骆驼蓬碱'),
  DdiClassInfo(id: DdiClassId.ssri, zh: 'SSRI / 血清素能抗抑郁药', en: 'SSRIs / SNRIs', examples: '氟西汀 · 舍曲林 · 文拉法辛'),
  DdiClassInfo(id: DdiClassId.caffeine, zh: '咖啡因', en: 'Caffeine', examples: '咖啡因 · 能量饮料'),
  DdiClassInfo(id: DdiClassId.hrtEndocrine, zh: 'HRT / 内分泌激素', en: 'HRT / Endocrine', examples: '雌二醇 · 睾酮 · 醋酸环丙孕酮 · 螺内酯'),
];

const List<DdiInteraction> kDdiInteractions = [
  DdiInteraction(a: DdiClassId.opioid, b: DdiClassId.benzodiazepine, severity: DdiSeverity.danger, zhSummary: '严重协同抑制呼吸中枢，极易导致意识丧失与致命性呼吸暂停。', enSummary: 'Severe synergistic respiratory depression; high risk of fatal overdose and coma.'),
  DdiInteraction(a: DdiClassId.opioid, b: DdiClassId.alcoholGhb, severity: DdiSeverity.danger, zhSummary: '中枢与呼吸抑制剧烈叠加，呕吐误吸与呼吸骤停风险极高。', enSummary: 'Compounding CNS and respiratory depression; high risk of aspiration and fatal respiratory arrest.'),
  DdiInteraction(a: DdiClassId.benzodiazepine, b: DdiClassId.alcoholGhb, severity: DdiSeverity.danger, zhSummary: 'GABA 能抑制叠加可引发断片、呼吸抑制与不可预测昏迷。', enSummary: 'Synergistic GABAergic sedation leading to blackouts, respiratory depression, and coma.'),
  DdiInteraction(a: DdiClassId.opioid, b: DdiClassId.dxm, severity: DdiSeverity.danger, zhSummary: '呼吸抑制叠加，且部分阿片类与 DXM 合用存在血清素综合征与心律风险。', enSummary: 'Compounding CNS/respiratory depression plus serotonergic risk with certain opioids.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.mdmaEmpathogen, severity: DdiSeverity.danger, zhSummary: '极高风险诱发致命性血清素综合征（高热、肌阵挛、高血压危象）。', enSummary: 'High risk of life-threatening serotonin syndrome (hyperthermia, clonus, hypertensive crisis).'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.maoi, severity: DdiSeverity.danger, zhSummary: '禁忌联用：可能迅速诱发致命性血清素综合征与高血压危象。', enSummary: 'Contraindicated: high risk of fatal serotonin syndrome and hypertensive crisis.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.ssri, severity: DdiSeverity.danger, zhSummary: '双重血清素再摄取抑制且 CYP2D6 代谢受阻，极易诱发血清素综合征。', enSummary: 'Dual serotonin reuptake inhibition plus CYP2D6 blockade; high risk of serotonin syndrome.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.tramadol, severity: DdiSeverity.danger, zhSummary: '同时增加血清素综合征与癫痫发作风险，属于高危禁忌组合。', enSummary: 'Severe risk of both serotonin syndrome and lowered seizure threshold.'),
  DdiInteraction(a: DdiClassId.mdmaEmpathogen, b: DdiClassId.maoi, severity: DdiSeverity.danger, zhSummary: '禁忌联用：可引起致命性血清素风暴与极度高热。', enSummary: 'Contraindicated: severe risk of fatal serotonin toxicity and hyperthermia.'),
  DdiInteraction(a: DdiClassId.stimulant, b: DdiClassId.maoi, severity: DdiSeverity.danger, zhSummary: '儿茶酚胺剧烈蓄积，易诱发高血压危象、脑出血与心律失常。', enSummary: 'Dangerous catecholamine buildup causing hypertensive crisis and arrhythmia.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.maoi, severity: DdiSeverity.danger, zhSummary: '高危诱发血清素综合征与癫痫大发作。', enSummary: 'High risk of serotonin syndrome and generalized seizures.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.benzodiazepine, severity: DdiSeverity.danger, zhSummary: '曲马多的阿片活性与苯二氮䓬叠加引发呼吸抑制与昏迷。', enSummary: 'Compounding CNS and respiratory depression from opioid + benzodiazepine synergy.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.alcoholGhb, severity: DdiSeverity.danger, zhSummary: '呼吸抑制叠加并显著增加意识丧失及抽搐风险。', enSummary: 'Severe respiratory depression and increased risk of unconsciousness or seizures.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.stimulant, severity: DdiSeverity.danger, zhSummary: '二者均显著降低癫痫阈值，合用极易引发惊厥与心血管过载。', enSummary: 'Both lower seizure threshold; combined use sharply elevates seizure and cardiac risk.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.mdmaEmpathogen, severity: DdiSeverity.danger, zhSummary: '同时触发血清素毒性与癫痫发作风险。', enSummary: 'High risk of serotonin syndrome and seizures.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.ssri, severity: DdiSeverity.danger, zhSummary: '血清素能叠加并降低癫痫阈值，应严格避免。', enSummary: 'Serotonergic overload and increased seizure risk.'),
  DdiInteraction(a: DdiClassId.opioid, b: DdiClassId.dissociative, severity: DdiSeverity.danger, zhSummary: '严重镇静与呼吸抑制叠加，高剂量解离时误吸风险极高。', enSummary: 'High risk of respiratory depression and vomiting/aspiration while immobilized.'),
  DdiInteraction(a: DdiClassId.alcoholGhb, b: DdiClassId.dissociative, severity: DdiSeverity.danger, zhSummary: '共济失调、剧烈呕吐与意识丧失叠加，存在窒息风险。', enSummary: 'Severe ataxia, nausea, vomiting, and loss of consciousness with aspiration danger.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.alcoholGhb, severity: DdiSeverity.unsafe, zhSummary: '加重中枢抑制、呼吸减慢与剧烈恶心呕吐，存在误吸危险。', enSummary: 'Increased CNS/respiratory depression and heavy nausea/vomiting with aspiration risk.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.benzodiazepine, severity: DdiSeverity.unsafe, zhSummary: '镇静与呼吸抑制叠加，可能引起意识模糊和低通气。', enSummary: 'Compounding sedation and respiratory depression.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.stimulant, severity: DdiSeverity.unsafe, zhSummary: '心率与血压显著飙升，增加焦虑、恐慌与心血管负担。', enSummary: 'Marked tachycardia, hypertension, and cardiovascular strain.'),
  DdiInteraction(a: DdiClassId.opioid, b: DdiClassId.stimulant, severity: DdiSeverity.unsafe, zhSummary: '兴奋剂掩盖阿片镇静易导致过量补服，待兴奋剂消退后突发呼吸抑制。', enSummary: 'Stimulant masks opioid sedation, increasing overdose risk once the stimulant wears off.'),
  DdiInteraction(a: DdiClassId.tramadol, b: DdiClassId.psychedelic, severity: DdiSeverity.unsafe, zhSummary: '曲马多显著降低癫痫阈值，与致幻剂合用存在抽搐和谵妄风险。', enSummary: 'Tramadol lowers seizure threshold and may precipitate seizures with psychedelics.'),
  DdiInteraction(a: DdiClassId.alcoholGhb, b: DdiClassId.stimulant, severity: DdiSeverity.unsafe, zhSummary: '兴奋剂掩盖醉酒感易致过量饮酒；可卡因与乙醇可生成高心脏毒性的古柯乙烯。', enSummary: 'Masks intoxication leading to over-drinking; cocaine + alcohol forms cardiotoxic cocaethylene.'),
  DdiInteraction(a: DdiClassId.stimulant, b: DdiClassId.mdmaEmpathogen, severity: DdiSeverity.unsafe, zhSummary: '叠加交感兴奋，显著升高体温、心率与神经毒性风险。', enSummary: 'Compounding hyperthermia, tachycardia, and neurotoxicity risk.'),
  DdiInteraction(a: DdiClassId.benzodiazepine, b: DdiClassId.dissociative, severity: DdiSeverity.unsafe, zhSummary: '双重镇静易造成深度意识丧失、记忆缺失与气道保护减弱。', enSummary: 'Increased sedation, amnesia, and impaired airway protection.'),
  DdiInteraction(a: DdiClassId.psychedelic, b: DdiClassId.cannabis, severity: DdiSeverity.caution, zhSummary: '大麻可不可预测地剧烈放大致幻强度，易诱发焦虑、思维循环与惊恐。', enSummary: 'Unpredictably intensifies psychedelic effects; frequent trigger for anxiety or thought loops.'),
  DdiInteraction(a: DdiClassId.psychedelic, b: DdiClassId.stimulant, severity: DdiSeverity.caution, zhSummary: '易引发心悸、紧张、偏执与思维循环。', enSummary: 'Increases risk of tachycardia, anxiety, paranoia, and thought loops.'),
  DdiInteraction(a: DdiClassId.mdmaEmpathogen, b: DdiClassId.alcoholGhb, severity: DdiSeverity.caution, zhSummary: '加重脱水、体温调节紊乱与肝脏负担，且削弱体验清晰度。', enSummary: 'Worsens dehydration, thermoregulation stress, and liver load.'),
  DdiInteraction(a: DdiClassId.mdmaEmpathogen, b: DdiClassId.ssri, severity: DdiSeverity.caution, zhSummary: 'SSRI 会大幅钝化 MDMA 效应，切勿因此盲目加量以免引发毒性。', enSummary: 'SSRIs strongly blunt MDMA effects; do not escalate dose to compensate.'),
  DdiInteraction(a: DdiClassId.stimulant, b: DdiClassId.caffeine, severity: DdiSeverity.caution, zhSummary: '叠加交感刺激，增加心悸、手抖、血压升高与焦虑失眠。', enSummary: 'Additive sympathetic stimulation causing palpitations, jitters, and anxiety.'),
  DdiInteraction(a: DdiClassId.dxm, b: DdiClassId.dissociative, severity: DdiSeverity.caution, zhSummary: '解离强度剧烈叠加，易出现时间感丧失、运动障碍与定向迷失。', enSummary: 'Intense potentiation of dissociation, motor impairment, and disorientation.'),
  DdiInteraction(a: DdiClassId.hrtEndocrine, b: DdiClassId.alcoholGhb, severity: DdiSeverity.caution, zhSummary: '长期或过量饮酒增加口服雌激素/抗雄药物的肝脏首过代谢负担。', enSummary: 'Heavy alcohol increases hepatic workload alongside oral estrogens or antiandrogens.'),
  DdiInteraction(a: DdiClassId.hrtEndocrine, b: DdiClassId.stimulant, severity: DdiSeverity.caution, zhSummary: '注意心率血压变化；大剂量口服雌激素合并血管收缩/吸烟因素需留意血栓风险。', enSummary: 'Monitor blood pressure and heart rate; watch thrombotic risk factors with oral estrogen.'),
  DdiInteraction(a: DdiClassId.psychedelic, b: DdiClassId.mdmaEmpathogen, severity: DdiSeverity.synergy, zhSummary: '强烈协同增效（Candy/Hippie Flip），建议将双方剂量均降至常规以下并注意补水降温。', enSummary: 'Strong synergy; reduce both doses below standalone levels and monitor hydration/temperature.'),
  DdiInteraction(a: DdiClassId.psychedelic, b: DdiClassId.dissociative, severity: DdiSeverity.synergy, zhSummary: '高度协同并显著改变空间与自我感知，注意环境安全与低剂量起始。', enSummary: 'Strong synergy altering perception and motor control; start low in a safe setting.'),
  DdiInteraction(a: DdiClassId.cannabis, b: DdiClassId.dissociative, severity: DdiSeverity.synergy, zhSummary: '放大解离与晕眩感，低耐受者需防范心慌与恶心。', enSummary: 'Potentiates dissociation and dizziness; watch for anxiety or nausea.'),
  DdiInteraction(a: DdiClassId.psychedelic, b: DdiClassId.benzodiazepine, severity: DdiSeverity.lowRisk, zhSummary: '苯二氮䓬会显著减弱致幻与焦虑（临床常用于急性镇静），避免高剂量叠加。', enSummary: 'Benzodiazepines markedly dampen psychedelic intensity and anxiety.'),
];

const Map<String, DdiClassId> _kSpecificDrugClass = {
  'journal_dextromethorphan': DdiClassId.dxm,
  'journal_tramadol': DdiClassId.tramadol,
  'journal_caffeine': DdiClassId.caffeine,
  'journal_alcohol': DdiClassId.alcoholGhb,
  'journal_ghb': DdiClassId.alcoholGhb,
  'journal_gbl': DdiClassId.alcoholGhb,
  'journal_pregabalin': DdiClassId.alcoholGhb,
  'journal_diphenhydramine': DdiClassId.alcoholGhb,
  'journal_mdma': DdiClassId.mdmaEmpathogen,
  'journal_mda': DdiClassId.mdmaEmpathogen,
  'journal_4_fa': DdiClassId.mdmaEmpathogen,
  'journal_methylone': DdiClassId.mdmaEmpathogen,
  'journal_cannabis': DdiClassId.cannabis,
  'journal_ab_fubinaca': DdiClassId.cannabis,
  'journal_alprazolam': DdiClassId.benzodiazepine,
  'journal_clonazepam': DdiClassId.benzodiazepine,
  'journal_clonazolam': DdiClassId.benzodiazepine,
  'journal_diazepam': DdiClassId.benzodiazepine,
  'journal_lorazepam': DdiClassId.benzodiazepine,
  'journal_oxazepam': DdiClassId.benzodiazepine,
  'journal_zolpidem': DdiClassId.benzodiazepine,
  'journal_zopiclone': DdiClassId.benzodiazepine,
};

DdiClassId? classifyDrugDdiGroup(DrugRecord? drug) {
  if (drug == null) return null;
  if (drug.source == DrugSource.hrt || drug.category == 'Endocrine') {
    return DdiClassId.hrtEndocrine;
  }
  final spec = _kSpecificDrugClass[drug.drugId];
  if (spec != null) return spec;

  final blob = [
    drug.drugId,
    drug.name,
    drug.zhName ?? '',
    ...drug.aliases,
    ...drug.tags,
  ].join(' ').toLowerCase();

  if (RegExp(r'\bdxm\b|dextromethorphan|右美沙芬').hasMatch(blob)) {
    return DdiClassId.dxm;
  }
  if (RegExp(r'tramadol|曲马多|曲馬多').hasMatch(blob)) {
    return DdiClassId.tramadol;
  }
  if (RegExp(r'caffeine|咖啡因').hasMatch(blob)) return DdiClassId.caffeine;
  if (RegExp(r'maoi|selegiline|moclobemide|harmine|harmaline|单胺氧化酶')
      .hasMatch(blob)) {
    return DdiClassId.maoi;
  }
  if (RegExp(r'ssri|snri|fluoxetine|sertraline|escitalopram|paroxetine|venlafaxine|氟西汀|舍曲林|帕罗西汀|文拉法辛')
      .hasMatch(blob)) {
    return DdiClassId.ssri;
  }
  if (RegExp(r'zolam|zepam|zolpidem|zopiclone|benzo|唑仑|唑侖|西泮|佐沛眠|佐匹克隆')
      .hasMatch(blob)) {
    return DdiClassId.benzodiazepine;
  }
  if (RegExp(r'alcohol|ethanol|ghb|gbl|pregabalin|gabapentin|酒精|乙醇|普瑞巴林')
      .hasMatch(blob)) {
    return DdiClassId.alcoholGhb;
  }
  if (RegExp(r'mdma|mda|methylone|4-fa|empathogen|摇头丸').hasMatch(blob)) {
    return DdiClassId.mdmaEmpathogen;
  }
  if (RegExp(r'cannabis|thc|cbd|fubinaca|大麻').hasMatch(blob)) {
    return DdiClassId.cannabis;
  }

  return switch (drug.category) {
    'Opioid' => DdiClassId.opioid,
    'Dissociative' => DdiClassId.dissociative,
    'Stimulant' => DdiClassId.stimulant,
    'Empathogen' => DdiClassId.mdmaEmpathogen,
    'Psychedelic' => DdiClassId.psychedelic,
    'Cannabinoid' => DdiClassId.cannabis,
    'Depressant' => DdiClassId.alcoholGhb,
    _ => null,
  };
}

DdiInteraction? lookupClassInteraction(DdiClassId a, DdiClassId b) {
  if (a == b) return null;
  for (final item in kDdiInteractions) {
    if ((item.a == a && item.b == b) || (item.a == b && item.b == a)) {
      return item;
    }
  }
  return null;
}

const Map<DdiSeverity, int> _kSeverityRank = {
  DdiSeverity.danger: 4,
  DdiSeverity.unsafe: 3,
  DdiSeverity.caution: 2,
  DdiSeverity.synergy: 1,
  DdiSeverity.lowRisk: 0,
};

List<ActiveDdiWarning> evaluateActiveInteractions(
  List<DoseRecord> doses,
  DrugRecord? Function(String drugId) getDrug, {
  double? nowH,
  double windowHours = 24,
}) {
  final refNowH =
      nowH ?? (DateTime.now().millisecondsSinceEpoch / 3600000.0);
  final activeDrugMap = <String, ({DrugRecord drug, DdiClassId ddiClass})>{};

  for (final d in doses) {
    if ((refNowH - d.timestamp).abs() > windowHours) continue;
    if (activeDrugMap.containsKey(d.drugId)) continue;
    final drug = getDrug(d.drugId);
    if (drug == null) continue;
    final ddiClass = classifyDrugDdiGroup(drug);
    if (ddiClass == null) continue;
    activeDrugMap[d.drugId] = (drug: drug, ddiClass: ddiClass);
  }

  final list = activeDrugMap.values.toList();
  final warnings = <ActiveDdiWarning>[];
  final seenPairs = <String>{};

  for (var i = 0; i < list.length; i++) {
    for (var j = i + 1; j < list.length; j++) {
      final itemA = list[i];
      final itemB = list[j];
      final hit = lookupClassInteraction(itemA.ddiClass, itemB.ddiClass);
      if (hit == null || hit.severity == DdiSeverity.lowRisk) continue;
      final ids = [itemA.drug.drugId, itemB.drug.drugId]..sort();
      final pairKey = ids.join('::');
      if (!seenPairs.add(pairKey)) continue;
      warnings.add(
        ActiveDdiWarning(
          id: pairKey,
          drugAId: itemA.drug.drugId,
          drugBId: itemB.drug.drugId,
          drugAName: (itemA.drug.zhName?.isNotEmpty == true)
              ? itemA.drug.zhName!
              : itemA.drug.name,
          drugBName: (itemB.drug.zhName?.isNotEmpty == true)
              ? itemB.drug.zhName!
              : itemB.drug.name,
          classA: itemA.ddiClass,
          classB: itemB.ddiClass,
          severity: hit.severity,
          zhSummary: hit.zhSummary,
          enSummary: hit.enSummary,
        ),
      );
    }
  }

  warnings.sort(
    (a, b) => _kSeverityRank[b.severity]!.compareTo(_kSeverityRank[a.severity]!),
  );
  return warnings;
}
