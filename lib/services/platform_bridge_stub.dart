import 'platform_bridge_types.dart';

/// Pure-Dart fallback used by unit tests and unsupported targets.
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  bool get supportsFolderSync => false;
  bool get supportsFilePicker => false;
  bool get supportsNotifications => false;
  bool get isStandalone => false;
  bool get isIOS => false;
  bool get canInstallPwa => false;
  String? get savedFolderName => null;
  bool get folderPermissionGranted => false;
  NotificationPermissionState get notificationState =>
      NotificationPermissionState.unsupported;

  Future<void> init() async {}

  Future<bool> saveTextFile(String filename, String content) async => false;

  Future<String?> pickBackup() async => null;

  Future<String?> pickFolder() async => null;

  Future<String?> reauthorizeFolder() async => null;

  Future<void> writeFolderFiles(Map<String, String> files) async {}

  Future<NotificationPermissionState> requestNotificationPermission() async =>
      NotificationPermissionState.unsupported;

  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async => false;

  Future<bool> promptInstall() async => false;
}
