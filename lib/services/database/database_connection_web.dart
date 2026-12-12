import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

import 'sqlite_encryption.dart';

const String _webIdbName = 'valence_encrypted_db_v1';
const String _webDbPath = '/valence_encrypted.db';

bool get isRunningInFlutterTest => const bool.fromEnvironment('FLUTTER_TEST');

WasmSqlite3? _cachedSqlite3;
IndexedDbFileSystem? _cachedIdbFs;

Future<WasmSqlite3> _loadSqlite3McWasm() async {
  final existing = _cachedSqlite3;
  if (existing != null) return existing;
  // Relative URI resolves automatically against `<base href="$FLUTTER_BASE_HREF">`
  // so GitHub Pages subpaths (e.g. /ValenceClient/) and root `/` both work.
  final sqlite3 = await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3mc.wasm'));
  _cachedSqlite3 = sqlite3;
  return sqlite3;
}

/// Opens an encrypted `WasmDatabase` backed by `sqlite3mc.wasm` + IndexedDB VFS.
QueryExecutor openEncryptedDatabaseConnection(
  String hexKey, {
  Object? fileOverride,
}) {
  return LazyDatabase(() async {
    final sqlite3 = await _loadSqlite3McWasm();
    final fs =
        _cachedIdbFs ?? await IndexedDbFileSystem.open(dbName: _webIdbName);
    if (_cachedIdbFs == null) {
      sqlite3.registerVirtualFileSystem(fs, makeDefault: true);
      _cachedIdbFs = fs;
    }
    return WasmDatabase(
      sqlite3: sqlite3,
      path: _webDbPath,
      fileSystem: fs,
      setup: (rawDb) {
        SqliteEncryption.configureEncryptedDatabase(
          rawDb,
          hexKey,
          enableWal: false,
        );
      },
    );
  });
}

/// Opens an in-memory `WasmDatabase` on Web for tests.
QueryExecutor openEncryptedMemoryConnection(String hexKey) {
  return LazyDatabase(() async {
    final sqlite3 = await _loadSqlite3McWasm();
    return WasmDatabase.inMemory(
      sqlite3,
      setup: (rawDb) {
        SqliteEncryption.configureInMemoryTestDatabase(rawDb, hexKey);
      },
    );
  });
}

/// Clears the encrypted IndexedDB SQLite virtual file system on Web.
Future<void> deleteEncryptedDatabaseFiles({Object? fileOverride}) async {
  final fs = _cachedIdbFs;
  if (fs != null) {
    if (!fs.isClosed) {
      try {
        fs.xDelete(_webDbPath, 1);
        await fs.flush();
      } on Object {
        // Ignore if file was not created yet.
      }
      await fs.close();
    }
    _cachedIdbFs = null;
  }
  await IndexedDbFileSystem.deleteDatabase(_webIdbName);
}
