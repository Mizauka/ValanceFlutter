import 'dart:math' as math;

import '../types.dart';
import '../units.dart';
import 'effect_curve.dart';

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
  'journal_dextromethorphan': DosageTiers(
    unit: 'mg',
    light: 100,
    common: 200,
    strong: 400,
    danger: 700,
  ),
  'journal_caffeine': DosageTiers(
    unit: 'mg',
    light: 50,
    common: 100,
    strong: 250,
    danger: 400,
  ),
  'journal_alcohol': DosageTiers(
    unit: 'g',
    light: 14,
    common: 28,
    strong: 56,
    danger: 85,
  ),
  'journal_ketamine': DosageTiers(
    unit: 'mg',
    light: 30,
    common: 75,
    strong: 150,
    danger: 250,
  ),
  'journal_lsd': DosageTiers(
    unit: 'µg',
    light: 50,
    common: 100,
    strong: 200,
    danger: 350,
  ),
  'journal_mdma': DosageTiers(
    unit: 'mg',
    light: 60,
    common: 100,
    strong: 150,
    danger: 200,
  ),
  'journal_mda': DosageTiers(
    unit: 'mg',
    light: 50,
    common: 80,
    strong: 120,
    danger: 160,
  ),
  'journal_amphetamine': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 20,
    strong: 40,
    danger: 65,
  ),
  'journal_dexedrine': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 50,
  ),
  'journal_vyvanse': DosageTiers(
    unit: 'mg',
    light: 20,
    common: 40,
    strong: 70,
    danger: 100,
  ),
  'journal_methamphetamine': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 50,
  ),
  'journal_cocaine': DosageTiers(
    unit: 'mg',
    light: 20,
    common: 50,
    strong: 90,
    danger: 140,
  ),
  'journal_methylphenidate': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 20,
    strong: 40,
    danger: 60,
  ),
  'journal_modafinil': DosageTiers(
    unit: 'mg',
    light: 50,
    common: 150,
    strong: 300,
    danger: 450,
  ),
  'journal_codeine': DosageTiers(
    unit: 'mg',
    light: 30,
    common: 90,
    strong: 180,
    danger: 270,
  ),
  'journal_morphine': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 25,
    strong: 50,
    danger: 80,
  ),
  'journal_oxycodone': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 45,
  ),
  'journal_hydrocodone': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 50,
  ),
  'journal_tramadol': DosageTiers(
    unit: 'mg',
    light: 50,
    common: 150,
    strong: 250,
    danger: 350,
  ),
  'journal_methadone': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 45,
  ),
  'journal_heroin': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 45,
  ),
  'journal_kratom': DosageTiers(
    unit: 'g',
    light: 2,
    common: 4,
    strong: 7,
    danger: 10,
  ),
  'journal_alprazolam': DosageTiers(
    unit: 'mg',
    light: 0.25,
    common: 0.75,
    strong: 1.5,
    danger: 2.5,
  ),
  'journal_clonazepam': DosageTiers(
    unit: 'mg',
    light: 0.25,
    common: 0.75,
    strong: 1.5,
    danger: 3,
  ),
  'journal_diazepam': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 10,
    strong: 25,
    danger: 40,
  ),
  'journal_lorazepam': DosageTiers(
    unit: 'mg',
    light: 0.5,
    common: 1.5,
    strong: 3,
    danger: 5,
  ),
  'journal_oxazepam': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 25,
    strong: 45,
    danger: 75,
  ),
  'journal_clonazolam': DosageTiers(
    unit: 'µg',
    light: 100,
    common: 250,
    strong: 500,
    danger: 800,
  ),
  'journal_zolpidem': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 10,
    strong: 20,
    danger: 30,
  ),
  'journal_zopiclone': DosageTiers(
    unit: 'mg',
    light: 3.75,
    common: 7.5,
    strong: 15,
    danger: 22.5,
  ),
  'journal_pregabalin': DosageTiers(
    unit: 'mg',
    light: 150,
    common: 300,
    strong: 600,
    danger: 900,
  ),
  'journal_ghb': DosageTiers(
    unit: 'g',
    light: 1,
    common: 2,
    strong: 3,
    danger: 4,
  ),
  'journal_gbl': DosageTiers(
    unit: 'mL',
    light: 0.5,
    common: 1.2,
    strong: 2,
    danger: 2.8,
  ),
  'journal_diphenhydramine': DosageTiers(
    unit: 'mg',
    light: 50,
    common: 150,
    strong: 300,
    danger: 500,
  ),
  'journal_nicotine': DosageTiers(
    unit: 'mg',
    light: 1,
    common: 2,
    strong: 4,
    danger: 8,
  ),
  'journal_cannabis': DosageTiers(
    unit: 'mg',
    light: 5,
    common: 15,
    strong: 30,
    danger: 60,
  ),
  'journal_2c_b': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 20,
    strong: 30,
    danger: 45,
  ),
  'journal_2c_e': DosageTiers(
    unit: 'mg',
    light: 8,
    common: 15,
    strong: 22,
    danger: 30,
  ),
  'journal_mushrooms': DosageTiers(
    unit: 'g',
    light: 1,
    common: 2.5,
    strong: 4,
    danger: 6,
  ),
  'journal_dmt': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 25,
    strong: 45,
    danger: 70,
  ),
  'journal_4_aco_dmt': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 20,
    strong: 35,
    danger: 50,
  ),
  'journal_4_ho_met': DosageTiers(
    unit: 'mg',
    light: 10,
    common: 20,
    strong: 30,
    danger: 45,
  ),
  'journal_3_meo_pcp': DosageTiers(
    unit: 'mg',
    light: 3,
    common: 8,
    strong: 14,
    danger: 20,
  ),
  'journal_mescaline': DosageTiers(
    unit: 'mg',
    light: 150,
    common: 300,
    strong: 500,
    danger: 700,
  ),
  'journal_25i_nbome': DosageTiers(
    unit: 'µg',
    light: 250,
    common: 500,
    strong: 800,
    danger: 1200,
  ),
  'journal_25c_nbome': DosageTiers(
    unit: 'µg',
    light: 200,
    common: 400,
    strong: 700,
    danger: 1000,
  ),
  'journal_doc': DosageTiers(
    unit: 'mg',
    light: 1,
    common: 2.5,
    strong: 4,
    danger: 6,
  ),
  'journal_dom': DosageTiers(
    unit: 'mg',
    light: 2.5,
    common: 5,
    strong: 8,
    danger: 12,
  ),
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
  final unit =
      matchedRoute?.unit ?? (drug.doseUnit.isNotEmpty ? drug.doseUnit : 'mg');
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
  final amt = doseInTierUnit.isFinite && doseInTierUnit > 0
      ? doseInTierUnit
      : 0.0;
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

bool isHighRiskDdi(DdiSeverity severity) =>
    severity == DdiSeverity.danger || severity == DdiSeverity.unsafe;

DdiSeverity _parseDdiSeverity(String? raw) => switch (raw) {
  'danger' => DdiSeverity.danger,
  'unsafe' => DdiSeverity.unsafe,
  'caution' => DdiSeverity.caution,
  'synergy' => DdiSeverity.synergy,
  _ => DdiSeverity.lowRisk,
};

class DdiClassInfo {
  const DdiClassInfo({
    required this.id,
    required this.zhCn,
    required this.zhTw,
    required this.en,
    required this.ja,
    required this.examples,
    this.journalOnly = false,
  });

  final String id;
  final String zhCn;
  final String zhTw;
  final String en;
  final String ja;
  final String examples;
  final bool journalOnly;

  String labelForCode(String localeName) => switch (localeName) {
    'en' => en,
    'zhTW' => zhTw,
    'ja' => ja,
    _ => zhCn,
  };

  factory DdiClassInfo.fromJson(
    Map<String, dynamic> json, {
    Set<String> journalOnlySet = const {},
  }) {
    final id = json['id']?.toString() ?? '';
    final zhCn = (json['zh_cn'] ?? json['zh'])?.toString() ?? id;
    return DdiClassInfo(
      id: id,
      zhCn: zhCn,
      zhTw: json['zh_tw']?.toString() ?? zhCn,
      en: json['en']?.toString() ?? zhCn,
      ja: json['ja']?.toString() ?? zhCn,
      examples: json['examples']?.toString() ?? '',
      journalOnly: json['journal_only'] == true || journalOnlySet.contains(id),
    );
  }
}

class DdiInteraction {
  const DdiInteraction({
    required this.a,
    required this.b,
    required this.severity,
    required this.zhCn,
    required this.zhTw,
    required this.en,
    required this.ja,
  });

  final String a;
  final String b;
  final DdiSeverity severity;
  final String zhCn;
  final String zhTw;
  final String en;
  final String ja;

  String get zhSummary => zhCn;
  String get enSummary => en;

  String summaryForCode(String localeName) => switch (localeName) {
    'en' => en,
    'zhTW' => zhTw,
    'ja' => ja,
    _ => zhCn,
  };

  factory DdiInteraction.fromJson(Map<String, dynamic> json) {
    final zhCn = (json['zh_cn'] ?? json['zh_summary'])?.toString() ?? '';
    return DdiInteraction(
      a: json['a']?.toString() ?? '',
      b: json['b']?.toString() ?? '',
      severity: _parseDdiSeverity(json['severity']?.toString()),
      zhCn: zhCn,
      zhTw: json['zh_tw']?.toString() ?? zhCn,
      en: (json['en'] ?? json['en_summary'])?.toString() ?? zhCn,
      ja: json['ja']?.toString() ?? zhCn,
    );
  }
}

class DdiConfig {
  const DdiConfig({
    required this.journalOnlyClasses,
    required this.classes,
    required this.interactions,
  });

  final Set<String> journalOnlyClasses;
  final List<DdiClassInfo> classes;
  final List<DdiInteraction> interactions;

  factory DdiConfig.fromJson(Map<String, dynamic> json) {
    final journalOnly = <String>{
      for (final raw
          in (json['journal_only_classes'] as List<dynamic>? ?? const []))
        raw.toString(),
    };
    final rawClasses = json['classes'] as List<dynamic>? ?? const [];
    final classes = [
      for (final item in rawClasses)
        if (item is Map)
          DdiClassInfo.fromJson(
            Map<String, dynamic>.from(item),
            journalOnlySet: journalOnly,
          ),
    ];
    final rawInteractions = json['interactions'] as List<dynamic>? ?? const [];
    final interactions = [
      for (final item in rawInteractions)
        if (item is Map)
          DdiInteraction.fromJson(Map<String, dynamic>.from(item)),
    ];
    return DdiConfig(
      journalOnlyClasses: journalOnly,
      classes: classes,
      interactions: interactions,
    );
  }

  static const DdiConfig defaultConfig = DdiConfig(
    journalOnlyClasses: _kDefaultJournalOnlyClasses,
    classes: kDdiClasses,
    interactions: kDdiInteractions,
  );

  bool isJournalOnlyClass(String classId) =>
      journalOnlyClasses.contains(classId);

  bool isJournalOnlyInteraction(DdiInteraction item) =>
      journalOnlyClasses.contains(item.a) ||
      journalOnlyClasses.contains(item.b);

  List<DdiClassInfo> visibleClasses({required bool includeJournal}) =>
      includeJournal
      ? classes
      : classes.where((c) => !isJournalOnlyClass(c.id)).toList();

  List<DdiInteraction> visibleInteractions({required bool includeJournal}) =>
      includeJournal
      ? interactions
      : interactions.where((i) => !isJournalOnlyInteraction(i)).toList();

  DdiClassInfo? getClass(String id) {
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  DdiInteraction? lookupInteraction(String a, String b) {
    if (a == b) return null;
    for (final item in interactions) {
      if ((item.a == a && item.b == b) || (item.a == b && item.b == a)) {
        return item;
      }
    }
    return null;
  }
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
    required this.zhCnSummary,
    required this.zhTwSummary,
    required this.enSummary,
    required this.jaSummary,
    required this.activeUntilH,
  });

  final String id;
  final String drugAId;
  final String drugBId;
  final String drugAName;
  final String drugBName;
  final String classA;
  final String classB;
  final DdiSeverity severity;
  final String zhCnSummary;
  final String zhTwSummary;
  final String enSummary;
  final String jaSummary;
  final double activeUntilH;

  String get zhSummary => zhCnSummary;

  String summaryForCode(String localeName) => switch (localeName) {
    'en' => enSummary,
    'zhTW' => zhTwSummary,
    'ja' => jaSummary,
    _ => zhCnSummary,
  };
}

const Set<String> _kDefaultJournalOnlyClasses = {
  'opioid',
  'dxm',
  'dissociative',
  'stimulant',
  'mdma_empathogen',
  'psychedelic',
  'cannabis',
  'tramadol',
};

const List<DdiClassInfo> kDdiClasses = [
  DdiClassInfo(
    id: 'hrt_endocrine',
    zhCn: 'HRT / 内分泌激素',
    zhTw: 'HRT / 內分泌激素',
    en: 'HRT / Endocrine',
    ja: 'HRT / 内分泌ホルモン',
    examples: '雌二醇 · 睾酮 · 醋酸环丙孕酮 · 螺内酯',
  ),
  DdiClassInfo(
    id: 'alcohol_ghb',
    zhCn: '酒精 / GHB / 中枢抑制剂',
    zhTw: '酒精 / GHB / 中樞抑制劑',
    en: 'Alcohol / GHB / Depressants',
    ja: 'アルコール / GHB / 中枢抑制薬',
    examples: '乙醇 · GHB · GBL · 普瑞巴林',
  ),
  DdiClassInfo(
    id: 'benzodiazepine',
    zhCn: '苯二氮䓬 / 镇静助眠',
    zhTw: '苯二氮䓬 / 鎮靜助眠',
    en: 'Benzodiazepines / Z-drugs',
    ja: 'ベンゾジアゼピン / 睡眠薬',
    examples: '阿普唑仑 · 地西泮 · 氯硝西泮 · 唑吡坦',
  ),
  DdiClassInfo(
    id: 'ssri',
    zhCn: 'SSRI / 血清素能抗抑郁药',
    zhTw: 'SSRI / 血清素能抗抑鬱藥',
    en: 'SSRIs / SNRIs',
    ja: 'SSRI / SNRI 抗うつ薬',
    examples: '氟西汀 · 舍曲林 · 文拉法辛',
  ),
  DdiClassInfo(
    id: 'maoi',
    zhCn: '单胺氧化酶抑制剂 (MAOI)',
    zhTw: '單胺氧化酶抑制劑 (MAOI)',
    en: 'MAOIs',
    ja: 'MAO 阻害薬 (MAOI)',
    examples: '司来吉兰 · 吗氯贝胺 · 骆驼蓬碱',
  ),
  DdiClassInfo(
    id: 'caffeine',
    zhCn: '咖啡因',
    zhTw: '咖啡因',
    en: 'Caffeine',
    ja: 'カフェイン',
    examples: '咖啡因 · 能量饮料',
  ),
  DdiClassInfo(
    id: 'opioid',
    zhCn: '阿片类',
    zhTw: '阿片類',
    en: 'Opioids',
    ja: 'オピオイド',
    examples: '可待因 · 吗啡 · 羟考酮 · 美沙酮',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'dxm',
    zhCn: '右美沙芬 (DXM)',
    zhTw: '右美沙芬 (DXM)',
    en: 'DXM',
    ja: 'デキストロメトルファン (DXM)',
    examples: '右美沙芬（具强血清素再摄取抑制）',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'dissociative',
    zhCn: '其他解离剂',
    zhTw: '其他解離劑',
    en: 'Dissociatives',
    ja: 'その他の解離性物質',
    examples: '氯胺酮 · 3-MeO-PCP · 笑气',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'stimulant',
    zhCn: '兴奋剂',
    zhTw: '興奮劑',
    en: 'Stimulants',
    ja: '精神刺激薬',
    examples: '苯丙胺 · 哌甲酯 · 可卡因 · 莫达非尼',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'mdma_empathogen',
    zhCn: 'MDMA / 共情剂',
    zhTw: 'MDMA / 共情劑',
    en: 'MDMA / Empathogens',
    ja: 'MDMA / エンパソゲン',
    examples: 'MDMA · MDA · 4-FA · Methylone',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'psychedelic',
    zhCn: '致幻剂',
    zhTw: '致幻劑',
    en: 'Psychedelics',
    ja: 'サイケデリックス',
    examples: 'LSD · 蘑菇 · DMT · 2C-B · 麦司卡林',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'cannabis',
    zhCn: '大麻类',
    zhTw: '大麻類',
    en: 'Cannabis',
    ja: 'カンナビス / 大麻系',
    examples: 'THC · 大麻提取物',
    journalOnly: true,
  ),
  DdiClassInfo(
    id: 'tramadol',
    zhCn: '曲马多',
    zhTw: '曲馬多',
    en: 'Tramadol',
    ja: 'トラマドール',
    examples: '曲马多（阿片 + SNRI 降癫痫阈值）',
    journalOnly: true,
  ),
];

const List<DdiInteraction> kDdiInteractions = [
  DdiInteraction(
    a: 'opioid',
    b: 'benzodiazepine',
    severity: DdiSeverity.danger,
    zhCn: '严重协同抑制呼吸中枢，极易导致意识丧失与致命性呼吸暂停。',
    zhTw: '嚴重協同抑制呼吸中樞，極易導致意識喪失與致命性呼吸暫停。',
    en: 'Severe synergistic respiratory depression; high risk of fatal overdose and coma.',
    ja: '重篤な呼吸中枢抑制の相乗作用により、意識消失や致死的な呼吸停止を起こす危険があります。',
  ),
  DdiInteraction(
    a: 'opioid',
    b: 'alcohol_ghb',
    severity: DdiSeverity.danger,
    zhCn: '中枢与呼吸抑制剧烈叠加，呕吐误吸与呼吸骤停风险极高。',
    zhTw: '中樞與呼吸抑制劇烈疊加，嘔吐誤吸與呼吸驟停風險極高。',
    en: 'Compounding CNS and respiratory depression; high risk of aspiration and fatal respiratory arrest.',
    ja: '中枢神経および呼吸抑制が著しく増強され、誤嚥や致死的な呼吸停止の危険が非常に高くなります。',
  ),
  DdiInteraction(
    a: 'benzodiazepine',
    b: 'alcohol_ghb',
    severity: DdiSeverity.danger,
    zhCn: 'GABA 能抑制叠加可引发断片、呼吸抑制与不可预测昏迷。',
    zhTw: 'GABA 能抑制疊加可引發斷片、呼吸抑制與不可預測昏迷。',
    en: 'Synergistic GABAergic sedation leading to blackouts, respiratory depression, and coma.',
    ja: 'GABA 作動性鎮静が重なり、記憶欠損・呼吸抑制・予測不能な昏睡を引き起こす恐れがあります。',
  ),
  DdiInteraction(
    a: 'opioid',
    b: 'dxm',
    severity: DdiSeverity.danger,
    zhCn: '呼吸抑制叠加，且部分阿片类与 DXM 合用存在血清素综合征与心律风险。',
    zhTw: '呼吸抑制疊加，且部分阿片類與 DXM 合用存在血清素症候群與心律風險。',
    en: 'Compounding CNS/respiratory depression plus serotonergic risk with certain opioids.',
    ja: '呼吸抑制の相加に加え、一部のオピオイドとの併用でセロトニン症候群や不整脈の危険があります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'mdma_empathogen',
    severity: DdiSeverity.danger,
    zhCn: '极高风险诱发致命性血清素综合征（高热、肌阵挛、高血压危象）。',
    zhTw: '極高風險誘發致命性血清素症候群（高熱、肌陣攣、高血壓危象）。',
    en: 'High risk of life-threatening serotonin syndrome (hyperthermia, clonus, hypertensive crisis).',
    ja: '致死的なセロトニン症候群（高熱・ミオクローヌス・高血圧クリーゼ）を誘発する極めて高い危険があります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'maoi',
    severity: DdiSeverity.danger,
    zhCn: '禁忌联用：可能迅速诱发致命性血清素综合征与高血压危象。',
    zhTw: '禁忌聯用：可能迅速誘發致命性血清素症候群與高血壓危象。',
    en: 'Contraindicated: high risk of fatal serotonin syndrome and hypertensive crisis.',
    ja: '併用禁忌：致死的なセロトニン症候群および高血圧クリーゼを急速に引き起こす恐れがあります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'ssri',
    severity: DdiSeverity.danger,
    zhCn: '双重血清素再摄取抑制且 CYP2D6 代谢受阻，极易诱发血清素综合征。',
    zhTw: '雙重血清素再攝取抑制且 CYP2D6 代謝受阻，極易誘發血清素症候群。',
    en: 'Dual serotonin reuptake inhibition plus CYP2D6 blockade; high risk of serotonin syndrome.',
    ja: '二重のセロトニン再取り込み阻害と CYP2D6 代謝阻害により、セロトニン症候群を誘発しやすくなります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'tramadol',
    severity: DdiSeverity.danger,
    zhCn: '同时增加血清素综合征与癫痫发作风险，属于高危禁忌组合。',
    zhTw: '同時增加血清素症候群與癲癇發作風險，屬於高危禁忌組合。',
    en: 'Severe risk of both serotonin syndrome and lowered seizure threshold.',
    ja: 'セロトニン症候群とけいれん発作リスクの双方を著しく高める高危険の組み合わせです。',
  ),
  DdiInteraction(
    a: 'mdma_empathogen',
    b: 'maoi',
    severity: DdiSeverity.danger,
    zhCn: '禁忌联用：可引起致命性血清素风暴与极度高热。',
    zhTw: '禁忌聯用：可引起致命性血清素風暴與極度高熱。',
    en: 'Contraindicated: severe risk of fatal serotonin toxicity and hyperthermia.',
    ja: '併用禁忌：致死的なセロトニン毒性と極度の高熱を引き起こす危険があります。',
  ),
  DdiInteraction(
    a: 'ssri',
    b: 'maoi',
    severity: DdiSeverity.danger,
    zhCn: '禁忌联用：极易诱发致命性血清素综合征（高热、震颤、高血压危象与意识障碍）。',
    zhTw: '禁忌聯用：極易誘發致命性血清素症候群（高熱、震顫、高血壓危象與意識障礙）。',
    en: 'Contraindicated: severe risk of fatal serotonin syndrome (hyperthermia, tremor, hypertensive crisis).',
    ja: '併用禁忌：致死的なセロトニン症候群（高熱・振戦・高血圧クリーゼ・意識障害）の危険が極めて高いです。',
  ),
  DdiInteraction(
    a: 'stimulant',
    b: 'maoi',
    severity: DdiSeverity.danger,
    zhCn: '儿茶酚胺剧烈蓄积，易诱发高血压危象、脑出血与心律失常。',
    zhTw: '兒茶酚胺劇烈蓄積，易誘發高血壓危象、腦出血與心律失常。',
    en: 'Dangerous catecholamine buildup causing hypertensive crisis and arrhythmia.',
    ja: 'カテコールアミンの過剰蓄積により高血圧クリーゼ・脳出血・不整脈を起こす恐れがあります。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'maoi',
    severity: DdiSeverity.danger,
    zhCn: '高危诱发血清素综合征与癫痫大发作。',
    zhTw: '高危誘發血清素症候群與癲癇大發作。',
    en: 'High risk of serotonin syndrome and generalized seizures.',
    ja: 'セロトニン症候群および全身性けいれん発作を誘発する高い危険があります。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'benzodiazepine',
    severity: DdiSeverity.danger,
    zhCn: '曲马多的阿片活性与苯二氮䓬叠加引发呼吸抑制与昏迷。',
    zhTw: '曲馬多的阿片活性與苯二氮䓬疊加引發呼吸抑制與昏迷。',
    en: 'Compounding CNS and respiratory depression from opioid + benzodiazepine synergy.',
    ja: 'トラマドールのオピオイド作用とベンゾジアゼピンが重なり、呼吸抑制や昏睡を引き起こします。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'alcohol_ghb',
    severity: DdiSeverity.danger,
    zhCn: '呼吸抑制叠加并显著增加意识丧失及抽搐风险。',
    zhTw: '呼吸抑制疊加並顯著增加意識喪失及抽搐風險。',
    en: 'Severe respiratory depression and increased risk of unconsciousness or seizures.',
    ja: '呼吸抑制が重なり、意識消失やけいれんのリスクが著しく増大します。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'stimulant',
    severity: DdiSeverity.danger,
    zhCn: '二者均显著降低癫痫阈值，合用极易引发惊厥与心血管过载。',
    zhTw: '二者均顯著降低癲癇閾值，合用極易引發驚厥與心血管過載。',
    en: 'Both lower seizure threshold; combined use sharply elevates seizure and cardiac risk.',
    ja: '双方がけいれん閾値を下げ、併用によりけいれん発作および心血管負荷が急増します。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'mdma_empathogen',
    severity: DdiSeverity.danger,
    zhCn: '同时触发血清素毒性与癫痫发作风险。',
    zhTw: '同時觸發血清素毒性與癲癇發作風險。',
    en: 'High risk of serotonin syndrome and seizures.',
    ja: 'セロトニン毒性とけいれん発作の双方を誘発する危険があります。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'ssri',
    severity: DdiSeverity.danger,
    zhCn: '血清素能叠加并降低癫痫阈值，应严格避免。',
    zhTw: '血清素能疊加並降低癲癇閾值，應嚴格避免。',
    en: 'Serotonergic overload and increased seizure risk.',
    ja: 'セロトニン負荷の重複およびけいれんリスク上昇のため併用は厳に避けるべきです。',
  ),
  DdiInteraction(
    a: 'opioid',
    b: 'dissociative',
    severity: DdiSeverity.danger,
    zhCn: '严重镇静与呼吸抑制叠加，高剂量解离时误吸风险极高。',
    zhTw: '嚴重鎮靜與呼吸抑制疊加，高劑量解離時誤吸風險極高。',
    en: 'High risk of respiratory depression and vomiting/aspiration while immobilized.',
    ja: '強い鎮静と呼吸抑制が重なり、体動困難時の嘔吐・誤嚥リスクが非常に高まります。',
  ),
  DdiInteraction(
    a: 'alcohol_ghb',
    b: 'dissociative',
    severity: DdiSeverity.danger,
    zhCn: '共济失调、剧烈呕吐与意识丧失叠加，存在窒息风险。',
    zhTw: '共濟失調、劇烈嘔吐與意識喪失疊加，存在窒息風險。',
    en: 'Severe ataxia, nausea, vomiting, and loss of consciousness with aspiration danger.',
    ja: '運動失調・激しい嘔吐・意識消失が重なり、窒息の危険があります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'alcohol_ghb',
    severity: DdiSeverity.unsafe,
    zhCn: '加重中枢抑制、呼吸减慢与剧烈恶心呕吐，存在误吸危险。',
    zhTw: '加重中樞抑制、呼吸減慢與劇烈噁心嘔吐，存在誤吸危險。',
    en: 'Increased CNS/respiratory depression and heavy nausea/vomiting with aspiration risk.',
    ja: '中枢抑制や呼吸低下に加え強い吐き気・嘔吐が増し、誤嚥の危険があります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'benzodiazepine',
    severity: DdiSeverity.unsafe,
    zhCn: '镇静与呼吸抑制叠加，可能引起意识模糊和低通气。',
    zhTw: '鎮靜與呼吸抑制疊加，可能引起意識模糊和低通氣。',
    en: 'Compounding sedation and respiratory depression.',
    ja: '鎮静および呼吸抑制が重なり、意識混濁や低換気を起こす恐れがあります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'stimulant',
    severity: DdiSeverity.unsafe,
    zhCn: '心率与血压显著飙升，增加焦虑、恐慌与心血管负担。',
    zhTw: '心率與血壓顯著飆升，增加焦慮、恐慌與心血管負擔。',
    en: 'Marked tachycardia, hypertension, and cardiovascular strain.',
    ja: '心拍数と血圧が急上昇し、不安やパニック・心血管系への負担を増大させます。',
  ),
  DdiInteraction(
    a: 'opioid',
    b: 'stimulant',
    severity: DdiSeverity.unsafe,
    zhCn: '兴奋剂掩盖阿片镇静易导致过量补服，待兴奋剂消退后突发呼吸抑制。',
    zhTw: '興奮劑掩蓋阿片鎮靜易導致過量補服，待興奮劑消退後突發呼吸抑制。',
    en: 'Stimulant masks opioid sedation, increasing overdose risk once the stimulant wears off.',
    ja: '刺激作用がオピオイドの鎮静を覆い隠すため追加摂取しやすく、効果が切れた後に急激な呼吸抑制を招きます。',
  ),
  DdiInteraction(
    a: 'tramadol',
    b: 'psychedelic',
    severity: DdiSeverity.unsafe,
    zhCn: '曲马多显著降低癫痫阈值，与致幻剂合用存在抽搐和谵妄风险。',
    zhTw: '曲馬多顯著降低癲癇閾值，與致幻劑合用存在抽搐和譫妄風險。',
    en: 'Tramadol lowers seizure threshold and may precipitate seizures with psychedelics.',
    ja: 'トラマドールがけいれん閾値を下げ、サイケデリックスとの併用で発作やせん妄を誘発する恐れがあります。',
  ),
  DdiInteraction(
    a: 'alcohol_ghb',
    b: 'stimulant',
    severity: DdiSeverity.unsafe,
    zhCn: '兴奋剂掩盖醉酒感易致过量饮酒；可卡因与乙醇可生成高心脏毒性的古柯乙烯。',
    zhTw: '興奮劑掩蓋醉酒感易致過量飲酒；可卡因與乙醇可生成高心臟毒性的古柯乙烯。',
    en: 'Masks intoxication leading to over-drinking; cocaine + alcohol forms cardiotoxic cocaethylene.',
    ja: '酩酊感を打ち消して過剰飲酒を招くほか、コカインとの併用では心毒性の高いコカエチレンを生成します。',
  ),
  DdiInteraction(
    a: 'stimulant',
    b: 'mdma_empathogen',
    severity: DdiSeverity.unsafe,
    zhCn: '叠加交感兴奋，显著升高体温、心率与神经毒性风险。',
    zhTw: '疊加交感興奮，顯著升高體溫、心率與神經毒性風險。',
    en: 'Compounding hyperthermia, tachycardia, and neurotoxicity risk.',
    ja: '交感神経興奮が重なり、高熱・頻脈および神経毒性の危険が大幅に高まります。',
  ),
  DdiInteraction(
    a: 'benzodiazepine',
    b: 'dissociative',
    severity: DdiSeverity.unsafe,
    zhCn: '双重镇静易造成深度意识丧失、记忆缺失与气道保护减弱。',
    zhTw: '雙重鎮靜易造成深度意識喪失、記憶缺失與氣道保護減弱。',
    en: 'Increased sedation, amnesia, and impaired airway protection.',
    ja: '二重の鎮静により深い意識消失・健忘・気道防御反射の低下を招きやすくなります。',
  ),
  DdiInteraction(
    a: 'psychedelic',
    b: 'cannabis',
    severity: DdiSeverity.caution,
    zhCn: '大麻可不可预测地剧烈放大致幻强度，易诱发焦虑、思维循环与惊恐。',
    zhTw: '大麻可不可預測地劇烈放大致幻強度，易誘發焦慮、思維循環與驚恐。',
    en: 'Unpredictably intensifies psychedelic effects; frequent trigger for anxiety or thought loops.',
    ja: '大麻が幻覚作用を予測不能に増幅し、強い不安や思考ループ・パニックの引き金になりやすいです。',
  ),
  DdiInteraction(
    a: 'psychedelic',
    b: 'stimulant',
    severity: DdiSeverity.caution,
    zhCn: '易引发心悸、紧张、偏执与思维循环。',
    zhTw: '易引發心悸、緊張、偏執與思維循環。',
    en: 'Increases risk of tachycardia, anxiety, paranoia, and thought loops.',
    ja: '動悸・緊張・被害感・思考ループが生じやすくなります。',
  ),
  DdiInteraction(
    a: 'mdma_empathogen',
    b: 'alcohol_ghb',
    severity: DdiSeverity.caution,
    zhCn: '加重脱水、体温调节紊乱与肝脏负担，且削弱体验清晰度。',
    zhTw: '加重脫水、體溫調節紊亂與肝臟負擔，且削弱體驗清晰度。',
    en: 'Worsens dehydration, thermoregulation stress, and liver load.',
    ja: '脱水・体温調節異常・肝臓負荷が悪化します。',
  ),
  DdiInteraction(
    a: 'mdma_empathogen',
    b: 'ssri',
    severity: DdiSeverity.caution,
    zhCn: 'SSRI 会大幅钝化 MDMA 效应，切勿因此盲目加量以免引发毒性。',
    zhTw: 'SSRI 會大幅鈍化 MDMA 效應，切勿因此盲目加量以免引發毒性。',
    en: 'SSRIs strongly blunt MDMA effects; do not escalate dose to compensate.',
    ja: 'SSRI により MDMA の作用が著しく減弱しますが、補うための増量は毒性リスクを高めるため避けてください。',
  ),
  DdiInteraction(
    a: 'stimulant',
    b: 'caffeine',
    severity: DdiSeverity.caution,
    zhCn: '叠加交感刺激，增加心悸、手抖、血压升高与焦虑失眠。',
    zhTw: '疊加交感刺激，增加心悸、手抖、血壓升高與焦慮失眠。',
    en: 'Additive sympathetic stimulation causing palpitations, jitters, and anxiety.',
    ja: '交感神経刺激が重なり、動悸・手の震え・血圧上昇・不安や不眠が増えます。',
  ),
  DdiInteraction(
    a: 'caffeine',
    b: 'maoi',
    severity: DdiSeverity.caution,
    zhCn: '叠加交感兴奋与升压反应，可能引起心悸、焦虑与血压升高。',
    zhTw: '疊加交感興奮與升壓反應，可能引起心悸、焦慮與血壓升高。',
    en: 'Additive sympathetic stimulation and pressor response; may elevate blood pressure and heart rate.',
    ja: '交感神経刺激と昇圧反応が重なり、動悸・不安・血圧上昇を招くことがあります。',
  ),
  DdiInteraction(
    a: 'dxm',
    b: 'dissociative',
    severity: DdiSeverity.caution,
    zhCn: '解离强度剧烈叠加，易出现时间感丧失、运动障碍与定向迷失。',
    zhTw: '解離強度劇烈疊加，易出現時間感喪失、運動障礙與定向迷失。',
    en: 'Intense potentiation of dissociation, motor impairment, and disorientation.',
    ja: '解離作用が強く重なり、時間感覚の喪失や運動失調・見当識障害が起こりやすくなります。',
  ),
  DdiInteraction(
    a: 'hrt_endocrine',
    b: 'alcohol_ghb',
    severity: DdiSeverity.caution,
    zhCn: '长期或过量饮酒增加口服雌激素/抗雄药物的肝脏首过代谢负担。',
    zhTw: '長期或過量飲酒增加口服雌激素/抗雄藥物的肝臟首過代謝負擔。',
    en: 'Heavy alcohol increases hepatic workload alongside oral estrogens or antiandrogens.',
    ja: '過度または慢性的な飲酒は経口エストロゲンや抗アンドロゲン薬の肝臓への負担を増加させます。',
  ),
  DdiInteraction(
    a: 'hrt_endocrine',
    b: 'stimulant',
    severity: DdiSeverity.caution,
    zhCn: '注意心率血压变化；大剂量口服雌激素合并血管收缩/吸烟因素需留意血栓风险。',
    zhTw: '注意心率血壓變化；大劑量口服雌激素合併血管收縮/吸煙因素需留意血栓風險。',
    en: 'Monitor blood pressure and heart rate; watch thrombotic risk factors with oral estrogen.',
    ja: '心拍数と血圧の変動に注意し、高用量経口エストロゲン使用時は血栓リスク要因にも留意してください。',
  ),
  DdiInteraction(
    a: 'psychedelic',
    b: 'mdma_empathogen',
    severity: DdiSeverity.synergy,
    zhCn: '强烈协同增效（Candy/Hippie Flip），建议将双方剂量均降至常规以下并注意补水降温。',
    zhTw: '強烈協同增效（Candy/Hippie Flip），建議將雙方劑量均降至常規以下並注意補水降溫。',
    en: 'Strong synergy; reduce both doses below standalone levels and monitor hydration/temperature.',
    ja: '強い相乗効果が生じます。双方の用量を通常より下げ、水分補給と体温管理に注意してください。',
  ),
  DdiInteraction(
    a: 'psychedelic',
    b: 'dissociative',
    severity: DdiSeverity.synergy,
    zhCn: '高度协同并显著改变空间与自我感知，注意环境安全与低剂量起始。',
    zhTw: '高度協同並顯著改變空間與自我感知，注意環境安全與低劑量起始。',
    en: 'Strong synergy altering perception and motor control; start low in a safe setting.',
    ja: '知覚と運動制御を大きく変化させる強い相乗作用があるため、安全な環境で低用量から慎重に扱ってください。',
  ),
  DdiInteraction(
    a: 'cannabis',
    b: 'dissociative',
    severity: DdiSeverity.synergy,
    zhCn: '放大解离与晕眩感，低耐受者需防范心慌与恶心。',
    zhTw: '放大解離與暈眩感，低耐受者需防範心慌與噁心。',
    en: 'Potentiates dissociation and dizziness; watch for anxiety or nausea.',
    ja: '解離感とめまいが増強されます。耐性が低い場合は不安や吐き気に注意してください。',
  ),
  DdiInteraction(
    a: 'psychedelic',
    b: 'benzodiazepine',
    severity: DdiSeverity.lowRisk,
    zhCn: '苯二氮䓬会显著减弱致幻与焦虑（临床常用于急性镇静），避免高剂量叠加。',
    zhTw: '苯二氮䓬會顯著減弱致幻與焦慮（臨床常用於急性鎮靜），避免高劑量疊加。',
    en: 'Benzodiazepines markedly dampen psychedelic intensity and anxiety.',
    ja: 'ベンゾジアゼピンは幻覚作用と不安を著しく弱めますが、高用量の重ねすぎは避けてください。',
  ),
  DdiInteraction(
    a: 'benzodiazepine',
    b: 'caffeine',
    severity: DdiSeverity.lowRisk,
    zhCn: '咖啡因可部分拮抗苯二氮䓬的镇静嗜睡效果，注意避免因清醒感而误判药效后重复补服。',
    zhTw: '咖啡因可部分拮抗苯二氮䓬的鎮靜嗜睡效果，注意避免因清醒感而誤判藥效後重複補服。',
    en: 'Caffeine may partially mask benzodiazepine sedation; avoid re-dosing due to perceived alertness.',
    ja: 'カフェインが鎮静作用を一部打ち消すため、覚醒感から追加服用しないよう注意してください。',
  ),
  DdiInteraction(
    a: 'hrt_endocrine',
    b: 'caffeine',
    severity: DdiSeverity.lowRisk,
    zhCn: '雌激素可轻度抑制 CYP1A2 代谢，可能略微延长咖啡因在体内的停留时间。',
    zhTw: '雌激素可輕度抑制 CYP1A2 代謝，可能略微延長咖啡因在體內的停留時間。',
    en: 'Estrogens mildly inhibit CYP1A2 and may slightly prolong caffeine clearance.',
    ja: 'エストロゲンは CYP1A2 代謝を軽度に抑制し、カフェインの体内滞在時間をやや延ばすことがあります。',
  ),
];

String? classifyDrugDdiGroup(DrugRecord? drug) {
  if (drug == null) return null;
  final configured = drug.ddiClass?.trim();
  if (configured != null && configured.isNotEmpty) {
    return configured;
  }
  if (drug.source == DrugSource.hrt || drug.category == 'Endocrine') {
    return 'hrt_endocrine';
  }
  return switch (drug.category) {
    'Opioid' => 'opioid',
    'Dissociative' => 'dissociative',
    'Stimulant' => 'stimulant',
    'Empathogen' => 'mdma_empathogen',
    'Psychedelic' => 'psychedelic',
    'Cannabinoid' => 'cannabis',
    'Depressant' => 'alcohol_ghb',
    _ => null,
  };
}

DdiInteraction? lookupClassInteraction(
  String a,
  String b, {
  DdiConfig config = DdiConfig.defaultConfig,
}) => config.lookupInteraction(a, b);

double _estimatePkHalfLifeH(DrugRecord drug, String route) {
  final rLow = (route.isEmpty ? 'oral' : route).toLowerCase();
  final rp = drug.routeParams?[rLow];
  final merged = rp != null ? {...drug.parameters, ...rp} : drug.parameters;
  final hl = merged['half_life'];
  if (hl != null && hl.isFinite && hl > 0) return hl;
  final kClear = merged['k_clear'];
  if (kClear != null && kClear.isFinite && kClear > 0) {
    return math.ln2 / kClear;
  }
  final k1 = merged['k1'];
  if (k1 != null && k1.isFinite && k1 > 0) {
    return math.ln2 / k1;
  }
  return 12.0;
}

/// Computes the timestamp (epoch hours) until which [dose] remains in active
/// effect or clinically meaningful presence for DDI evaluation.
double resolveDoseActiveEndH(
  DrugRecord drug,
  DoseRecord dose, {
  List<DoseRecord>? allDoses,
}) {
  final rLow = dose.route.toLowerCase();
  if (rLow == 'patchremove') return dose.timestamp;

  final rp = drug.routeParams?[rLow];
  final hl = _estimatePkHalfLifeH(drug, dose.route);

  if (rLow == 'patchapply') {
    var wearH =
        dose.extras?.patchWearH ??
        rp?['default_wear_h'] ??
        drug.parameters['default_wear_h'] ??
        72.0;
    if (allDoses != null) {
      for (final other in allDoses) {
        if (other.drugId == dose.drugId &&
            other.route.toLowerCase() == 'patchremove' &&
            other.timestamp > dose.timestamp) {
          wearH = math.min(wearH, other.timestamp - dose.timestamp);
        }
      }
    }
    final tail = (hl * 3.0).clamp(4.0, 72.0);
    return dose.timestamp + math.max(0.5, wearH) + tail;
  }

  if (drug.durationPhases != null && drug.durationPhases!.isNotEmpty) {
    final course = resolveEffectCourse(drug, dose);
    return dose.timestamp + course.overH;
  }

  if (isEffectJournalDrug(drug)) {
    final course = resolveEffectCourse(drug, dose);
    return dose.timestamp + course.overH;
  }

  final span = (hl * 5.0).clamp(6.0, 336.0);
  return dose.timestamp + span;
}

bool isDoseActiveAt(
  DrugRecord drug,
  DoseRecord dose,
  double refTimeH, {
  List<DoseRecord>? allDoses,
}) {
  if (refTimeH < dose.timestamp) return false;
  final endH = resolveDoseActiveEndH(drug, dose, allDoses: allDoses);
  return refTimeH <= endH;
}

const Map<DdiSeverity, int> _kSeverityRank = {
  DdiSeverity.danger: 4,
  DdiSeverity.unsafe: 3,
  DdiSeverity.caution: 2,
  DdiSeverity.synergy: 1,
  DdiSeverity.lowRisk: 0,
};

String _preferredDisplayName(DrugRecord drug) =>
    (drug.zhName?.isNotEmpty == true) ? drug.zhName! : drug.name;

ActiveDdiWarning _buildWarning({
  required DrugRecord drugA,
  required DrugRecord drugB,
  required String classA,
  required String classB,
  required DdiInteraction hit,
  required double activeUntilH,
}) {
  final ids = [drugA.drugId, drugB.drugId]..sort();
  return ActiveDdiWarning(
    id: ids.join('::'),
    drugAId: drugA.drugId,
    drugBId: drugB.drugId,
    drugAName: _preferredDisplayName(drugA),
    drugBName: _preferredDisplayName(drugB),
    classA: classA,
    classB: classB,
    severity: hit.severity,
    zhCnSummary: hit.zhCn,
    zhTwSummary: hit.zhTw,
    enSummary: hit.en,
    jaSummary: hit.ja,
    activeUntilH: activeUntilH,
  );
}

List<ActiveDdiWarning> evaluateActiveInteractions(
  List<DoseRecord> doses,
  DrugRecord? Function(String drugId) getDrug, {
  DdiConfig config = DdiConfig.defaultConfig,
  double? nowH,
}) {
  final refNowH = nowH ?? (DateTime.now().millisecondsSinceEpoch / 3600000.0);
  final activeDrugMap =
      <String, ({DrugRecord drug, String ddiClass, double endH})>{};

  for (final d in doses) {
    final drug = getDrug(d.drugId);
    if (drug == null) continue;
    final ddiClass = classifyDrugDdiGroup(drug);
    if (ddiClass == null) continue;
    if (refNowH < d.timestamp) continue;
    final endH = resolveDoseActiveEndH(drug, d, allDoses: doses);
    if (refNowH > endH) continue;

    final prev = activeDrugMap[d.drugId];
    if (prev == null || endH > prev.endH) {
      activeDrugMap[d.drugId] = (drug: drug, ddiClass: ddiClass, endH: endH);
    }
  }

  final list = activeDrugMap.values.toList();
  final warnings = <ActiveDdiWarning>[];
  final seenPairs = <String>{};

  for (var i = 0; i < list.length; i++) {
    for (var j = i + 1; j < list.length; j++) {
      final itemA = list[i];
      final itemB = list[j];
      final hit = config.lookupInteraction(itemA.ddiClass, itemB.ddiClass);
      if (hit == null || hit.severity == DdiSeverity.lowRisk) continue;
      final ids = [itemA.drug.drugId, itemB.drug.drugId]..sort();
      final pairKey = ids.join('::');
      if (!seenPairs.add(pairKey)) continue;
      warnings.add(
        _buildWarning(
          drugA: itemA.drug,
          drugB: itemB.drug,
          classA: itemA.ddiClass,
          classB: itemB.ddiClass,
          hit: hit,
          activeUntilH: math.min(itemA.endH, itemB.endH),
        ),
      );
    }
  }

  warnings.sort(
    (a, b) =>
        _kSeverityRank[b.severity]!.compareTo(_kSeverityRank[a.severity]!),
  );
  return warnings;
}

List<ActiveDdiWarning> evaluateCandidateInteractions({
  required DrugRecord candidateDrug,
  required double candidateTimeH,
  required String candidateRoute,
  double candidateDoseMg = 1.0,
  DoseExtras? candidateExtras,
  required List<DoseRecord> existingDoses,
  required DrugRecord? Function(String drugId) getDrug,
  DdiConfig config = DdiConfig.defaultConfig,
}) {
  final candidateClass = classifyDrugDdiGroup(candidateDrug);
  if (candidateClass == null || candidateRoute.toLowerCase() == 'patchremove') {
    return const [];
  }

  final probeDose = DoseRecord(
    doseId: '_candidate_',
    drugId: candidateDrug.drugId,
    doseAmount: candidateDoseMg > 0 ? candidateDoseMg : 1.0,
    timestamp: candidateTimeH,
    route: candidateRoute,
    extras: candidateExtras,
  );
  final candidateEndH = resolveDoseActiveEndH(
    candidateDrug,
    probeDose,
    allDoses: existingDoses,
  );

  final activeOtherMap =
      <String, ({DrugRecord drug, String ddiClass, double overlapEndH})>{};
  for (final d in existingDoses) {
    if (d.drugId == candidateDrug.drugId) continue;
    final other = getDrug(d.drugId);
    if (other == null) continue;
    final otherClass = classifyDrugDdiGroup(other);
    if (otherClass == null) continue;
    final otherEndH = resolveDoseActiveEndH(other, d, allDoses: existingDoses);
    // Overlap between [candidateTimeH, candidateEndH] and [d.timestamp, otherEndH]
    if (candidateTimeH <= otherEndH && d.timestamp <= candidateEndH) {
      final overlapEnd = math.min(candidateEndH, otherEndH);
      final prev = activeOtherMap[d.drugId];
      if (prev == null || overlapEnd > prev.overlapEndH) {
        activeOtherMap[d.drugId] = (
          drug: other,
          ddiClass: otherClass,
          overlapEndH: overlapEnd,
        );
      }
    }
  }

  final warnings = <ActiveDdiWarning>[];
  for (final item in activeOtherMap.values) {
    final hit = config.lookupInteraction(candidateClass, item.ddiClass);
    if (hit == null || hit.severity == DdiSeverity.lowRisk) continue;
    warnings.add(
      _buildWarning(
        drugA: candidateDrug,
        drugB: item.drug,
        classA: candidateClass,
        classB: item.ddiClass,
        hit: hit,
        activeUntilH: item.overlapEndH,
      ),
    );
  }

  warnings.sort(
    (a, b) =>
        _kSeverityRank[b.severity]!.compareTo(_kSeverityRank[a.severity]!),
  );
  return warnings;
}

List<ActiveDdiWarning> evaluateBatchCandidateInteractions({
  required List<({DrugRecord drug, String route, double timeH, double doseMg})>
  candidates,
  required List<DoseRecord> existingDoses,
  required DrugRecord? Function(String drugId) getDrug,
  DdiConfig config = DdiConfig.defaultConfig,
}) {
  final syntheticDoses = [
    ...existingDoses,
    for (var i = 0; i < candidates.length; i++)
      DoseRecord(
        doseId: '_batch_$i',
        drugId: candidates[i].drug.drugId,
        doseAmount: candidates[i].doseMg > 0 ? candidates[i].doseMg : 1.0,
        timestamp: candidates[i].timeH,
        route: candidates[i].route,
      ),
  ];

  final warnings = <ActiveDdiWarning>[];
  final seenPairs = <String>{};

  for (final cand in candidates) {
    final hits = evaluateCandidateInteractions(
      candidateDrug: cand.drug,
      candidateTimeH: cand.timeH,
      candidateRoute: cand.route,
      candidateDoseMg: cand.doseMg,
      existingDoses: syntheticDoses,
      getDrug: getDrug,
      config: config,
    );
    for (final w in hits) {
      if (seenPairs.add(w.id)) {
        warnings.add(w);
      }
    }
  }

  warnings.sort(
    (a, b) =>
        _kSeverityRank[b.severity]!.compareTo(_kSeverityRank[a.severity]!),
  );
  return warnings;
}
