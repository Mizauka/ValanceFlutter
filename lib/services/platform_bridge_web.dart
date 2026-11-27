import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:web/web.dart' as web;

import 'platform_bridge_types.dart';

/// Browser implementation mirroring the original PWA integrations.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  static XTypeGroup _typeGroupFor(String filename) {
    final ext = filename.contains('.') ? filename.split('.').last : 'txt';
    return XTypeGroup(label: ext.toUpperCase(), extensions: <String>[ext]);
  }

  static String _mimeFor(String filename) {
    if (filename.endsWith('.json')) return 'application/json';
    if (filename.endsWith('.csv')) return 'text/csv';
    return 'text/plain';
  }

  String? _folderName;
  bool _folderGranted = false;

  bool get _hasNotification =>
      globalContext.getProperty<JSAny?>('Notification'.toJS) != null;

  bool _jsBool(String name) {
    try {
      return globalContext.getProperty<JSAny?>(name.toJS)?.dartify() == true;
    } catch (_) {
      return false;
    }
  }

  Future<Object?> _callJs(
    String name, [
    List<JSAny?> args = const <JSAny?>[],
  ]) async {
    try {
      final fn = globalContext.getProperty<JSAny?>(name.toJS);
      // ignore: invalid_runtime_check_with_js_interop_types
      if (fn is! JSFunction) return null;
      final result = args.isEmpty
          ? fn.callAsFunction()
          : fn.callAsFunction(null, args.first);
      // ignore: invalid_runtime_check_with_js_interop_types
      if (result is JSPromise) {
        final value = await result.toDart;
        return value.dartify();
      }
      return result?.dartify();
    } catch (_) {
      return null;
    }
  }

  bool get supportsFolderSync => _jsBool('__valenceFsSupported');
  bool get supportsFilePicker => true;
  bool get supportsNotifications => _hasNotification;
  bool get isStandalone {
    try {
      return web.window.matchMedia('(display-mode: standalone)').matches;
    } catch (_) {
      return false;
    }
  }

  bool get isIOS {
    try {
      final ua = web.window.navigator.userAgent;
      return ua.contains('iPad') || ua.contains('iPhone') || ua.contains('iPod');
    } catch (_) {
      return false;
    }
  }

  bool get canInstallPwa {
    if (isStandalone) return false;
    try {
      return globalContext
              .getProperty<JSAny?>('__valenceCanInstall'.toJS)
              ?.dartify() ==
          true;
    } catch (_) {
      return false;
    }
  }

  String? get savedFolderName => _folderName;
  bool get folderPermissionGranted => _folderGranted;

  NotificationPermissionState get notificationState {
    if (!_hasNotification) return NotificationPermissionState.unsupported;
    try {
      switch (web.Notification.permission) {
        case 'granted':
          return NotificationPermissionState.granted;
        case 'denied':
          return NotificationPermissionState.denied;
        default:
          return NotificationPermissionState.prompt;
      }
    } catch (_) {
      return NotificationPermissionState.unsupported;
    }
  }

  Future<void> init() async {
    if (!supportsFolderSync) return;
    final result = await _callJs('__valenceInitFolder');
    if (result is Map) {
      final name = result['name']?.toString();
      if (name != null && name.isNotEmpty) {
        _folderName = name;
        _folderGranted = result['granted'] == true;
      }
    }
  }

  Future<String?> pickFolder() async {
    if (!supportsFolderSync) return null;
    final name = await _callJs('__valencePickFolder');
    if (name is String && name.isNotEmpty) {
      _folderName = name;
      _folderGranted = true;
      return name;
    }
    return null;
  }

  Future<String?> reauthorizeFolder() async {
    if (!supportsFolderSync) return null;
    final name = await _callJs('__valenceReauthorizeFolder');
    if (name is String && name.isNotEmpty) {
      _folderName = name;
      _folderGranted = true;
      return name;
    }
    return null;
  }

  Future<void> writeFolderFiles(Map<String, String> files) async {
    if (!supportsFolderSync) return;
    if (_folderName == null) {
      if (await pickFolder() == null) return;
    }
    await _callJs(
      '__valenceWriteFolder',
      <JSAny?>[jsonEncode(files).toJS],
    );
  }

  Future<bool> saveTextFile(String filename, String content) async {
    try {
      final location = await getSaveLocation(
        suggestedName: filename,
        acceptedTypeGroups: [_typeGroupFor(filename)],
      );
      if (location == null) return false;
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(content)),
        mimeType: _mimeFor(filename),
        name: filename,
      );
      await file.saveTo(location.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> pickBackup() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: <String>['json']),
        ],
      );
      if (file == null) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  Future<NotificationPermissionState> requestNotificationPermission() async {
    if (!_hasNotification) return NotificationPermissionState.unsupported;
    try {
      final result = await web.Notification.requestPermission().toDart;
      return switch (result.toDart) {
        'granted' => NotificationPermissionState.granted,
        'denied' => NotificationPermissionState.denied,
        _ => NotificationPermissionState.prompt,
      };
    } catch (_) {
      return notificationState;
    }
  }

  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async {
    if (notificationState != NotificationPermissionState.granted) return false;
    try {
      web.Notification(
        title,
        web.NotificationOptions(body: body, tag: tag ?? 'valence'),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> promptInstall() async {
    if (!canInstallPwa) return false;
    try {
      final result =
          globalContext.callMethod<JSAny?>('__valencePromptInstall'.toJS);
      // ignore: invalid_runtime_check_with_js_interop_types
      if (result is JSPromise) {
        final value = await result.toDart;
        return value.dartify() == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
