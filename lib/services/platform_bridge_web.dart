import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, Uint8List, defaultTargetPlatform;
import 'package:flutter/services.dart';

import 'app_log.dart';
import 'database/valence_database.dart';
import 'platform_bridge_types.dart';

/// Web platform bridge backed by browser file download/upload APIs via
/// `file_selector` (`cross_file` / `file_selector_web`), compatible with both
/// JS (CanvasKit) and Wasm (SkWasm) builds.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  static const List<XTypeGroup> jsonTypeGroups = <XTypeGroup>[
    XTypeGroup(
      label: 'JSON',
      extensions: <String>['json'],
      mimeTypes: <String>['application/json', 'text/plain'],
    ),
  ];

  static String _mimeFor(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.json')) return 'application/json;charset=utf-8';
    if (lower.endsWith('.csv')) return 'text/csv;charset=utf-8';
    if (lower.endsWith('.svg')) return 'image/svg+xml;charset=utf-8';
    if (lower.endsWith('.md')) return 'text/markdown;charset=utf-8';
    return 'text/plain;charset=utf-8';
  }

  bool get supportsFolderSync => false;
  bool get supportsFilePicker => true;
  bool get supportsNotifications => false;
  bool get supportsScheduledReminders => false;
  bool get supportsTrayResidency => false;
  bool get needsAndroidKeepAliveNotice => false;
  bool get isIOS => defaultTargetPlatform == TargetPlatform.iOS;
  String? get savedFolderName => null;
  bool get folderPermissionGranted => false;
  NotificationPermissionState get notificationState =>
      NotificationPermissionState.unsupported;

  void attachDatabase(ValenceDatabase? db) {}

  Future<void> init({ValenceDatabase? database}) async {}

  Future<NotificationPermissionState> refreshNotificationPermission() async =>
      NotificationPermissionState.unsupported;

  Future<String?> pickFolder() async => null;

  Future<String?> reauthorizeFolder() async => null;

  Future<void> writeFolderFiles(Map<String, String> files) async {}

  /// Triggers a browser file download using `XFile.fromData(...).saveTo(...)`
  /// (`cross_file`'s `package:web` anchor-download implementation).
  Future<bool> saveTextFile(String filename, String content) async {
    try {
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(content)),
        mimeType: _mimeFor(filename),
        name: filename,
      );
      await file.saveTo(filename);
      return true;
    } on Object catch (e) {
      appLog('PlatformBridge(web).saveTextFile failed: $e');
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
      appLog('PlatformBridge(web).pickJsonFile failed: $e');
      return null;
    }
  }

  Future<String?> pickBackup() async {
    final picked = await pickJsonFile();
    return picked?.content;
  }

  Future<bool> syncScheduledReminders(
    List<ScheduledReminderPayload> items,
  ) async => false;

  Future<NotificationPermissionState> requestNotificationPermission() async =>
      NotificationPermissionState.unsupported;

  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async => false;

  Future<void> setMinimizeToTray(bool enabled) async {}

  Future<bool> openBatterySettings() async => false;

  Future<void> exitApp() async {}
}
