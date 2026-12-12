import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'vault_key_storage_types.dart';

/// Web secure key storage backed by IndexedDB + WebCrypto AES-256-GCM with a
/// non-extractable [web.CryptoKey] stored via structured clone in IndexedDB,
/// plus native browser SubtleCrypto PBKDF2-HMAC-SHA256 derivation.
///
/// Compatible with both `dart2js` (CanvasKit) and `dart2wasm` (SkWasm).
/// In non-secure HTTP preview contexts where `crypto.subtle` is unavailable,
/// degrades gracefully to namespaced `localStorage` so Passphrase Lock still
/// operates cleanly.
class PlatformSecureKeyBackend extends SecureKeyValueBackend {
  PlatformSecureKeyBackend();

  static const String _idbName = 'ValenceVaultKeyStoreV1';
  static const String _keysStore = 'keys';
  static const String _entriesStore = 'entries';
  static const String _masterKeySlot = 'master_aes_gcm_v1';
  static const String _fallbackPrefix = 'valence_vault_v1:';

  final Random _rng = Random.secure();
  Future<web.IDBDatabase>? _dbFuture;
  Future<web.CryptoKey>? _keyFuture;

  bool get _canUseWebCrypto => web.window.isSecureContext;

  Future<web.IDBDatabase> _openDb() {
    return _dbFuture ??= _openDbInternal();
  }

  Future<web.IDBDatabase> _openDbInternal() {
    final completer = Completer<web.IDBDatabase>();
    final req = web.window.indexedDB.open(_idbName, 1);
    req.onupgradeneeded = ((web.Event _) {
      final db = req.result! as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_keysStore)) {
        db.createObjectStore(_keysStore);
      }
      if (!db.objectStoreNames.contains(_entriesStore)) {
        db.createObjectStore(_entriesStore);
      }
    }).toJS;
    req.onsuccess = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete(req.result! as web.IDBDatabase);
      }
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('Failed to open IndexedDB vault key store'),
        );
      }
    }).toJS;
    return completer.future;
  }

  Future<JSAny?> _idbGet(web.IDBDatabase db, String storeName, String key) {
    final completer = Completer<JSAny?>();
    final tx = db.transaction(storeName.toJS, 'readonly');
    final req = tx.objectStore(storeName).get(key.toJS);
    req.onsuccess = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete(req.result);
      }
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB read failed'));
      }
    }).toJS;
    return completer.future;
  }

  Future<void> _idbPut(
    web.IDBDatabase db,
    String storeName,
    String key,
    JSAny value,
  ) {
    final completer = Completer<void>();
    final tx = db.transaction(storeName.toJS, 'readwrite');
    tx.objectStore(storeName).put(value, key.toJS);
    tx.oncomplete = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }).toJS;
    tx.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB write failed'));
      }
    }).toJS;
    return completer.future;
  }

  Future<void> _idbDelete(web.IDBDatabase db, String storeName, String key) {
    final completer = Completer<void>();
    final tx = db.transaction(storeName.toJS, 'readwrite');
    tx.objectStore(storeName).delete(key.toJS);
    tx.oncomplete = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }).toJS;
    tx.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB delete failed'));
      }
    }).toJS;
    return completer.future;
  }

  Future<web.CryptoKey> _getOrCreateMasterKey() {
    return _keyFuture ??= _getOrCreateMasterKeyInternal();
  }

  Future<web.CryptoKey> _getOrCreateMasterKeyInternal() async {
    final db = await _openDb();
    final existing = await _idbGet(db, _keysStore, _masterKeySlot);
    if (existing != null && !existing.isUndefinedOrNull) {
      return existing as web.CryptoKey;
    }

    final genAlgo = JSObject()
      ..setProperty('name'.toJS, 'AES-GCM'.toJS)
      ..setProperty('length'.toJS, 256.toJS);
    final usages = <JSString>['encrypt'.toJS, 'decrypt'.toJS].toJS;
    final generated = (await web.window.crypto.subtle
        .generateKey(genAlgo, false, usages)
        .toDart)! as web.CryptoKey;

    await _idbPut(db, _keysStore, _masterKeySlot, generated);
    return generated;
  }

  JSObject _aesGcmParams(Uint8List iv, String key) {
    return JSObject()
      ..setProperty('name'.toJS, 'AES-GCM'.toJS)
      ..setProperty('iv'.toJS, iv.toJS)
      ..setProperty(
        'additionalData'.toJS,
        Uint8List.fromList(utf8.encode(key)).toJS,
      );
  }

  @override
  Future<String?> read(String key) async {
    if (!_canUseWebCrypto) {
      return web.window.localStorage.getItem('$_fallbackPrefix$key');
    }
    final db = await _openDb();
    final raw = await _idbGet(db, _entriesStore, key);
    if (raw == null || raw.isUndefinedOrNull) return null;
    final encoded = (raw as JSString).toDart;
    final parts = encoded.split(':');
    if (parts.length != 3 || parts[0] != 'v1') {
      throw StateError('Corrupted encrypted vault key entry');
    }
    final iv = Uint8List.fromList(base64Decode(parts[1]));
    final cipherText = Uint8List.fromList(base64Decode(parts[2]));
    final masterKey = await _getOrCreateMasterKey();
    final plainBuf = (await web.window.crypto.subtle
        .decrypt(_aesGcmParams(iv, key), masterKey, cipherText.toJS)
        .toDart)! as JSArrayBuffer;
    return utf8.decode(plainBuf.toDart.asUint8List());
  }

  @override
  Future<void> write(String key, String value) async {
    if (!_canUseWebCrypto) {
      web.window.localStorage.setItem('$_fallbackPrefix$key', value);
      return;
    }
    final db = await _openDb();
    final masterKey = await _getOrCreateMasterKey();
    final iv = Uint8List.fromList(
      List<int>.generate(12, (_) => _rng.nextInt(256), growable: false),
    );
    final plainBytes = Uint8List.fromList(utf8.encode(value));
    final cipherBuf = (await web.window.crypto.subtle
        .encrypt(_aesGcmParams(iv, key), masterKey, plainBytes.toJS)
        .toDart)! as JSArrayBuffer;
    final cipherBytes = cipherBuf.toDart.asUint8List();
    final encoded = 'v1:${base64Encode(iv)}:${base64Encode(cipherBytes)}';
    await _idbPut(db, _entriesStore, key, encoded.toJS);
  }

  @override
  Future<void> delete(String key) async {
    if (!_canUseWebCrypto) {
      web.window.localStorage.removeItem('$_fallbackPrefix$key');
      return;
    }
    final db = await _openDb();
    await _idbDelete(db, _entriesStore, key);
  }

  @override
  Future<List<int>?> derivePbkdf2Sha256({
    required String passphrase,
    required List<int> salt,
    required int iterations,
    int keyLengthBytes = 32,
  }) async {
    if (!_canUseWebCrypto) return null;
    final pwdBytes = Uint8List.fromList(utf8.encode(passphrase));
    final baseKey = await web.window.crypto.subtle
        .importKey(
          'raw',
          pwdBytes.toJS,
          'PBKDF2'.toJS,
          false,
          <JSString>['deriveBits'.toJS].toJS,
        )
        .toDart;
    final params = JSObject()
      ..setProperty('name'.toJS, 'PBKDF2'.toJS)
      ..setProperty('salt'.toJS, Uint8List.fromList(salt).toJS)
      ..setProperty('iterations'.toJS, iterations.toJS)
      ..setProperty('hash'.toJS, 'SHA-256'.toJS);
    final bitsBuf = await web.window.crypto.subtle
        .deriveBits(params, baseKey, keyLengthBytes * 8)
        .toDart;
    return bitsBuf.toDart.asUint8List();
  }
}

SecureKeyValueBackend createPlatformSecureKeyBackend() =>
    PlatformSecureKeyBackend();
