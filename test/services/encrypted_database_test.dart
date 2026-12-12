import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/common.dart' show SqliteException;
import 'package:valence_app/engine/index.dart';
import 'package:valence_app/i18n/i18n.dart';
import 'package:valence_app/main.dart';
import 'package:valence_app/services/database/database_connection_io.dart';
import 'package:valence_app/services/database/encryption_key_service.dart';
import 'package:valence_app/services/database/sqlite_encryption.dart';
import 'package:valence_app/services/database/valence_database.dart';
import 'package:valence_app/services/database/vault_key_storage_io.dart';
import 'package:valence_app/state/app_scope.dart';
import 'package:valence_app/state/legacy_prefs_migration.dart';
import 'package:valence_app/state/workbench_store.dart';

import '../support/drug_data_test_loader.dart';

/// Simulates native asynchronous PBKDF2 latency (e.g. Win32 CNG / Android JCA)
/// so UI dialogs render their `busy = true` loading state across multiple frames
/// before popping and triggering ancestor rebuilds.
class _DelayedNativePbkdf2Backend extends InMemorySecureKeyBackend {
  @override
  Future<List<int>?> derivePbkdf2Sha256({
    required String passphrase,
    required List<int> salt,
    required int iterations,
    int keyLengthBytes = 32,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final bytes = utf8.encode('$passphrase|${salt.length}|$iterations');
    return List<int>.generate(
      keyLengthBytes,
      (i) => bytes[i % bytes.length] ^ ((i * 31) & 0xFF),
      growable: false,
    );
  }
}

void main() {
  group('SQLite3MultipleCiphers + Drift disk encryption', () {
    test(
      'encrypts database bytes on disk, rejects wrong key, and reopens with right key',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'valence_enc_test_',
        );
        addTearDown(() async {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        });

        final dbFile = File(p.join(tempDir.path, 'vault.db'));
        const keyA =
            'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90';
        const keyB =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';

        // 1. Create encrypted DB on disk & insert sensitive records
        final db1 = ValenceDatabase(
          openEncryptedFileDatabaseSync(dbFile, keyA),
        );
        final cipher = await db1.readActiveCipherName();
        expect(cipher, isNotNull);
        expect(cipher!.isNotEmpty, isTrue);

        await db1.saveUserProfile(weightKg: 62.5, calibrationModel: 'linear');
        await db1.replaceAllDoses([
          DbDosesCompanion.insert(
            doseId: 'secret-dose-001',
            drugId: 'estradiol_valerate',
            doseAmountMg: 5.0,
            timestampH: 500123.5,
            route: 'im',
            extrasJson: const Value('{"note":"sensitive-injection-record"}'),
          ),
        ]);
        await db1.replaceAllFeelings([
          DbFeelingsCompanion.insert(
            id: 'feeling-secret-1',
            timeH: 500124.0,
            valence: 0.4,
            arousal: 0.2,
            spread: 0.1,
            note: const Value('very-private-emotional-diary-entry'),
            payloadJson: jsonEncode({
              'note': 'very-private-emotional-diary-entry',
            }),
          ),
        ]);
        await db1.setKv(
          ValenceDatabase.kvAppPreferences,
          jsonEncode({
            'hrtTarget': {'mode': 'feminizing'},
          }),
        );
        await db1.close();

        // 2. Inspect raw bytes on disk: MUST NOT be plaintext SQLite or contain any secrets!
        expect(dbFile.existsSync(), isTrue);
        final rawBytes = await dbFile.readAsBytes();
        expect(rawBytes.length, greaterThan(4096));

        final asciiView = String.fromCharCodes(rawBytes);
        expect(asciiView.startsWith('SQLite format 3'), isFalse);
        expect(asciiView.contains('SQLite format 3'), isFalse);
        expect(asciiView.contains('secret-dose-001'), isFalse);
        expect(asciiView.contains('estradiol_valerate'), isFalse);
        expect(asciiView.contains('sensitive-injection-record'), isFalse);
        expect(asciiView.contains('very-private-emotional-diary-entry'), isFalse);
        expect(asciiView.contains('feminizing'), isFalse);

        // 3. Wrong key MUST fail decryption cleanly
        final wrongDb = ValenceDatabase(
          openEncryptedFileDatabaseSync(dbFile, keyB),
        );
        await expectLater(
          () => wrongDb.loadDoses(),
          throwsA(isA<SqliteException>()),
        );
        await wrongDb.close();

        // 4. Correct key decrypts and restores every record faithfully
        final db2 = ValenceDatabase(
          openEncryptedFileDatabaseSync(dbFile, keyA),
        );
        final profile = await db2.loadUserProfile();
        expect(profile?.weightKg, closeTo(62.5, 1e-6));
        expect(profile?.calibrationModel, 'linear');
        final doses = await db2.loadDoses();
        expect(doses, hasLength(1));
        expect(doses.first.doseId, 'secret-dose-001');
        expect(doses.first.drugId, 'estradiol_valerate');
        final feelings = await db2.loadFeelings();
        expect(feelings, hasLength(1));
        expect(feelings.first.note, 'very-private-emotional-diary-entry');
        final prefRaw = await db2.getKv(ValenceDatabase.kvAppPreferences);
        expect(prefRaw, contains('feminizing'));
        await db2.close();
      },
    );

    test('rejects invalid hex keys before touching SQLite', () {
      expect(SqliteEncryption.isValidHexKey('short'), isFalse);
      expect(
        SqliteEncryption.isValidHexKey("'; DROP TABLE db_doses; --"),
        isFalse,
      );
      expect(
        SqliteEncryption.isValidHexKey(
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        ),
        isTrue,
      );
    });
  });

  group('EncryptionKeyService envelope key management', () {
    test(
      'auto key -> enable passphrase lock -> unlock -> change -> disable lifecycle',
      () async {
        final backend = InMemorySecureKeyBackend();
        final svc = EncryptionKeyService(backend: backend, kdfIterations: 1200);

        // 1. Fresh launch creates a 256-bit auto DEK
        final boot1 = await svc.inspectOrAcquireAutoKey();
        expect(boot1.status, VaultLockStatus.unlockedAuto);
        expect(boot1.hexKey, isNotNull);
        expect(SqliteEncryption.isValidHexKey(boot1.hexKey!), isTrue);
        final originalDek = boot1.hexKey!;

        // Subsequent launch reuses the exact same DEK
        final boot2 = await svc.inspectOrAcquireAutoKey();
        expect(boot2.status, VaultLockStatus.unlockedAuto);
        expect(boot2.hexKey, originalDek);

        // 2. Enable passphrase lock: raw DEK is deleted, wrapped envelope stored
        await svc.enablePassphraseLock(
          activeHexKey: originalDek,
          newPassphrase: 'my-strong-passphrase',
        );
        expect(
          backend.debugSnapshot.containsKey(
            EncryptionKeyService.rawDekStorageKey,
          ),
          isFalse,
        );
        expect(
          backend.debugSnapshot.containsKey(
            EncryptionKeyService.wrappedDekStorageKey,
          ),
          isTrue,
        );

        // Next startup sees lockedByPassphrase and MUST NOT return a key
        final bootLocked = await svc.inspectOrAcquireAutoKey();
        expect(bootLocked.status, VaultLockStatus.lockedByPassphrase);
        expect(bootLocked.hexKey, isNull);

        // 3. Wrong passphrase rejected; correct passphrase returns exact original DEK
        expect(await svc.unlockWithPassphrase('wrong-pass'), isNull);
        expect(
          await svc.unlockWithPassphrase('my-strong-passphrase'),
          originalDek,
        );

        // 4. Change passphrase
        expect(
          await svc.changePassphrase(
            currentPassphrase: 'wrong-pass',
            newPassphrase: 'new-pass-2026',
          ),
          isFalse,
        );
        expect(
          await svc.changePassphrase(
            currentPassphrase: 'my-strong-passphrase',
            newPassphrase: 'new-pass-2026',
          ),
          isTrue,
        );
        expect(await svc.unlockWithPassphrase('my-strong-passphrase'), isNull);
        expect(await svc.unlockWithPassphrase('new-pass-2026'), originalDek);

        // 5. Disable passphrase lock restores auto DEK and deletes wrapped envelope
        expect(
          await svc.disablePassphraseLock(currentPassphrase: 'wrong'),
          isFalse,
        );
        expect(
          await svc.disablePassphraseLock(currentPassphrase: 'new-pass-2026'),
          isTrue,
        );
        expect(
          backend.debugSnapshot.containsKey(
            EncryptionKeyService.wrappedDekStorageKey,
          ),
          isFalse,
        );
        expect(
          backend.debugSnapshot[EncryptionKeyService.rawDekStorageKey],
          originalDek,
        );

        final bootAfterDisable = await svc.inspectOrAcquireAutoKey();
        expect(bootAfterDisable.status, VaultLockStatus.unlockedAuto);
        expect(bootAfterDisable.hexKey, originalDek);
      },
    );

    test(
      'PlatformSecureKeyBackend invokes valence/vault_storage read/write/delete/pbkdf2/blur protocol',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final store = <String, String>{};
        bool? blurPrefSent;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          PlatformSecureKeyBackend.defaultChannel,
          (call) async {
            final args = Map<String, Object?>.from(call.arguments as Map);
            switch (call.method) {
              case 'read':
                return store[args['key'] as String];
              case 'write':
                store[args['key'] as String] = args['value'] as String;
                return null;
              case 'delete':
                store.remove(args['key'] as String);
                return null;
              case 'pbkdf2Sha256':
                final keyLen = args['keyLength'] as int;
                return Uint8List.fromList(List<int>.filled(keyLen, 0xAB));
              case 'setPrivacyBlurEnabled':
                blurPrefSent = args['enabled'] as bool;
                return null;
              default:
                throw MissingPluginException();
            }
          },
        );
        addTearDown(() {
          messenger.setMockMethodCallHandler(
            PlatformSecureKeyBackend.defaultChannel,
            null,
          );
        });

        final backend = PlatformSecureKeyBackend();
        expect(await backend.read('valence_db_dek_v1'), isNull);
        await backend.write('valence_db_dek_v1', 'deadbeef');
        expect(await backend.read('valence_db_dek_v1'), 'deadbeef');
        await backend.delete('valence_db_dek_v1');
        expect(await backend.read('valence_db_dek_v1'), isNull);

        final derived = await backend.derivePbkdf2Sha256(
          passphrase: 'pass',
          salt: List<int>.filled(16, 1),
          iterations: 1000,
          keyLengthBytes: 32,
        );
        expect(derived, hasLength(32));
        expect(derived!.every((b) => b == 0xAB), isTrue);

        await backend.setNativePrivacyBlurEnabled(false);
        expect(blurPrefSent, isFalse);
      },
    );
  });

  group('Legacy plaintext migration, purge & Passphrase Lock UI', () {
    test(
      'migrates legacy SharedPreferences JSON into encrypted Drift DB and purges all plaintext keys',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'valence_mig_test_',
        );
        addTearDown(() async {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        });
        final dbFile = File(p.join(tempDir.path, 'migrated.db'));

        SharedPreferences.setMockInitialValues({
          // Boot-only UI keys that SHOULD remain
          ValenceAppController.localeStorageKey: 'zhCN',
          ValenceAppController.themeStorageKey: jsonEncode({
            'themePreference': 'dark',
          }),
          // Legacy plaintext user & privacy keys that MUST migrate & be purged
          'valence_user_json': jsonEncode({'weight_kg': 57.5}),
          'valence-weight-kg': 57.5,
          'valence_doses_json': jsonEncode({
            'meta': {'version': 2},
            'weight': 57.5,
            'events': [
              {
                'id': 'mig-dose-1',
                'route': 'oral',
                'ester': 'Estradiol',
                'timeH': 499000.0,
                'doseMG': 2.0,
                'extras': {'drug_id': 'hrt_e2', 'input_unit': 'mg'},
              },
            ],
          }),
          'valence_feelings_json': jsonEncode([
            {
              'id': 'mig-feel-1',
              'timeH': 499001.0,
              'valence': 0.5,
              'arousal': -0.2,
              'spread': 0.1,
              'note': 'migrated-private-note',
              'tags': ['calm'],
            },
          ]),
          'valence-inventory-v1': jsonEncode([
            {
              'id': 'inv-1',
              'drugId': 'hrt_e2',
              'drugName': 'Estradiol',
              'quantity': 28.0,
              'unit': 'mg',
              'updatedAt': '2026-12-01T00:00:00Z',
            },
          ]),
          'valence-substance-colors-v3': jsonEncode({'E2': '#E05246'}),
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
            'customFeelingTags': ['private-tag-alpha'],
          }),
        });

        final prefs = await SharedPreferences.getInstance();
        final hrt =
            decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>;
        final keySvc = EncryptionKeyService.inMemory(kdfIterations: 1000);
        final ctrl = ValenceAppController(keyService: keySvc);
        addTearDown(ctrl.dispose);

        await ctrl.init(
          sharedPrefs: prefs,
          databaseFactory: (hex) =>
              ValenceDatabase(openEncryptedFileDatabaseSync(dbFile, hex)),
          presetDrugs: hrt,
          loadBundledAssets: false,
        );

        // All migrated data is live in stores
        expect(ctrl.engine.weight, closeTo(57.5, 1e-6));
        expect(ctrl.engine.doses.map((d) => d.doseId), contains('mig-dose-1'));
        expect(ctrl.feelings.entries, hasLength(1));
        expect(ctrl.feelings.entries.first.note, 'migrated-private-note');
        expect(ctrl.inventory.items, hasLength(1));
        expect(ctrl.colors.colorMap['E2'], '#E05246');
        expect(ctrl.prefs.disclaimerAccepted, isTrue);
        expect(ctrl.prefs.customFeelingTags, contains('private-tag-alpha'));

        // ALL legacy plaintext keys are purged from SharedPreferences!
        for (final key in LegacyPrefsMigration.allLegacyPlaintextKeys) {
          expect(prefs.containsKey(key), isFalse, reason: 'Key $key must be purged');
        }
        // Boot-only theme/locale keys remain intact
        expect(prefs.getString(ValenceAppController.localeStorageKey), 'zhCN');
        expect(
          prefs.getString(ValenceAppController.themeStorageKey),
          isNotNull,
        );

        // Writing new data MUST NOT recreate plaintext SharedPreferences keys
        await ctrl.engine.addDose(
          const DoseRecord(
            doseId: 'post-migration-dose-2',
            drugId: 'hrt_e2',
            doseAmount: 4.0,
            timestamp: 499005.0,
            route: 'oral',
          ),
        );
        await ctrl.engine.flush();
        for (final key in LegacyPrefsMigration.allLegacyPlaintextKeys) {
          expect(prefs.containsKey(key), isFalse);
        }

        // Disk DB bytes contain ZERO plaintext secrets
        final rawText = String.fromCharCodes(await dbFile.readAsBytes());
        expect(rawText.contains('mig-dose-1'), isFalse);
        expect(rawText.contains('post-migration-dose-2'), isFalse);
        expect(rawText.contains('migrated-private-note'), isFalse);
        expect(rawText.contains('private-tag-alpha'), isFalse);
      },
    );

    testWidgets(
      'App Passphrase Lock gates ValenceRootApp behind VaultLockScreen and decrypts on correct passphrase',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final tempDir = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('valence_lock_ui_'),
        ))!;
        addTearDown(
          () => tester.runAsync(() async {
            if (tempDir.existsSync()) {
              await tempDir.delete(recursive: true);
            }
          }),
        );
        final dbFile = File(p.join(tempDir.path, 'locked_vault.db'));

        SharedPreferences.setMockInitialValues({
          ValenceAppController.localeStorageKey: 'zhCN',
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        final hrt =
            decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>;
        final keySvc = EncryptionKeyService.inMemory(kdfIterations: 1000);
        final ctrl = ValenceAppController(keyService: keySvc);
        addTearDown(ctrl.dispose);

        await tester.runAsync(() async {
          await ctrl.init(
            databaseFactory: (hex) =>
                ValenceDatabase(openEncryptedFileDatabaseSync(dbFile, hex)),
            presetDrugs: hrt,
            loadBundledAssets: false,
          );
          await ctrl.engine.addDose(
            const DoseRecord(
              doseId: 'locked-secret-dose',
              drugId: 'hrt_e2',
              doseAmount: 3.0,
              timestamp: 499500.0,
              route: 'oral',
            ),
          );
          await ctrl.engine.flush();
          await ctrl.enablePassphraseLock('pass-9876');
          await ctrl.lockVaultNow();
        });

        expect(ctrl.isVaultLocked, isTrue);
        expect(ctrl.engine.doses, isEmpty);

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pump(const Duration(milliseconds: 300));

        // Lock screen is rendered instead of ValenceShell
        expect(find.byKey(const ValueKey('vault-lock-screen')), findsOneWidget);

        // Wrong passphrase stays locked and displays inline error
        await tester.enterText(
          find.byKey(const ValueKey('vault-unlock-input')),
          'wrong-pass',
        );
        await tester.tap(find.byKey(const ValueKey('vault-unlock-submit-btn')));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        expect(ctrl.isVaultLocked, isTrue);
        expect(
          find.text(ctrl.messages.vaultSecurity.wrongPassphraseError),
          findsOneWidget,
        );

        // Correct passphrase unlocks DB and restores encrypted dose from disk
        await tester.enterText(
          find.byKey(const ValueKey('vault-unlock-input')),
          'pass-9876',
        );
        await tester.tap(find.byKey(const ValueKey('vault-unlock-submit-btn')));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        await tester.pump(const Duration(milliseconds: 400));

        expect(ctrl.isVaultLocked, isFalse);
        expect(find.byKey(const ValueKey('vault-lock-screen')), findsNothing);
        expect(
          ctrl.engine.doses.map((d) => d.doseId),
          contains('locked-secret-dose'),
        );
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => ctrl.database?.close() ?? Future.value());
      },
    );

    testWidgets(
      'PrivacyBlurOverlay engages immediately on background lifecycle and respects blurInBackground setting',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          ValenceAppController.localeStorageKey: 'zhCN',
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        final hrt =
            decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>;
        final ctrl = ValenceAppController();
        addTearDown(ctrl.dispose);

        await tester.runAsync(
          () => ctrl.init(presetDrugs: hrt, loadBundledAssets: false),
        );

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        // Foreground: blur overlay is absent (zero GPU cost)
        expect(ctrl.prefs.blurInBackground, isTrue);
        expect(find.byKey(const ValueKey('privacy-blur-overlay')), findsNothing);

        // Entering app switcher (inactive on Android): blur engages immediately
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('privacy-blur-overlay')),
          findsOneWidget,
        );

        // Returning to foreground: fades out cleanly and disappears
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('privacy-blur-overlay')), findsNothing);

        // Disabling preference suppresses background blur across full
        // resumed -> inactive -> hidden -> paused -> hidden -> inactive -> resumed cycle
        ctrl.prefs.setBlurInBackground(false);
        await tester.pump();
        for (final state in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pump();
          expect(
            find.byKey(const ValueKey('privacy-blur-overlay')),
            findsNothing,
          );
        }

        for (final state in const [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VaultSecuritySection UI dialogs enable, change, lock/unlock, and disable passphrase lock cleanly on Windows',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 800);
        addTearDown(tester.view.reset);

        final tempDir = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('valence_vault_ui_win_'),
        ))!;
        addTearDown(
          () => tester.runAsync(() async {
            if (tempDir.existsSync()) {
              await tempDir.delete(recursive: true);
            }
          }),
        );
        final dbFile = File(p.join(tempDir.path, 'win_vault.db'));

        SharedPreferences.setMockInitialValues({
          ValenceAppController.localeStorageKey: 'zhCN',
          'valence-app-preferences-v1': jsonEncode({
            'disclaimerAccepted': true,
            'onboardingCompletedVersion': 1,
          }),
        });
        final hrt =
            decodeDrugDataSync(ValenceDrugAssets.hrtDrugs) as List<dynamic>;
        final keySvc = EncryptionKeyService(
          backend: _DelayedNativePbkdf2Backend(),
          kdfIterations: 210000,
        );
        final ctrl = ValenceAppController(keyService: keySvc);
        addTearDown(ctrl.dispose);

        await tester.runAsync(
          () => ctrl.init(
            databaseFactory: (hex) =>
                ValenceDatabase(openEncryptedFileDatabaseSync(dbFile, hex)),
            presetDrugs: hrt,
            loadBundledAssets: false,
          ),
        );

        await tester.pumpWidget(ValenceRootApp(controller: ctrl));
        await tester.pumpAndSettle();

        ctrl.workbench.setActivitySection(ActivitySection.settings);
        await tester.pumpAndSettle();

        final settingsScrollable = find.byType(Scrollable).last;
        final enableBtn = find.byKey(const ValueKey('vault-enable-lock-btn'));
        await tester.scrollUntilVisible(
          enableBtn,
          300,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();

        // 1. Enable passphrase lock via dialog (renders busy spinner across
        //    multiple frames, pops cleanly without TextEditingController
        //    use-after-dispose or Overlay deactivation assertion).
        await tester.tap(enableBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('vault-enable-new-input')),
          'pass-1234',
        );
        await tester.enterText(
          find.byKey(const ValueKey('vault-enable-confirm-input')),
          'pass-1234',
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('vault-enable-confirm-btn')));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();

        expect(ctrl.isPassphraseLockEnabled, isTrue);
        expect(find.byKey(const ValueKey('vault-lock-now-btn')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Change passphrase via dialog
        await tester.tap(
          find.byKey(const ValueKey('vault-change-passphrase-btn')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('vault-change-current-input')),
          'pass-1234',
        );
        await tester.enterText(
          find.byKey(const ValueKey('vault-change-new-input')),
          'pass-5678',
        );
        await tester.enterText(
          find.byKey(const ValueKey('vault-change-confirm-input')),
          'pass-5678',
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('vault-change-confirm-btn')));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 160));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. Lock now -> unlock with updated passphrase
        await tester.tap(find.byKey(const ValueKey('vault-lock-now-btn')));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        await tester.pumpAndSettle();
        expect(ctrl.isVaultLocked, isTrue);
        expect(find.byKey(const ValueKey('vault-lock-screen')), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('vault-unlock-input')),
          'pass-5678',
        );
        await tester.tap(find.byKey(const ValueKey('vault-unlock-submit-btn')));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        await tester.pumpAndSettle();
        expect(ctrl.isVaultLocked, isFalse);

        // 4. Disable passphrase lock via dialog
        if (ctrl.workbench.activitySection != ActivitySection.settings ||
            !ctrl.workbench.leftVisible) {
          ctrl.workbench.setActivitySection(ActivitySection.settings);
        }
        await tester.pumpAndSettle();
        final disableBtn = find.byKey(const ValueKey('vault-disable-lock-btn'));
        await tester.scrollUntilVisible(
          disableBtn,
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(disableBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('vault-disable-current-input')),
          'pass-5678',
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('vault-disable-confirm-btn')),
        );
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();

        expect(ctrl.isPassphraseLockEnabled, isFalse);
        expect(enableBtn, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => ctrl.database?.close() ?? Future.value());
      },
    );
  });
}
