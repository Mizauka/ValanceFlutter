/// Minimal key-value and native KDF abstraction over platform secure storage
/// so unit and widget tests can inject an isolated in-memory vault cleanly.
abstract class SecureKeyValueBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  /// Optional OS/hardware-accelerated PBKDF2-HMAC-SHA256 executed off the UI
  /// thread. Returns `null` when unavailable so [EncryptionKeyService] falls
  /// back to the pure-Dart implementation seamlessly.
  Future<List<int>?> derivePbkdf2Sha256({
    required String passphrase,
    required List<int> salt,
    required int iterations,
    int keyLengthBytes = 32,
  }) async => null;

  /// Optional hint for platforms that also maintain a native app-switcher
  /// privacy blur curtain (e.g. iOS `UIVisualEffectView`).
  Future<void> setNativePrivacyBlurEnabled(bool enabled) async {}
}
