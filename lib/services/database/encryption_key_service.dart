import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Current lock state of the local encrypted database vault.
enum VaultLockStatus {
  /// Database is unlocked automatically using the OS-protected device key.
  unlockedAuto,

  /// User enabled App Passphrase Lock; database cannot open until unlocked.
  lockedByPassphrase,

  /// User enabled App Passphrase Lock and has unlocked the current session.
  unlockedWithPassphrase,
}

/// Result returned when inspecting the vault during app startup.
class VaultBootstrapResult {
  const VaultBootstrapResult({required this.status, this.hexKey});

  final VaultLockStatus status;
  final String? hexKey;

  bool get isLocked => status == VaultLockStatus.lockedByPassphrase;
  bool get hasPassphraseLock =>
      status == VaultLockStatus.lockedByPassphrase ||
      status == VaultLockStatus.unlockedWithPassphrase;
}

/// Minimal key-value abstraction over platform secure storage so unit and
/// widget tests can inject an isolated in-memory vault cleanly.
abstract class SecureKeyValueBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Platform-native implementation backed by `flutter_secure_storage`:
/// - Windows: Windows Credential Manager
/// - Android: Android Keystore (AES-GCM + RSA OAEP, `resetOnError: false`)
/// - iOS / macOS: Keychain (`first_unlock_this_device`)
/// - Web: SubtleCrypto-backed browser storage
class FlutterSecureStorageBackend implements SecureKeyValueBackend {
  FlutterSecureStorageBackend([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: false,
              storageNamespace: 'valence_vault_v1',
            ),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
            mOptions: MacOsOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
            wOptions: WindowsOptions(),
            webOptions: WebOptions(
              dbName: 'ValenceEncryptedKeyStore',
              publicKey: 'ValenceKeySlotV1',
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Pure in-memory secure storage backend for unit and widget tests.
class InMemorySecureKeyBackend implements SecureKeyValueBackend {
  final Map<String, String> _store = <String, String>{};

  Map<String, String> get debugSnapshot => Map.unmodifiable(_store);

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }
}

class _Pbkdf2Args {
  const _Pbkdf2Args({
    required this.passphrase,
    required this.salt,
    required this.iterations,
  });

  final String passphrase;
  final List<int> salt;
  final int iterations;
}

Future<List<int>> _deriveKekBytes(_Pbkdf2Args args) async {
  final kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: args.iterations,
    bits: 256,
  );
  final key = await kdf.deriveKeyFromPassword(
    password: args.passphrase,
    nonce: args.salt,
  );
  return key.extractBytes();
}

/// Envelope key manager for the encrypted Drift SQLite database (§10.7).
///
/// - Generates a full-entropy 256-bit Data Encryption Key (DEK) once per device.
/// - In automatic mode (default), stores the DEK directly in OS secure storage
///   so encryption is transparent with zero friction.
/// - When the user enables the optional App Passphrase Lock, wraps the DEK with
///   a PBKDF2-HMAC-SHA256 + AES-256-GCM envelope and removes the unwrapped DEK
///   from OS secure storage so the database cannot be opened without the user's
///   passphrase.
class EncryptionKeyService {
  EncryptionKeyService({
    SecureKeyValueBackend? backend,
    this.kdfIterations = defaultKdfIterations,
  }) : _backend = backend ?? FlutterSecureStorageBackend();

  factory EncryptionKeyService.inMemory({int kdfIterations = 1000}) {
    return EncryptionKeyService(
      backend: InMemorySecureKeyBackend(),
      kdfIterations: kdfIterations,
    );
  }

  /// OWASP 2024+ recommended minimum iterations for PBKDF2-HMAC-SHA256.
  static const int defaultKdfIterations = 210000;
  static const int minPassphraseLength = 4;

  static const String rawDekStorageKey = 'valence_db_dek_v1';
  static const String wrappedDekStorageKey = 'valence_db_wrapped_dek_v1';

  static final List<int> _envelopeAad = utf8.encode('valence-dek-envelope-v1');
  static final RegExp _hexKey64 = RegExp(r'^[0-9a-f]{64}$');

  final SecureKeyValueBackend _backend;
  final int kdfIterations;
  final Random _rng = Random.secure();
  final AesGcm _aesGcm = AesGcm.with256bits();

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _rng.nextInt(256), growable: false);

  String _generateHexDek() {
    final bytes = _randomBytes(32);
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  Future<SecretKey> _deriveKek(
    String passphrase,
    List<int> salt,
    int iterations,
  ) async {
    final args = _Pbkdf2Args(
      passphrase: passphrase,
      salt: salt,
      iterations: iterations,
    );
    final bytes = (!kIsWeb && iterations >= 10000)
        ? await compute(_deriveKekBytes, args)
        : await _deriveKekBytes(args);
    return SecretKey(bytes);
  }

  Future<String> _wrapDek(String hexDek, String passphrase) async {
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final kek = await _deriveKek(passphrase, salt, kdfIterations);
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(hexDek),
      secretKey: kek,
      nonce: nonce,
      aad: _envelopeAad,
    );
    return jsonEncode(<String, dynamic>{
      'v': 1,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': kdfIterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(secretBox.nonce),
      'ct': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    });
  }

  Future<String?> _unwrapDek(String envelopeRaw, String passphrase) async {
    try {
      final decoded = jsonDecode(envelopeRaw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      if (map['v'] != 1) return null;
      final iterations = (map['iterations'] as num?)?.toInt();
      if (iterations == null || iterations < 1) return null;
      final salt = base64Decode(map['salt'].toString());
      final nonce = base64Decode(map['nonce'].toString());
      final ct = base64Decode(map['ct'].toString());
      final mac = base64Decode(map['mac'].toString());

      final kek = await _deriveKek(passphrase, salt, iterations);
      final plainBytes = await _aesGcm.decrypt(
        SecretBox(ct, nonce: nonce, mac: Mac(mac)),
        secretKey: kek,
        aad: _envelopeAad,
      );
      final hexDek = utf8.decode(plainBytes).trim().toLowerCase();
      if (!_hexKey64.hasMatch(hexDek)) return null;
      return hexDek;
    } on SecretBoxAuthenticationError {
      return null;
    } on Object {
      return null;
    }
  }

  /// Inspects vault key state on startup.
  ///
  /// - If a passphrase-wrapped DEK exists, returns [VaultLockStatus.lockedByPassphrase]
  ///   with `hexKey == null` (never leaks or bypasses the lock).
  /// - Otherwise loads or creates the 256-bit auto DEK in OS secure storage.
  Future<VaultBootstrapResult> inspectOrAcquireAutoKey() async {
    final wrapped = await _backend.read(wrappedDekStorageKey);
    if (wrapped != null && wrapped.isNotEmpty) {
      // Defensive hygiene: ensure no stale raw DEK lingers if a previous
      // enablePassphraseLock crashed right before deleting rawDekStorageKey.
      await _backend.delete(rawDekStorageKey);
      return const VaultBootstrapResult(
        status: VaultLockStatus.lockedByPassphrase,
      );
    }

    final existingRaw = (await _backend.read(rawDekStorageKey))?.trim().toLowerCase();
    if (existingRaw != null && _hexKey64.hasMatch(existingRaw)) {
      return VaultBootstrapResult(
        status: VaultLockStatus.unlockedAuto,
        hexKey: existingRaw,
      );
    }

    final fresh = _generateHexDek();
    await _backend.write(rawDekStorageKey, fresh);
    return VaultBootstrapResult(
      status: VaultLockStatus.unlockedAuto,
      hexKey: fresh,
    );
  }

  /// Returns whether App Passphrase Lock is currently enabled in secure storage.
  Future<bool> isPassphraseLockEnabled() async {
    final wrapped = await _backend.read(wrappedDekStorageKey);
    return wrapped != null && wrapped.isNotEmpty;
  }

  /// Attempts to unwrap the database DEK using [passphrase].
  /// Returns the 64-hex DEK on success, or `null` if the passphrase is wrong.
  Future<String?> unlockWithPassphrase(String passphrase) async {
    final wrapped = await _backend.read(wrappedDekStorageKey);
    if (wrapped == null || wrapped.isEmpty) return null;
    return _unwrapDek(wrapped, passphrase);
  }

  /// Enables App Passphrase Lock by wrapping [activeHexKey] and removing the
  /// unwrapped device DEK from OS secure storage.
  Future<void> enablePassphraseLock({
    required String activeHexKey,
    required String newPassphrase,
  }) async {
    final normalized = activeHexKey.trim().toLowerCase();
    if (!_hexKey64.hasMatch(normalized)) {
      throw ArgumentError('Invalid active DEK');
    }
    if (newPassphrase.length < minPassphraseLength) {
      throw ArgumentError(
        'Passphrase must be at least $minPassphraseLength characters.',
      );
    }
    final wrapped = await _wrapDek(normalized, newPassphrase);
    // Commit order: persist & verify wrapped envelope BEFORE deleting raw DEK.
    await _backend.write(wrappedDekStorageKey, wrapped);
    final verify = await _backend.read(wrappedDekStorageKey);
    if (verify != wrapped) {
      throw StateError('Failed to verify wrapped passphrase envelope write');
    }
    await _backend.delete(rawDekStorageKey);
  }

  /// Re-wraps the DEK under [newPassphrase] after verifying [currentPassphrase].
  /// Returns `false` if [currentPassphrase] is incorrect.
  Future<bool> changePassphrase({
    required String currentPassphrase,
    required String newPassphrase,
  }) async {
    if (newPassphrase.length < minPassphraseLength) {
      throw ArgumentError(
        'Passphrase must be at least $minPassphraseLength characters.',
      );
    }
    final activeHex = await unlockWithPassphrase(currentPassphrase);
    if (activeHex == null) return false;
    final rewrapped = await _wrapDek(activeHex, newPassphrase);
    await _backend.write(wrappedDekStorageKey, rewrapped);
    await _backend.delete(rawDekStorageKey);
    return true;
  }

  /// Disables App Passphrase Lock after verifying [currentPassphrase],
  /// returning the DEK to OS-protected automatic storage.
  Future<bool> disablePassphraseLock({
    required String currentPassphrase,
  }) async {
    final activeHex = await unlockWithPassphrase(currentPassphrase);
    if (activeHex == null) return false;
    // Commit order: restore & verify raw DEK BEFORE removing wrapped envelope.
    await _backend.write(rawDekStorageKey, activeHex);
    final verify = await _backend.read(rawDekStorageKey);
    if (verify != activeHex) {
      throw StateError('Failed to verify automatic DEK restore');
    }
    await _backend.delete(wrappedDekStorageKey);
    return true;
  }

  /// Deletes all stored key material (used only when resetting a forgotten vault).
  Future<void> resetAllKeys() async {
    await _backend.delete(rawDekStorageKey);
    await _backend.delete(wrappedDekStorageKey);
  }
}
