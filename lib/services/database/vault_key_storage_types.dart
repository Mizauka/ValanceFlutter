/// Minimal key-value abstraction over platform secure storage so unit and
/// widget tests can inject an isolated in-memory vault cleanly.
abstract class SecureKeyValueBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}
