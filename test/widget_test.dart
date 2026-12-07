import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';

void main() {
  testWidgets('boots', (tester) async {
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({
        'disclaimerAccepted': true,
        'onboardingCompletedVersion': 1,
      }),
    });
    final c = ValenceAppController();
    await tester.runAsync(() => c.init(loadBundledAssets: false, presetDrugs: []));
    await tester.pumpWidget(ValenceRootApp(controller: c));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('VALENCE'), findsWidgets);
  });
}
