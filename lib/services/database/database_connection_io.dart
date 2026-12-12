import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'sqlite_encryption.dart';

const String kEncryptedDbFilename = 'valence_encrypted.db';

/// Returns `true` ONLY when running inside a `flutter test` host process.
/// Never true in `flutter run` or release builds.
bool get isRunningInFlutterTest =>
    Platform.environment.containsKey('FLUTTER_TEST');

/// Resolves the platform-private encrypted database file path on native targets
/// (Windows, Android, iOS, macOS, Linux).
Future<File> resolveEncryptedDatabaseFile() async {
  final dir = await getApplicationSupportDirectory();
  if (!dir.existsSync()) {
    await dir.create(recursive: true);
  }
  return File(p.join(dir.path, kEncryptedDbFilename));
}

/// Opens an encrypted `NativeDatabase` backed by `sqlite3mc`.
///
/// Uses a background isolate (`NativeDatabase.createInBackground`) in profile
/// and release builds for smooth UI I/O. In debug mode (`kDebugMode`), runs on
/// the root isolate directly so IDE/DAP debuggers launched with
/// `--pause-isolates-on-start` never pause the Drift worker at ENTRY on startup.
QueryExecutor openEncryptedDatabaseConnection(
  String hexKey, {
  File? fileOverride,
}) {
  return LazyDatabase(() async {
    final file = fileOverride ?? await resolveEncryptedDatabaseFile();
    void setup(rawDb) {
      SqliteEncryption.configureEncryptedDatabase(
        rawDb,
        hexKey,
        enableWal: true,
      );
    }

    if (kDebugMode) {
      return NativeDatabase(file, setup: setup);
    }
    return NativeDatabase.createInBackground(file, setup: setup);
  });
}

/// Opens a synchronous encrypted file-backed `NativeDatabase` (useful for
/// deterministic file-level encryption verification in tests).
QueryExecutor openEncryptedFileDatabaseSync(File file, String hexKey) {
  return NativeDatabase(
    file,
    setup: (rawDb) {
      SqliteEncryption.configureEncryptedDatabase(
        rawDb,
        hexKey,
        enableWal: false,
      );
    },
  );
}

/// Opens an in-memory `NativeDatabase` for unit and widget tests, validating
/// `hexKey` and verifying that the `sqlite3mc` binary is loaded.
QueryExecutor openEncryptedMemoryConnection(String hexKey) {
  return NativeDatabase.memory(
    setup: (rawDb) {
      SqliteEncryption.configureInMemoryTestDatabase(rawDb, hexKey);
    },
  );
}

/// Permanently removes the encrypted database file and its WAL/SHM sidecars.
Future<void> deleteEncryptedDatabaseFiles({File? fileOverride}) async {
  final file = fileOverride ?? await resolveEncryptedDatabaseFile();
  for (final path in <String>[file.path, '${file.path}-wal', '${file.path}-shm']) {
    final f = File(path);
    if (f.existsSync()) {
      await f.delete();
    }
  }
}
