import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import 'domains/clinical_ui_messages.dart';
import 'domains/dashboard_messages.dart';
import 'domains/drug_insert_messages.dart';
import 'domains/feelings_messages.dart';
import 'domains/insights_tools_messages.dart';
import 'domains/library_safety_messages.dart';
import 'domains/onboarding_inventory_messages.dart';
import 'domains/timeline_home_messages.dart';
import 'domains/tolerance_stats_messages.dart';
import 'domains/vault_security_messages.dart';
import 'domains/workflow_messages.dart';
import 'en.dart';
import 'ja.dart';
import 'messages.dart';
import 'zh_cn.dart';
import 'zh_tw.dart';

export 'domains/clinical_ui_messages.dart';
export 'domains/dashboard_messages.dart';
export 'domains/drug_insert_messages.dart';
export 'domains/emergency_hotlines_i18n.dart';
export 'domains/feelings_messages.dart';
export 'domains/insights_tools_messages.dart';
export 'domains/library_safety_messages.dart';
export 'domains/onboarding_inventory_messages.dart';
export 'domains/timeline_home_messages.dart';
export 'domains/tolerance_stats_messages.dart';
export 'domains/vault_security_messages.dart';
export 'domains/workflow_messages.dart';
export 'messages.dart';

extension TvpDomainMessages on TvpMessages {
  VlLocale get _resolvedLocale {
    if (identical(this, kTvpEn)) return VlLocale.en;
    if (identical(this, kTvpZhTw)) return VlLocale.zhTW;
    if (identical(this, kTvpJa)) return VlLocale.ja;
    return VlLocale.zhCN;
  }

  DashboardMessages get dashboard => getDashboardMessages(_resolvedLocale);
  ClinicalUiMessages get clinical => getClinicalUiMessages(_resolvedLocale);
  ToleranceStatsMessages get toleranceStats =>
      getToleranceStatsMessages(_resolvedLocale);
  LibrarySafetyMessages get librarySafety =>
      getLibrarySafetyMessages(_resolvedLocale);
  FeelingsMessages get feelings => getFeelingsMessages(_resolvedLocale);
  WorkflowMessages get workflow => getWorkflowMessages(_resolvedLocale);
  DrugInsertMessages get drugInsert => getDrugInsertMessages(_resolvedLocale);
  TimelineHomeMessages get timelineHome =>
      getTimelineHomeMessages(_resolvedLocale);
  OnboardingInventoryMessages get onboardingInventory =>
      getOnboardingInventoryMessages(_resolvedLocale);
  InsightsToolsMessages get insightsTools =>
      getInsightsToolsMessages(_resolvedLocale);
  VaultSecurityMessages get vaultSecurity =>
      getVaultSecurityMessages(_resolvedLocale);
}

final Map<VlLocale, TvpMessages> kTvpMessages = {
  VlLocale.zhCN: kTvpZhCn,
  VlLocale.zhTW: kTvpZhTw,
  VlLocale.en: kTvpEn,
  VlLocale.ja: kTvpJa,
};

TvpMessages getTvpMessages(VlLocale locale) => kTvpMessages[locale] ?? kTvpZhCn;

String getLocalizedRouteLabel(String route, VlLocale locale) {
  final key = route.toLowerCase();
  return getTvpMessages(locale).routes[key] ?? route;
}

String getLocalizedEffectPhaseLabel(EffectPhase phase, VlLocale locale) =>
    getTvpMessages(locale).effectPhases[phase] ?? phase.name;

String getDrugPrimaryNameFromParts({
  String? drugId,
  required String name,
  String? zhName,
  required VlLocale locale,
}) {
  final id = drugId ?? '';
  final zh = zhName ?? '';
  final msg = getTvpMessages(locale);
  if (id.isNotEmpty && msg.hrtDrugNames.containsKey(id)) {
    return msg.hrtDrugNames[id]!;
  }
  if (locale == VlLocale.en || locale == VlLocale.ja) {
    return name.isNotEmpty ? name : (zh.isNotEmpty ? zh : id);
  }
  return zh.isNotEmpty ? zh : (name.isNotEmpty ? name : id);
}

String getDrugPrimaryName(DrugRecord? drug, VlLocale locale) {
  if (drug == null) return '';
  return getDrugPrimaryNameFromParts(
    drugId: drug.drugId,
    name: drug.name,
    zhName: drug.zhName,
    locale: locale,
  );
}

String getDrugSecondaryNameFromParts({
  String? drugId,
  required String name,
  String? zhName,
  required VlLocale locale,
}) {
  final primary = getDrugPrimaryNameFromParts(
    drugId: drugId,
    name: name,
    zhName: zhName,
    locale: locale,
  );
  if (name.isNotEmpty && name != primary) {
    return name;
  }
  return '';
}

String getDrugSecondaryName(DrugRecord? drug, VlLocale locale) {
  if (drug == null) return '';
  return getDrugSecondaryNameFromParts(
    drugId: drug.drugId,
    name: drug.name,
    zhName: drug.zhName,
    locale: locale,
  );
}

String resolveDisplayDrugName(
  String drugId,
  String fallbackName,
  List<DrugRecord> allDrugs,
  VlLocale locale,
) {
  for (final d in allDrugs) {
    if (d.drugId == drugId) return getDrugPrimaryName(d, locale);
  }
  final msg = getTvpMessages(locale);
  if (drugId.isNotEmpty && msg.hrtDrugNames.containsKey(drugId)) {
    return msg.hrtDrugNames[drugId]!;
  }
  return fallbackName.isNotEmpty ? fallbackName : drugId;
}
