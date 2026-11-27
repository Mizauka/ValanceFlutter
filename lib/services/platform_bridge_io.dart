import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'platform_bridge_types.dart';

/// Native implementation for Windows, macOS, Linux, Android and iOS.
///
/// Browser-only capabilities (notifications and the File System Access folder
/// picker) are reported as unavailable; the desktop folder picker uses the
/// native directory dialog instead.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  static const String _dirKey = 'valence-sync-folder';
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

  SharedPreferences? _prefs;
  String? _folderPath;
  String? _folderName;

  bool get supportsFolderSync =>
      !kIsWeb &&
      (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  bool get supportsFilePicker => !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);
  bool get supportsNotifications => false;
  bool get isStandalone => false;
  bool get isIOS => !kIsWeb && Platform.isIOS;
  bool get canInstallPwa => false;
  String? get savedFolderName => _folderName;
  bool get folderPermissionGranted =>
      _folderPath != null && Directory(_folderPath!).existsSync();
  NotificationPermissionState get notificationState =>
      NotificationPermissionState.unsupported;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final path = _prefs?.getString(_dirKey);
    if (path != null && path.trim().isNotEmpty) {
      _folderPath = path;
      _folderName = _baseName(path);
    }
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

  Future<NotificationPermissionState> requestNotificationPermission() async =>
      NotificationPermissionState.unsupported;

  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async => false;

  Future<bool> promptInstall() async => false;
}
