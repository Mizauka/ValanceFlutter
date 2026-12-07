import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/ui/views/dose_form_view.dart';

import 'support/drug_data_test_loader.dart';

void main() {
  testWidgets('records a dose through the add-dose form', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({
        'disclaimerAccepted': true,
        'onboardingCompletedVersion': 1,
      }),
    });

    final hrt = decodeDrugDataSync(ValenceDrugAssets.hrtDrugs);
    final controller = ValenceAppController();
    await tester.runAsync(
      () => controller.init(
        presetDrugs: hrt is List ? hrt : hrt['drugs'] as List,
        loadBundledAssets: false,
      ),
    );
    controller.locale.setLocale(VlLocalePreference.zhTW);

    await tester.pumpWidget(ValenceRootApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));
    controller.workbench.openAddDoseTab(locale: VlLocale.zhTW);
    await tester.pump(const Duration(milliseconds: 500));

    final drug = find.descendant(
      of: find.byType(DoseFormView),
      matching: find.textContaining('雌二醇'),
    );
    expect(drug, findsWidgets);
    await tester.tap(drug.first);
    await tester.pump(const Duration(milliseconds: 500));

    final amountField = find.descendant(
      of: find.byType(DoseFormView),
      matching: find.byType(EditableText),
    );
    expect(amountField, findsNWidgets(2));
    await tester.enterText(amountField.last, '2');
    await tester.pump(const Duration(milliseconds: 200));

    final save = find.text(controller.messages.doseForm.saveAndViewBtn);
    expect(save, findsOneWidget);
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 800));

    expect(controller.engine.doses, hasLength(1));
    expect(controller.engine.doses.first.doseAmount, closeTo(2, 1e-6));
    await tester.pump(const Duration(seconds: 3));
  });
}
