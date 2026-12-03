import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';

typedef DrugCategoryBucket = ({String id, String label, List<DrugRecord> drugs});

String resolveDrugSourceLabel(
  String id,
  VlLocale loc,
  TvpMessages msg,
) {
  final ls = msg.librarySafety;
  if (id == 'hrt') return ls.sourceGeneralLabel;
  if (id == 'journal') return ls.sourceJournalLabel;
  return msg.drugSources[id] ?? id;
}

String resolveJournalGroupShortLabel(JournalGroup group, VlLocale loc) =>
    getTvpMessages(loc).librarySafety.journalShortLabel(group);

List<DrugCategoryBucket> resolveDrugCategories({
  required ValenceAppController ctrl,
  required Set<JournalGroup> visibleJournalGroups,
  required String activeSource,
  required String queryLower,
  required VlLocale loc,
  required TvpMessages msg,
}) {
  final ls = msg.librarySafety;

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
        label: ls.generalOtcCategory,
        drugs: generalOtc,
      ));
    }
    if (generalRx.isNotEmpty) {
      categories.add((
        id: 'general:prescription',
        label: ls.generalRxCategory,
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
