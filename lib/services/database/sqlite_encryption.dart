import 'package:sqlite3/common.dart';

/// Shared SQLite3MultipleCiphers (`sqlite3mc`) runtime configuration applied
/// to both native (`NativeDatabase`) and Web (`WasmDatabase` with `sqlite3mc.wasm`).
///
/// Always verifies that the loaded SQLite binary actually supports encryption
/// before setting the key so a misconfigured build can never silently fall back
/// to writing plaintext databases.
class SqliteEncryption {
  SqliteEncryption._();

  static final RegExp _hexKey64 = RegExp(r'^[0-9a-fA-F]{64}$');

  /// Validates that [hexKey] is strictly a 256-bit (64 hex char) key.
  static bool isValidHexKey(String hexKey) => _hexKey64.hasMatch(hexKey);

  /// Reads the active cipher name / version reported by `sqlite3mc`.
  ///
  /// Returns `null` if the loaded SQLite library does not support encryption
  /// (e.g. plain upstream SQLite without `sqlite3mc`).
  static String? readCipherInfo(CommonDatabase db) {
    final cipherRows = db.select('PRAGMA cipher;');
    if (cipherRows.isNotEmpty) {
      final raw = cipherRows.first.values.firstOrNull?.toString().trim();
      if (raw != null && raw.isNotEmpty) return raw;
    }
    final versionRows = db.select('PRAGMA cipher_version;');
    if (versionRows.isNotEmpty) {
      final raw = versionRows.first.values.firstOrNull?.toString().trim();
      if (raw != null && raw.isNotEmpty) return raw;
    }
    return null;
  }

  /// Applies the 256-bit raw encryption key and integrity pragmas to [db].
  ///
  /// Throws a [StateError] if [hexKey] is invalid or if the loaded SQLite
  /// binary lacks encryption support (`sqlite3mc`). Throws a [SqliteException]
  /// if [hexKey] cannot decrypt an existing database file.
  static void configureEncryptedDatabase(
    CommonDatabase db,
    String hexKey, {
    bool enableWal = true,
  }) {
    if (!isValidHexKey(hexKey)) {
      throw ArgumentError.value(
        '<redacted>',
        'hexKey',
        'Database encryption key must be exactly 64 hexadecimal characters (256-bit).',
      );
    }

    final cipherInfo = readCipherInfo(db);
    if (cipherInfo == null) {
      throw StateError(
        'Loaded SQLite library does not support encryption (sqlite3mc not active). '
        'Refusing to open or create an unencrypted user database.',
      );
    }

    final normalized = hexKey.toLowerCase();
    // Apply raw 256-bit key (no extra PBKDF2 delay inside SQLite since DEK is
    // full-entropy CSPRNG bytes and passphrase stretching is performed in the
    // DEK key-wrapping envelope).
    db.execute("PRAGMA key = \"raw:$normalized\";");
    db.execute('PRAGMA foreign_keys = ON;');

    // Immediately verify decryption against page 1 so wrong keys fail loudly
    // during connection setup rather than on the first lazy query.
    db.select('SELECT count(*) FROM sqlite_master;');

    if (enableWal) {
      try {
        db.execute('PRAGMA journal_mode = WAL;');
        db.execute('PRAGMA synchronous = NORMAL;');
      } on Object {
        // In-memory or read-only VFS connections ignore WAL mode gracefully.
      }
    }
  }

  /// Configures an in-memory SQLite database used strictly by unit/widget tests.
  ///
  /// `sqlite3mc` rejects `PRAGMA key` on `:memory:` databases (which have no
  /// pager file), so this still verifies the 256-bit key format and that the
  /// loaded native binary is `sqlite3mc`, then enables foreign keys.
  static void configureInMemoryTestDatabase(
    CommonDatabase db,
    String hexKey,
  ) {
    if (!isValidHexKey(hexKey)) {
      throw ArgumentError.value(
        '<redacted>',
        'hexKey',
        'Database encryption key must be exactly 64 hexadecimal characters (256-bit).',
      );
    }
    final cipherInfo = readCipherInfo(db);
    if (cipherInfo == null) {
      throw StateError(
        'Loaded SQLite library does not support encryption (sqlite3mc not active).',
      );
    }
    db.execute('PRAGMA foreign_keys = ON;');
  }
}
