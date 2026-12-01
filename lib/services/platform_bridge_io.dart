import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'platform_bridge_types.dart';

/// Native platform bridge for Windows, macOS, Linux, Android, and iOS.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  static const String _dirKey = 'valence-sync-folder';
  static const MethodChannel _notifChannel = MethodChannel(
    'valence/notifications',
  );

  static XTypeGroup _typeGroupFor(String filename) {
    final ext = filename.contains('.') ? filename.split('.').last : 'txt';
    return XTypeGroup(label: ext.toUpperCase(), extensions: <String>[ext]);
  }

  static String _mimeFor(String filename) {
    if (filename.endsWith('.json')) return 'application/json';
    if (filename.endsWith('.csv')) return 'text/csv';
    return 'text/plain';
  }

  static String? _baseName(String path) {
    final parts = path
        .replaceAll('\\', '/')
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.last;
  }

  static NotificationPermissionState _parsePermission(String? raw) {
    switch (raw) {
      case 'granted':
        return NotificationPermissionState.granted;
      case 'denied':
        return NotificationPermissionState.denied;
      case 'default':
        return NotificationPermissionState.prompt;
      default:
        return NotificationPermissionState.unsupported;
    }
  }

  SharedPreferences? _prefs;
  String? _folderPath;
  String? _folderName;
  NotificationPermissionState _notificationState =
      NotificationPermissionState.unsupported;

  bool get supportsFolderSync =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  bool get supportsFilePicker =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  bool get supportsNotifications => Platform.isWindows || Platform.isAndroid;

  bool get supportsTrayResidency => Platform.isWindows;

  bool get needsAndroidKeepAliveNotice => Platform.isAndroid;

  bool get isIOS => Platform.isIOS;
  String? get savedFolderName => _folderName;
  bool get folderPermissionGranted =>
      _folderPath != null && Directory(_folderPath!).existsSync();
  NotificationPermissionState get notificationState => _notificationState;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final path = _prefs?.getString(_dirKey);
    if (path != null && path.trim().isNotEmpty) {
      _folderPath = path;
      _folderName = _baseName(path);
    }
    _notificationState = !supportsNotifications
        ? NotificationPermissionState.unsupported
        : Platform.isWindows
        ? NotificationPermissionState.granted
        : NotificationPermissionState.prompt;
  }

  Future<NotificationPermissionState> refreshNotificationPermission() async {
    if (!supportsNotifications) {
      _notificationState = NotificationPermissionState.unsupported;
      return _notificationState;
    }
    try {
      final raw = await _notifChannel.invokeMethod<String>(
        'getPermissionState',
      );
      _notificationState = _parsePermission(raw);
    } catch (_) {
      _notificationState = Platform.isWindows
          ? NotificationPermissionState.granted
          : NotificationPermissionState.prompt;
    }
    return _notificationState;
  }

  Future<String?> _ensurePrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _folderPath;
  }

  Future<String?> pickFolder() async {
    if (!supportsFolderSync) return null;
    final path = await getDirectoryPath(confirmButtonText: 'Select');
    if (path == null) return null;
    _folderPath = path;
    _folderName = _baseName(path);
    await _ensurePrefs();
    await _prefs?.setString(_dirKey, path);
    return _folderName;
  }

  Future<String?> reauthorizeFolder() async {
    await _ensurePrefs();
    if (_folderPath != null && Directory(_folderPath!).existsSync()) {
      return _folderName;
    }
    return pickFolder();
  }

  Future<void> writeFolderFiles(Map<String, String> files) async {
    await _ensurePrefs();
    final root = _folderPath;
    if (root == null) return;
    final dataDir = Directory('$root${Platform.pathSeparator}data');
    if (!dataDir.existsSync()) {
      dataDir.createSync(recursive: true);
    }
    for (final entry in files.entries) {
      final file = File('${dataDir.path}${Platform.pathSeparator}${entry.key}');
      await file.writeAsString(entry.value, flush: true);
    }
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
    if (!supportsNotifications) {
      _notificationState = NotificationPermissionState.unsupported;
      return _notificationState;
    }
    try {
      final raw = await _notifChannel.invokeMethod<String>('requestPermission');
      _notificationState = _parsePermission(raw);
    } catch (_) {
      _notificationState = Platform.isWindows
          ? NotificationPermissionState.granted
          : NotificationPermissionState.denied;
    }
    return _notificationState;
  }

  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async {
    if (!supportsNotifications) return false;
    try {
      final ok = await _notifChannel.invokeMethod<bool>(
        'showNotification',
        <String, dynamic>{'title': title, 'body': body, 'tag': tag ?? ''},
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setMinimizeToTray(bool enabled) async {
    if (!supportsTrayResidency) return;
    try {
      await _notifChannel.invokeMethod<bool>('setMinimizeToTray', enabled);
    } catch (_) {}
  }

  Future<bool> openBatterySettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _notifChannel.invokeMethod<bool>('openBatterySettings');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> exitApp() async {
    if (!supportsTrayResidency) return;
    try {
      await _notifChannel.invokeMethod<bool>('exitApp');
    } catch (_) {}
  }
}
