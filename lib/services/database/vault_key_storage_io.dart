import 'package:flutter/services.dart';

import 'vault_key_storage_types.dart';

/// Platform-native secure key storage and PBKDF2-HMAC-SHA256 backed by the
/// app's own zero-ATL `valence/vault_storage` MethodChannel:
/// - Windows: Win32 Credential Manager (`<wincred.h>`) + CNG `BCryptDeriveKeyPBKDF2`
/// - Android: `AndroidKeyStore` AES-256-GCM + BoringSSL/JCA PBKDF2 on background executor
/// - iOS: Keychain (`first_unlock_this_device`) + CommonCrypto `CCKeyDerivationPBKDF`
class PlatformSecureKeyBackend extends SecureKeyValueBackend {
  PlatformSecureKeyBackend({
    this.channel = defaultChannel,
  });

  static const MethodChannel defaultChannel = MethodChannel(
    'valence/vault_storage',
  );

  final MethodChannel channel;

  @override
  Future<String?> read(String key) async {
    return channel.invokeMethod<String>('read', <String, Object>{
      'key': key,
    });
  }

  @override
  Future<void> write(String key, String value) async {
    await channel.invokeMethod<void>('write', <String, Object>{
      'key': key,
      'value': value,
    });
  }

  @override
  Future<void> delete(String key) async {
    await channel.invokeMethod<void>('delete', <String, Object>{
      'key': key,
    });
  }

  @override
  Future<List<int>?> derivePbkdf2Sha256({
    required String passphrase,
    required List<int> salt,
    required int iterations,
    int keyLengthBytes = 32,
  }) async {
    try {
      final result = await channel.invokeMethod<Uint8List>(
        'pbkdf2Sha256',
        <String, Object>{
          'passphrase': passphrase,
          'salt': Uint8List.fromList(salt),
          'iterations': iterations,
          'keyLength': keyLengthBytes,
        },
      );
      if (result != null && result.length == keyLengthBytes) {
        return result;
      }
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> setNativePrivacyBlurEnabled(bool enabled) async {
    try {
      await channel.invokeMethod<void>(
        'setPrivacyBlurEnabled',
        <String, Object>{'enabled': enabled},
      );
    } on MissingPluginException {
      // Non-iOS platforms handle privacy blur purely in Flutter.
    } on PlatformException {
      // Non-fatal UI hint.
    }
  }
}

SecureKeyValueBackend createPlatformSecureKeyBackend() =>
    PlatformSecureKeyBackend();
