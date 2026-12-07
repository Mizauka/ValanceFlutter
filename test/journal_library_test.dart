import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/state/app_scope.dart';

import 'support/drug_data_test_loader.dart';

void main() {
  test('DDI visibility follows enabled journal categories', () async {
    SharedPreferences.setMockInitialValues({});
    final hrt = jsonDecode(
      readDrugDataTextSync(ValenceDrugAssets.hrtDrugs),
    ) as List<dynamic>;
    final journal = jsonDecode(
      File('test/fixtures/journalDrugs.json').readAsStringSync(),
    ) as List<dynamic>;
    final ddi = loadBundledDdiConfigJsonSync();
    final controller = ValenceAppController();
    await controller.init(
      presetDrugs: [...hrt, ...journal],
      ddiConfigJson: ddi,
      loadBundledAssets: false,
    );

    // Fresh installs start with psychoactive groups disabled until confirmed.
    expect(controller.prefs.isJournalGroupEnabled(JournalGroup.common), isFalse);
    expect(controller.visibleDdiInteractions, isEmpty);
    controller.prefs.setJournalGroupEnabled(JournalGroup.common, true);
    expect(controller.visibleDdiInteractions, isNotEmpty);
    controller.prefs.setJournalGroupEnabled(JournalGroup.common, false);
    expect(controller.visibleDdiInteractions, isEmpty);
    controller.prefs.setJournalGroupEnabled(JournalGroup.common, true);
    expect(controller.visibleDdiInteractions, isNotEmpty);
    expect(
      controller.visibleDdiInteractions.every(
        (item) =>
            controller.visibleDdiClassIds.contains(item.a) &&
            controller.visibleDdiClassIds.contains(item.b),
      ),
      isTrue,
    );
  });

  test(
    'a black-zone unlock is hidden again unless the group was enabled',
    () async {
      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'blackZoneUnlocked': true,
          'journalGroups': ['common'],
        }),
      });
      final controller = ValenceAppController();
      await controller.init(presetDrugs: const [], loadBundledAssets: false);
      expect(controller.prefs.blackZoneUnlocked, isFalse);
    },
  );

  test(
    'journal categories and custom drug sets persist independently',
    () async {
      SharedPreferences.setMockInitialValues({});
      final controller = ValenceAppController();
      await controller.init(presetDrugs: const [], loadBundledAssets: false);

      controller.prefs.setJournalGroupEnabled(JournalGroup.common, true);
      expect(
        controller.prefs.isJournalGroupEnabled(JournalGroup.common),
        isTrue,
      );
      expect(controller.prefs.anyJournalGroupEnabled, isTrue);
      expect(controller.prefs.showJournalDrugs, isTrue);

      final raw = jsonDecode(
        readDrugDataTextSync(ValenceDrugAssets.journalCommon),
      ) as List<dynamic>;
      final imported = await controller.engine.importCustomDrugSet(
        'My set',
        jsonEncode(raw),
      );
      expect(imported, raw.length);
      expect(controller.engine.customDrugSetNames, contains('My set'));
      expect(
        controller.engine.allDrugs.any((d) => d.source == DrugSource.custom),
        isTrue,
      );

      await controller.engine.deleteCustomDrugSet('My set');
      expect(controller.engine.customDrugSetNames, isEmpty);
    },
  );
}
