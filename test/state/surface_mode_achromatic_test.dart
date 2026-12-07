import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/state/app_preferences_store.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/valence_theme_controller.dart';
import 'package:valence_app/state/workbench_store.dart';

import '../support/drug_data_test_loader.dart';

void _expectAchromatic(Color c, String label) {
  final r = (c.r * 255).round();
  final g = (c.g * 255).round();
  final b = (c.b * 255).round();
  expect(
    r == g && g == b,
    isTrue,
    reason: '$label must have 0% saturation (R==G==B), got ($r, $g, $b)',
  );
}

void _expectAllNeutralTokensAchromatic(VlThemeTokens t, String contextLabel) {
  final neutralEntries = <(String, Color)>[
    ('bgBase', t.bgBase),
    ('bgEditor', t.bgEditor),
    ('bgSurface', t.bgSurface),
    ('bgActivity', t.bgActivity),
    ('bgTitlebar', t.bgTitlebar),
    ('bgSidebar', t.bgSidebar),
    ('bgElevated', t.bgElevated),
    ('bgChip', t.bgChip),
    ('bgHover', t.bgHover),
    ('bgStatusbar', t.bgStatusbar),
    ('dividerHairline', t.dividerHairline),
    ('dividerStrong', t.dividerStrong),
    ('textPrimary', t.textPrimary),
    ('textSecondary', t.textSecondary),
    ('textMuted', t.textMuted),
    ('textProse', t.textProse),
    ('textStatusbar', t.textStatusbar),
    ('scrollbarThumb', t.scrollbarThumb),
    ('sashHandle', t.sashHandle),
  ];
  for (final (name, color) in neutralEntries) {
    _expectAchromatic(color, '$contextLabel.$name');
  }
}

bool _hasChroma(Color c) {
  final r = (c.r * 255).round();
  final g = (c.g * 255).round();
  final b = (c.b * 255).round();
  return r != g || g != b;
}

void main() {
  group('ValenceThemeController non-Monet achromatic surface modes', () {
    test(
      'Simple and OLED desaturate every surface, card, dock, and chrome token across all palettes',
      () {
        final paletteIds = <String>[
          for (final p in kStandardPalettes) p.id,
          for (final p in kPridePalettes) p.id,
          'monet',
        ];
        final monetSeeds = ['#E11D48', '#2563EB', '#16A34A', '#FA871E'];

        for (final pref in [VlThemePreference.light, VlThemePreference.dark]) {
          for (final paletteId in paletteIds) {
            final seeds = paletteId == 'monet' ? monetSeeds : ['#FA871E'];
            for (final seed in seeds) {
              for (final surfaceMode in [
                VlSurfaceMode.simple,
                VlSurfaceMode.oled,
              ]) {
                final ctrl = ValenceThemeController(
                  defaultTheme: pref,
                  defaultPalette: paletteId,
                  defaultMonetSeed: seed,
                  defaultSurfaceMode: surfaceMode,
                );
                addTearDown(ctrl.dispose);

                final label = '${pref.name}/$paletteId/$seed/${surfaceMode.name}';
                final t = ctrl.tokens;
                _expectAllNeutralTokensAchromatic(t, label);

                // Accent colors remain saturated so palette identity is preserved.
                expect(_hasChroma(t.primary.base), isTrue, reason: '$label.primary.base');
                expect(_hasChroma(t.secondary.base), isTrue, reason: '$label.secondary.base');

                // Material theme surfaces also stay strictly achromatic.
                final m = ctrl.materialTheme;
                _expectAchromatic(m.scaffoldBackgroundColor, '$label.scaffold');
                _expectAchromatic(m.cardColor, '$label.cardColor');
                _expectAchromatic(m.canvasColor, '$label.canvasColor');
                _expectAchromatic(m.dividerColor, '$label.dividerColor');
                _expectAchromatic(m.colorScheme.surface, '$label.cs.surface');
                _expectAchromatic(
                  m.colorScheme.surfaceContainerLowest,
                  '$label.cs.lowest',
                );
                _expectAchromatic(
                  m.colorScheme.surfaceContainerLow,
                  '$label.cs.low',
                );
                _expectAchromatic(
                  m.colorScheme.surfaceContainer,
                  '$label.cs.container',
                );
                _expectAchromatic(
                  m.colorScheme.surfaceContainerHigh,
                  '$label.cs.high',
                );
                _expectAchromatic(
                  m.colorScheme.surfaceContainerHighest,
                  '$label.cs.highest',
                );

                // Distinct card & dock hierarchy against page backdrop.
                expect(t.bgSurface, isNot(equals(t.bgBase)), reason: '$label card contrast');
                expect(t.bgActivity, isNot(equals(t.bgBase)), reason: '$label dock contrast');
                expect(
                  t.bgElevated,
                  isNot(equals(t.bgActivity)),
                  reason: '$label embedded dock track contrast',
                );

                if (pref == VlThemePreference.dark &&
                    surfaceMode == VlSurfaceMode.oled) {
                  expect(t.bgBase, const Color(0xFF000000));
                  expect(t.bgSurface, const Color(0xFF121212));
                  expect(t.bgActivity, const Color(0xFF0E0E0E));
                  expect(t.bgElevated, const Color(0xFF1A1A1A));
                }
              }
            }
          }
        }
      },
    );

    test('Monet surface mode keeps palette-tinted surfaces and switching updates cache', () {
      final ctrl = ValenceThemeController(
        defaultTheme: VlThemePreference.dark,
        defaultPalette: 'monet',
        defaultMonetSeed: '#E11D48',
        defaultSurfaceMode: VlSurfaceMode.monet,
      );
      addTearDown(ctrl.dispose);

      // Monet mode retains hue tint on surfaces.
      expect(_hasChroma(ctrl.tokens.bgBase), isTrue);
      expect(_hasChroma(ctrl.tokens.bgSurface), isTrue);
      expect(_hasChroma(ctrl.tokens.bgActivity), isTrue);
      expect(_hasChroma(ctrl.tokens.bgElevated), isTrue);

      // Switch to Simple -> all neutral surfaces become 0% saturation immediately.
      ctrl.setSurfaceMode(VlSurfaceMode.simple);
      _expectAllNeutralTokensAchromatic(ctrl.tokens, 'switched-simple');
      expect(ctrl.tokens.bgBase, const Color(0xFF141414));

      // Switch to OLED -> pure black base + neutral dark gray cards & dock.
      ctrl.setSurfaceMode(VlSurfaceMode.oled);
      _expectAllNeutralTokensAchromatic(ctrl.tokens, 'switched-oled');
      expect(ctrl.tokens.bgBase, const Color(0xFF000000));
      expect(ctrl.materialTheme.scaffoldBackgroundColor, const Color(0xFF000000));

      // Switch back to Monet -> tinted surfaces return.
      ctrl.setSurfaceMode(VlSurfaceMode.monet);
      expect(_hasChroma(ctrl.tokens.bgSurface), isTrue);
      expect(_hasChroma(ctrl.tokens.bgActivity), isTrue);
    });
  });

  group('Rendered cards and bottom dock are achromatic in Simple & OLED', () {
    Future<ValenceAppController> bootApp({
      required VlThemePreference themePref,
      required VlSurfaceMode surfaceMode,
    }) async {
      SharedPreferences.setMockInitialValues({
        AppPreferencesStore.storageKey: jsonEncode({
          'disclaimerAccepted': true,
          'onboardingCompletedVersion':
              AppPreferencesStore.currentOnboardingVersion,
          'enabledJournalGroups': ['common'],
        }),
      });
      final hrt = loadDrugDataListSync(ValenceDrugAssets.hrtDrugs);
      final journalRaw = jsonDecode(
        File('test/fixtures/journalDrugs.json').readAsStringSync(),
      );
      final journal = journalRaw is List
          ? journalRaw
          : (journalRaw['drugs'] as List);
      final ctrl = ValenceAppController();
      await ctrl.init(
        presetDrugs: [...hrt, ...journal],
        ddiConfigJson: loadBundledDdiConfigJsonSync(),
        loadBundledAssets: false,
      );
      ctrl.locale.setLocale(VlLocalePreference.zhCN);
      ctrl.theme.setThemePreference(themePref);
      ctrl.theme.setMonetSeed('#E11D48');
      ctrl.theme.setSurfaceMode(surfaceMode);
      return ctrl;
    }

    for (final cfg in [
      (VlThemePreference.light, VlSurfaceMode.simple, 'light-simple'),
      (VlThemePreference.dark, VlSurfaceMode.simple, 'dark-simple'),
      (VlThemePreference.dark, VlSurfaceMode.oled, 'dark-oled'),
    ]) {
      testWidgets(
        'Mobile shell cards, VlDockSheet, and VlBottomDock have 0% saturation (${cfg.$3})',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.reset);

          final ctrl = await bootApp(themePref: cfg.$1, surfaceMode: cfg.$2);
          addTearDown(ctrl.dispose);

          await tester.pumpWidget(ValenceRootApp(controller: ctrl));
          await tester.pumpAndSettle();

          // Switch to Planning tab to inspect rendered top Inventory card & bottom dock.
          ctrl.workbench.setMobileTab(MobileTab.help);
          await tester.pumpAndSettle();

          final dockFinder = find.byType(VlBottomDock);
          expect(dockFinder, findsOneWidget);
          final dockWidget = tester.widget<VlBottomDock>(dockFinder);
          expect(dockWidget.embeddedTrackColor, isNotNull);
          _expectAchromatic(
            dockWidget.embeddedTrackColor!,
            '${cfg.$3}.VlBottomDock.embeddedTrackColor',
          );

          // Check VlDockSheet context tokens are strictly achromatic.
          final dockSheetFinder = find.byType(VlDockSheet);
          expect(dockSheetFinder, findsOneWidget);
          final dockCtx = tester.element(dockSheetFinder);
          _expectAllNeutralTokensAchromatic(dockCtx.vl, '${cfg.$3}.context.vl');

          // Check Medication Inventory card background color at top of Planning.
          final invCardFinder = find.byKey(
            const ValueKey('planning-open-inventory-card'),
          );
          expect(invCardFinder, findsOneWidget);
          final invContainer = tester.widget<Container>(
            find
                .descendant(
                  of: invCardFinder,
                  matching: find.byType(Container),
                )
                .first,
          );
          final invColor =
              invContainer.color ??
              (invContainer.decoration is BoxDecoration
                  ? (invContainer.decoration! as BoxDecoration).color
                  : null);
          expect(invColor, isNotNull);
          _expectAchromatic(invColor!, '${cfg.$3}.inventoryCard.bg');

          // Open mobile sidebar -> Tools and verify rendered tool cards are achromatic.
          ctrl.workbench.setMobileDrawerOpen(true);
          ctrl.workbench.setMobileDrawerSection(MobileDrawerSection.tools);
          await tester.pumpAndSettle();

          final toolCardFinder = find.byKey(
            const ValueKey('tool-card-interactions'),
          );
          expect(toolCardFinder, findsOneWidget);
          final cardContainer = tester.widget<Container>(
            find
                .descendant(
                  of: toolCardFinder,
                  matching: find.byType(Container),
                )
                .first,
          );
          final cardColor =
              cardContainer.color ??
              (cardContainer.decoration is BoxDecoration
                  ? (cardContainer.decoration! as BoxDecoration).color
                  : null);
          expect(cardColor, isNotNull);
          _expectAchromatic(cardColor!, '${cfg.$3}.toolCard.bg');
        },
      );
    }
  });
}
