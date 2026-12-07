import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/package_insert_repository.dart';
import 'package:valence_app/ui/views/drug_detail_view.dart';
import 'package:valence_app/ui/views/drug_insert_section.dart';

void main() {
  testWidgets(
    'DrugDetailView renders calibrated Reference Dosage Tiers and lazy-loaded Package Insert card',
    (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      PackageInsertRepository.instance.clearCache();

      SharedPreferences.setMockInitialValues({
        'valence-app-preferences-v1': jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion': 1,
        }),
      });
      final ctrl = ValenceAppController();
      addTearDown(ctrl.dispose);

      await tester.runAsync(() => ctrl.init(loadBundledAssets: true));
      ctrl.locale.setLocale(VlLocalePreference.zhCN);

      await tester.pumpWidget(
        ValenceScope(
          controller: ctrl,
          child: MaterialApp(
            theme: ctrl.theme.materialTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(12),
                child: DrugDetailView(drugId: 'hrt_cpa'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Reference Dosage Tiers card shows calibrated CPA tiers (6.25 / 12.5 / 25 / 100 mg)
      expect(find.byType(DrugDosageTiersCard), findsOneWidget);
      expect(find.text('参考用药区间'), findsOneWidget);
      expect(find.text('12.5 mg'), findsOneWidget);

      // Lazy-loaded Package Insert card renders EMA PRAC guideline & Boxed Warning
      expect(find.byType(DrugPackageInsertCard), findsOneWidget);
      expect(find.text('药品说明书与用药参考'), findsOneWidget);
      expect(find.text('黑框警告 (Boxed Warning)'), findsOneWidget);
      expect(find.text('查看官方原文'), findsOneWidget);
      expect(find.textContaining('meningioma'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
