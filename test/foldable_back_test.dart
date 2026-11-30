import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/workbench_store.dart';

void main() {
  testWidgets('foldable dual back restores the previous navigation state', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 820);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'valence-app-preferences-v1': jsonEncode({'disclaimerAccepted': true}),
    });

    final controller = ValenceAppController();
    addTearDown(controller.dispose);
    await tester.runAsync(
      () => controller.init(presetDrugs: const [], loadBundledAssets: false),
    );
    await tester.pumpWidget(ValenceRootApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));

    final wb = controller.workbench;
    expect(wb.viewportTier, ViewportTier.dual);
    expect(wb.dualSide, DualActiveSide.left);

    const codec = StandardMethodCodec();
    Future<void> send(String method, [Map<String, Object?>? args]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.backGesture.name,
        codec.encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );
    }

    Future<void> systemBack() async {
      final event = <String, Object?>{
        'progress': 0.0,
        'touchOffset': <double>[100, 500],
        'swipeEdge': 1,
      };
      await send('startBackGesture', event);
      await send('updateBackGestureProgress', {...event, 'progress': 0.5});
      await send('commitBackGesture');
      await tester.pump(const Duration(milliseconds: 100));
    }

    final initialSection = wb.activitySection;
    wb.setActivitySection(ActivitySection.settings);
    await tester.pump();
    expect(wb.activitySection, ActivitySection.settings);
    expect(wb.canGoBack, isTrue);

    await systemBack();
    expect(wb.activitySection, initialSection);
    expect(wb.dualSide, DualActiveSide.left);
    expect(wb.canGoBack, isFalse);

    wb.openCreditsTab(controller.locale.locale);
    await tester.pump();
    expect(wb.activeTab.id, 'credits');
    expect(wb.canGoBack, isTrue);

    await systemBack();
    expect(wb.activeTab.id, 'curve');
    expect(wb.openTabs.any((t) => t.id == 'credits'), isFalse);
    expect(tester.takeException(), isNull);
  });
}
