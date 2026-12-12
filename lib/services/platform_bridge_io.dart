import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

import 'database/valence_database.dart';
import 'platform_bridge_types.dart';

/// Native platform bridge for Windows, macOS, Linux, Android, and iOS.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  static const MethodChannel _notifChannel = MethodChannel(
    'valence/notifications',
  );
  static const MethodChannel _filesChannel = MethodChannel('valence/files');

  /// Cross-platform JSON type group with explicit UTIs for iOS/macOS and MIME
  /// types for Android so `.json` files are selectable across Files/iCloud/SAF.
  static const List<XTypeGroup> jsonTypeGroups = <XTypeGroup>[
    XTypeGroup(
      label: 'JSON',
      extensions: <String>['json'],
      mimeTypes: <String>['application/json', 'text/plain'],
      uniformTypeIdentifiers: <String>[
        'public.json',
        'public.plain-text',
        'public.text',
        'public.data',
      ],
    ),
  ];

  static XTypeGroup _typeGroupFor(String filename) {
    final ext = filename.contains('.') ? filename.split('.').last : 'txt';
    final utis = switch (ext.toLowerCase()) {
      'json' => const <String>['public.json', 'public.plain-text'],
      'csv' => const <String>['public.comma-separated-values-text', 'public.plain-text'],
      _ => const <String>['public.plain-text', 'public.text'],
    };
    return XTypeGroup(
      label: ext.toUpperCase(),
      extensions: <String>[ext],
      mimeTypes: <String>[_mimeFor(filename)],
      uniformTypeIdentifiers: utis,
    );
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

  ValenceDatabase? _db;
  String? _folderPath;
  String? _folderName;
  NotificationPermissionState _notificationState =
      NotificationPermissionState.unsupported;

  bool get supportsFolderSync =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  bool get supportsFilePicker =>
      Platform.isWindows ||
      Platform.isMacOS ||
      Platform.isLinux ||
      Platform.isIOS ||
      Platform.isAndroid;

  bool get supportsNotifications =>
      Platform.isWindows || Platform.isAndroid || Platform.isIOS;

  bool get supportsScheduledReminders => Platform.isIOS;

  bool get supportsTrayResidency => Platform.isWindows;

  bool get needsAndroidKeepAliveNotice => Platform.isAndroid;

  bool get isIOS => Platform.isIOS;
  String? get savedFolderName => _folderName;
  bool get folderPermissionGranted =>
      _folderPath != null && Directory(_folderPath!).existsSync();
  NotificationPermissionState get notificationState => _notificationState;

  void attachDatabase(ValenceDatabase? db) {
    _db = db;
    if (db == null) {
      _folderPath = null;
      _folderName = null;
    }
  }

  Future<void> init({ValenceDatabase? database}) async {
    if (database != null) {
      _db = database;
    }
    final path = await _db?.getKv(ValenceDatabase.kvSyncFolderPath);
    if (path != null && path.trim().isNotEmpty) {
      _folderPath = path.trim();
      _folderName = _baseName(_folderPath!);
    } else {
      _folderPath = null;
      _folderName = null;
    }
    if (!supportsNotifications) {
      _notificationState = NotificationPermissionState.unsupported;
    } else if (Platform.isWindows) {
      _notificationState = NotificationPermissionState.granted;
    } else {
      await refreshNotificationPermission();
    }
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
    } on Object catch (e) {
      debugPrint('PlatformBridge.refreshNotificationPermission failed: $e');
      _notificationState = Platform.isWindows
          ? NotificationPermissionState.granted
          : NotificationPermissionState.prompt;
    }
    return _notificationState;
  }

  Future<String?> pickFolder() async {
    if (!supportsFolderSync) return null;
    final path = await getDirectoryPath(confirmButtonText: 'Select');
    if (path == null) return null;
    _folderPath = path;
    _folderName = _baseName(path);
    await _db?.setKv(ValenceDatabase.kvSyncFolderPath, path);
    return _folderName;
  }

  Future<String?> reauthorizeFolder() async {
    if (_folderPath != null && Directory(_folderPath!).existsSync()) {
      return _folderName;
    }
    return pickFolder();
  }

  Future<void> writeFolderFiles(Map<String, String> files) async {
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
      if (Platform.isIOS) {
        final ok = await _filesChannel.invokeMethod<bool>(
          'exportTextFile',
          <String, dynamic>{'filename': filename, 'content': content},
        );
        return ok == true;
      }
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
    } on Object catch (e) {
      debugPrint('PlatformBridge.saveTextFile failed: $e');
      return false;
    }
  }

  Future<PickedTextFile?> pickJsonFile() async {
    try {
      XFile? file;
      try {
        file = await openFile(acceptedTypeGroups: jsonTypeGroups);
      } on ArgumentError {
        file = await openFile();
      } on PlatformException {
        file = await openFile();
      }
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      var text = utf8.decode(bytes, allowMalformed: true);
      if (text.startsWith('\uFEFF')) {
        text = text.substring(1);
      }
      return PickedTextFile(name: file.name, content: text);
    } on Object catch (e) {
      debugPrint('PlatformBridge.pickJsonFile failed: $e');
      return null;
    }
  }

  Future<String?> pickBackup() async {
    final picked = await pickJsonFile();
    return picked?.content;
  }

  Future<bool> syncScheduledReminders(
    List<ScheduledReminderPayload> items,
  ) async {
    if (!supportsScheduledReminders) return false;
    try {
      final ok = await _notifChannel.invokeMethod<bool>(
        'syncScheduledReminders',
        items.map((item) => item.toJson()).toList(),
      );
      return ok == true;
    } on Object catch (e) {
      debugPrint('PlatformBridge.syncScheduledReminders failed: $e');
      return false;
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
    } on Object catch (e) {
      debugPrint('PlatformBridge.requestNotificationPermission failed: $e');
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
    } on Object catch (e) {
      debugPrint('PlatformBridge.showNotification failed: $e');
      return false;
    }
  }

  Future<void> setMinimizeToTray(bool enabled) async {
    if (!supportsTrayResidency) return;
    try {
      await _notifChannel.invokeMethod<bool>('setMinimizeToTray', enabled);
    } on Object catch (e) {
      debugPrint('PlatformBridge.setMinimizeToTray failed: $e');
    }
  }

  Future<bool> openBatterySettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _notifChannel.invokeMethod<bool>('openBatterySettings');
      return ok == true;
    } on Object catch (e) {
      debugPrint('PlatformBridge.openBatterySettings failed: $e');
      return false;
    }
  }

  Future<void> exitApp() async {
    if (!supportsTrayResidency) return;
    try {
      await _notifChannel.invokeMethod<bool>('exitApp');
    } on Object catch (e) {
      debugPrint('PlatformBridge.exitApp failed: $e');
    }
  }
}
