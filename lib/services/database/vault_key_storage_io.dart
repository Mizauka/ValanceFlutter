import 'package:flutter/services.dart';

import 'vault_key_storage_types.dart';

/// Platform-native secure key storage backed by the app's own zero-ATL
/// `valence/vault_storage` MethodChannel:
/// - Windows: Win32 Credential Manager (`<wincred.h>`, `CRED_TYPE_GENERIC`)
/// - Android: `AndroidKeyStore` AES-256-GCM + private `SharedPreferences`
/// - iOS: Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`)
class PlatformSecureKeyBackend implements SecureKeyValueBackend {
  const PlatformSecureKeyBackend({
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
}

SecureKeyValueBackend createPlatformSecureKeyBackend() =>
    const PlatformSecureKeyBackend();
