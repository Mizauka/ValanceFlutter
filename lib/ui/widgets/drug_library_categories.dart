import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import 'journal_library_settings.dart' show JournalCategoryCopy;

typedef DrugCategoryBucket = ({String id, String label, List<DrugRecord> drugs});

String resolveDrugSourceLabel(
  String id,
  VlLocale loc,
  TvpMessages msg,
) {
  final zh = loc == VlLocale.zhCN || loc == VlLocale.zhTW;
  if (id == 'hrt') {
    return zh
        ? '一般'
        : loc == VlLocale.ja
        ? '一般'
        : 'General';
  }
  if (id == 'journal') {
    return zh
        ? '精神类'
        : loc == VlLocale.ja
        ? '精神'
        : 'Psychoactive';
  }
  return msg.drugSources[id] ?? id;
}

String resolveJournalGroupShortLabel(JournalGroup group, VlLocale loc) {
  final zh = loc == VlLocale.zhCN || loc == VlLocale.zhTW;
  return switch (group) {
    JournalGroup.common => zh ? '一般' : 'General',
    JournalGroup.prescription => zh ? '一般处方' : 'Prescription',
    JournalGroup.chinaClass2 => zh ? '二类' : 'Class II',
    JournalGroup.chinaClass1 => zh ? '一类' : 'Class I',
    JournalGroup.blackZone => JournalCategoryCopy.forLocale(loc, group).label,
  };
}

List<DrugCategoryBucket> resolveDrugCategories({
  required ValenceAppController ctrl,
  required Set<JournalGroup> visibleJournalGroups,
  required String activeSource,
  required String queryLower,
  required VlLocale loc,
  required TvpMessages msg,
}) {
  final zh = loc == VlLocale.zhCN || loc == VlLocale.zhTW;
  final ja = loc == VlLocale.ja;

  final filtered = ctrl.engine.allDrugs.where((d) {
    if (d.source == DrugSource.journal &&
        (d.journalGroup == null ||
            !visibleJournalGroups.contains(d.journalGroup))) {
      return false;
    }
    if (activeSource == 'hrt' && d.source != DrugSource.hrt) {
      return false;
    }
    if (activeSource == 'journal' && d.source != DrugSource.journal) {
      return false;
    }
    if (activeSource == 'custom' && d.source != DrugSource.custom) {
      return false;
    }
    return ctrl.engine.matchesDrugQuery(d, queryLower);
  }).toList();

  final categories = <DrugCategoryBucket>[];
  final hrt = filtered
      .where(
        (d) =>
            d.source == DrugSource.hrt &&
            (d.generalGroup == null || d.generalGroup == 'hrt'),
      )
      .toList();
  final generalOtc = filtered
      .where((d) => d.source == DrugSource.hrt && d.generalGroup == 'otc')
      .toList();
  final generalRx = filtered
      .where(
        (d) => d.source == DrugSource.hrt && d.generalGroup == 'prescription',
      )
      .toList();
  final custom = filtered.where((d) => d.source == DrugSource.custom).toList();

  if (activeSource == 'all' || activeSource == 'hrt') {
    if (hrt.isNotEmpty) {
      categories.add((id: 'hrt', label: 'HRT', drugs: hrt));
    }
    if (generalOtc.isNotEmpty) {
      categories.add((
        id: 'general:otc',
        label: zh
            ? '一般非处方与补剂'
            : ja
            ? '一般OTC・サプリメント'
            : 'General OTC & Supplements',
        drugs: generalOtc,
      ));
    }
    if (generalRx.isNotEmpty) {
      categories.add((
        id: 'general:prescription',
        label: zh
            ? '一般处方药'
            : ja
            ? '一般処方薬'
            : 'General Prescriptions',
        drugs: generalRx,
      ));
    }
  }

  if (activeSource == 'all' || activeSource == 'journal') {
    for (final group in const [
      JournalGroup.common,
      JournalGroup.prescription,
      JournalGroup.chinaClass2,
      JournalGroup.chinaClass1,
      JournalGroup.blackZone,
    ]) {
      if (!visibleJournalGroups.contains(group)) continue;
      final drugs = filtered
          .where((d) => d.source == DrugSource.journal && d.journalGroup == group)
          .toList();
      if (drugs.isEmpty) continue;
      categories.add((
        id: 'journal:${group.id}',
        label: resolveJournalGroupShortLabel(group, loc),
        drugs: drugs,
      ));
    }
  }

  if (custom.isNotEmpty && (activeSource == 'all' || activeSource == 'custom')) {
    categories.add((
      id: 'custom',
      label: resolveDrugSourceLabel('custom', loc, msg),
      drugs: custom,
    ));
  }

  return categories;
}
