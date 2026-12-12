import CommonCrypto
import Flutter
import Security
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let reminderIdentifierPrefix = "valence-reminder-"
  private static let vaultKeychainService = "app.valence.mizauka.vault"
  private static let vaultQueue = DispatchQueue(
    label: "app.valence.mizauka.vault",
    qos: .userInitiated
  )
  private static var privacyBlurEnabled = true
  private var privacyBlurView: UIVisualEffectView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleWillResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  @objc private func handleWillResignActive() {
    guard AppDelegate.privacyBlurEnabled else { return }
    DispatchQueue.main.async { [weak self] in
      self?.showPrivacyBlurOverlay()
    }
  }

  @objc private func handleDidBecomeActive() {
    DispatchQueue.main.async { [weak self] in
      self?.hidePrivacyBlurOverlay()
    }
  }

  private func activeKeyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
      ?? scenes.flatMap { $0.windows }.first
  }

  private func showPrivacyBlurOverlay() {
    guard privacyBlurView == nil, let window = activeKeyWindow() else { return }
    let effect = UIBlurEffect(style: .systemChromeMaterial)
    let blurView = UIVisualEffectView(effect: effect)
    blurView.frame = window.bounds
    blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    blurView.alpha = 1.0
    window.addSubview(blurView)
    privacyBlurView = blurView
  }

  private func hidePrivacyBlurOverlay() {
    guard let blurView = privacyBlurView else { return }
    privacyBlurView = nil
    UIView.animate(
      withDuration: 0.18,
      delay: 0,
      options: [.curveEaseOut, .beginFromCurrentState],
      animations: { blurView.alpha = 0.0 },
      completion: { _ in blurView.removeFromSuperview() }
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "ValenceSystemTheme"
    ) {
      let channel = FlutterMethodChannel(
        name: "valence/system_theme",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "getSystemAccentColor":
          result(nil)
        case "getDeviceCornerRadius":
          result(AppDelegate.displayCornerRadius())
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    if let notifRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "ValenceNotifications"
    ) {
      let notifChannel = FlutterMethodChannel(
        name: "valence/notifications",
        binaryMessenger: notifRegistrar.messenger()
      )
      notifChannel.setMethodCallHandler { call, result in
        switch call.method {
        case "getPermissionState":
          AppDelegate.getNotificationPermissionState(result: result)
        case "requestPermission":
          AppDelegate.requestNotificationPermission(result: result)
        case "showNotification":
          let args = call.arguments as? [String: Any]
          let title = args?["title"] as? String ?? "Valence"
          let body = args?["body"] as? String ?? ""
          let tag = args?["tag"] as? String ?? ""
          AppDelegate.showLocalNotification(title: title, body: body, tag: tag, result: result)
        case "syncScheduledReminders":
          let items = call.arguments as? [[String: Any]] ?? []
          AppDelegate.syncScheduledReminders(items: items, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    if let filesRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "ValenceFiles"
    ) {
      let filesChannel = FlutterMethodChannel(
        name: "valence/files",
        binaryMessenger: filesRegistrar.messenger()
      )
      filesChannel.setMethodCallHandler { call, result in
        switch call.method {
        case "exportTextFile":
          let args = call.arguments as? [String: Any]
          let filename = args?["filename"] as? String ?? "valence-export.txt"
          let content = args?["content"] as? String ?? ""
          AppDelegate.exportTextFile(filename: filename, content: content, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    if let vaultRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "ValenceVaultStorage"
    ) {
      let vaultChannel = FlutterMethodChannel(
        name: "valence/vault_storage",
        binaryMessenger: vaultRegistrar.messenger()
      )
      vaultChannel.setMethodCallHandler { call, result in
        let args = call.arguments as? [String: Any]
        if call.method == "setPrivacyBlurEnabled" {
          let enabled = args?["enabled"] as? Bool ?? true
          AppDelegate.privacyBlurEnabled = enabled
          result(nil)
          return
        }
        if call.method == "pbkdf2Sha256" {
          guard let passphrase = args?["passphrase"] as? String,
                let saltTyped = args?["salt"] as? FlutterStandardTypedData,
                let iterations = args?["iterations"] as? Int,
                iterations >= 1 else {
            result(FlutterError(code: "bad_args", message: "Invalid PBKDF2 arguments", details: nil))
            return
          }
          let keyLength = args?["keyLength"] as? Int ?? 32
          AppDelegate.vaultPbkdf2Sha256(
            passphrase: passphrase,
            salt: saltTyped.data,
            iterations: iterations,
            keyLength: keyLength,
            result: result
          )
          return
        }
        guard let key = args?["key"] as? String, !key.isEmpty else {
          result(FlutterError(code: "bad_args", message: "Missing vault storage key", details: nil))
          return
        }
        switch call.method {
        case "read":
          AppDelegate.vaultRead(key: key, result: result)
        case "write":
          guard let value = args?["value"] as? String else {
            result(FlutterError(code: "bad_args", message: "Missing vault storage value", details: nil))
            return
          }
          AppDelegate.vaultWrite(key: key, value: value, result: result)
        case "delete":
          AppDelegate.vaultDelete(key: key, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  // MARK: - UNUserNotificationCenterDelegate

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  // MARK: - Notifications

  private static func getNotificationPermissionState(result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let state: String
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        state = "granted"
      case .denied:
        state = "denied"
      case .notDetermined:
        state = "default"
      @unknown default:
        state = "default"
      }
      DispatchQueue.main.async {
        result(state)
      }
    }
  }

  private static func requestNotificationPermission(result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(
      options: [.alert, .sound, .badge]
    ) { granted, _ in
      DispatchQueue.main.async {
        result(granted ? "granted" : "denied")
      }
    }
  }

  private static func showLocalNotification(
    title: String,
    body: String,
    tag: String,
    result: @escaping FlutterResult
  ) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      let allowed = settings.authorizationStatus == .authorized
        || settings.authorizationStatus == .provisional
        || settings.authorizationStatus == .ephemeral
      guard allowed else {
        DispatchQueue.main.async { result(false) }
        return
      }

      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default

      let identifier = tag.isEmpty ? UUID().uuidString : tag
      let request = UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: nil
      )
      center.add(request) { error in
        DispatchQueue.main.async {
          result(error == nil)
        }
      }
    }
  }

  private static func syncScheduledReminders(
    items: [[String: Any]],
    result: @escaping FlutterResult
  ) {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { pending in
      let existingIds = pending
        .map { $0.identifier }
        .filter { $0.hasPrefix(reminderIdentifierPrefix) }
      if !existingIds.isEmpty {
        center.removePendingNotificationRequests(withIdentifiers: existingIds)
      }

      guard !items.isEmpty else {
        DispatchQueue.main.async { result(true) }
        return
      }

      center.getNotificationSettings { settings in
        let allowed = settings.authorizationStatus == .authorized
          || settings.authorizationStatus == .provisional
          || settings.authorizationStatus == .ephemeral
        guard allowed else {
          DispatchQueue.main.async { result(false) }
          return
        }

        // iOS limits pending local notifications to 64 per app; cap cleanly.
        let capped = items.prefix(60)
        for item in capped {
          guard
            let id = item["id"] as? String,
            let title = item["title"] as? String,
            let body = item["body"] as? String,
            let dartWeekday = item["weekday"] as? Int,
            let hour = item["hour"] as? Int,
            let minute = item["minute"] as? Int
          else { continue }

          let content = UNMutableNotificationContent()
          content.title = title
          content.body = body
          content.sound = .default

          var dateComponents = DateComponents()
          // Dart DateTime.weekday: 1=Mon..7=Sun -> Calendar weekday: 1=Sun, 2=Mon..7=Sat
          dateComponents.weekday = (dartWeekday % 7) + 1
          dateComponents.hour = hour
          dateComponents.minute = minute

          let trigger = UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: true
          )
          let request = UNNotificationRequest(
            identifier: "\(reminderIdentifierPrefix)\(id)",
            content: content,
            trigger: trigger
          )
          center.add(request, withCompletionHandler: nil)
        }

        DispatchQueue.main.async { result(true) }
      }
    }
  }

  // MARK: - File Export

  private static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let keyWindow = scenes
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? scenes.flatMap { $0.windows }.first
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private static func exportTextFile(
    filename: String,
    content: String,
    result: @escaping FlutterResult
  ) {
    let sanitized = (filename as NSString).lastPathComponent
    let safeName = sanitized.isEmpty ? "valence-export.txt" : sanitized
    let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)
    do {
      try content.write(to: tempUrl, atomically: true, encoding: .utf8)
    } catch {
      result(false)
      return
    }

    DispatchQueue.main.async {
      guard let presenter = topViewController() else {
        try? FileManager.default.removeItem(at: tempUrl)
        result(false)
        return
      }
      let activity = UIActivityViewController(
        activityItems: [tempUrl],
        applicationActivities: nil
      )
      activity.completionWithItemsHandler = { _, completed, _, _ in
        try? FileManager.default.removeItem(at: tempUrl)
        result(completed)
      }
      if let popover = activity.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(
          x: presenter.view.bounds.midX,
          y: presenter.view.bounds.midY,
          width: 1,
          height: 1
        )
        popover.permittedArrowDirections = []
      }
      presenter.present(activity, animated: true, completion: nil)
    }
  }

  // MARK: - Display Metrics

  /// iOS does not expose the display corner radius through a public API.
  /// `_displayCornerRadius` is the value UIKit itself uses for the screen mask;
  /// fall back to a sensible iPhone/iPad value if the key is unavailable.
  private static func displayCornerRadius() -> Double {
    let screen = UIScreen.main
    let selector = NSSelectorFromString("_displayCornerRadius")
    if screen.responds(to: selector),
       let value = screen.value(forKey: "_displayCornerRadius") as? NSNumber {
      return max(0.0, value.doubleValue)
    }
    return UIDevice.current.userInterfaceIdiom == .pad ? 18.0 : 55.0
  }

  // MARK: - Keychain Vault Storage & PBKDF2

  private static func vaultPbkdf2Sha256(
    passphrase: String,
    salt: Data,
    iterations: Int,
    keyLength: Int,
    result: @escaping FlutterResult
  ) {
    vaultQueue.async {
      guard keyLength > 0, let pwdData = passphrase.data(using: .utf8) else {
        DispatchQueue.main.async {
          result(FlutterError(code: "bad_args", message: "Invalid PBKDF2 input", details: nil))
        }
        return
      }
      var derived = Data(count: keyLength)
      let status: Int32 = derived.withUnsafeMutableBytes { derivedBuf in
        pwdData.withUnsafeBytes { pwdBuf in
          salt.withUnsafeBytes { saltBuf in
            CCKeyDerivationPBKDF(
              CCPBKDFAlgorithm(kCCPBKDF2),
              pwdBuf.bindMemory(to: Int8.self).baseAddress,
              pwdData.count,
              saltBuf.bindMemory(to: UInt8.self).baseAddress,
              salt.count,
              CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
              UInt32(iterations),
              derivedBuf.bindMemory(to: UInt8.self).baseAddress,
              keyLength
            )
          }
        }
      }
      DispatchQueue.main.async {
        if status == kCCSuccess {
          result(FlutterStandardTypedData(bytes: derived))
        } else {
          result(FlutterError(code: "pbkdf2_failed", message: "CCStatus \(status)", details: nil))
        }
      }
    }
  }

  private static func vaultRead(key: String, result: @escaping FlutterResult) {
    vaultQueue.async {
      let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: vaultKeychainService,
        kSecAttrAccount as String: key,
        kSecReturnData as String: true,
        kSecMatchLimit as String: kSecMatchLimitOne,
      ]
      var item: CFTypeRef?
      let status = SecItemCopyMatching(query as CFDictionary, &item)
      DispatchQueue.main.async {
        if status == errSecItemNotFound {
          result(nil)
          return
        }
        guard status == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
          result(FlutterError(code: "keychain_read_failed", message: "OSStatus \(status)", details: nil))
          return
        }
        result(value)
      }
    }
  }

  private static func vaultWrite(key: String, value: String, result: @escaping FlutterResult) {
    vaultQueue.async {
      guard let data = value.data(using: .utf8) else {
        DispatchQueue.main.async {
          result(FlutterError(code: "encode_failed", message: "UTF-8 encoding failed", details: nil))
        }
        return
      }
      let baseQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: vaultKeychainService,
        kSecAttrAccount as String: key,
      ]
      let updateAttrs: [String: Any] = [
        kSecValueData as String: data,
        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      ]
      var status = SecItemUpdate(baseQuery as CFDictionary, updateAttrs as CFDictionary)
      if status == errSecItemNotFound {
        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        status = SecItemAdd(addQuery as CFDictionary, nil)
      }
      DispatchQueue.main.async {
        if status == errSecSuccess {
          result(nil)
        } else {
          result(FlutterError(code: "keychain_write_failed", message: "OSStatus \(status)", details: nil))
        }
      }
    }
  }

  private static func vaultDelete(key: String, result: @escaping FlutterResult) {
    vaultQueue.async {
      let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: vaultKeychainService,
        kSecAttrAccount as String: key,
      ]
      let status = SecItemDelete(query as CFDictionary)
      DispatchQueue.main.async {
        if status == errSecSuccess || status == errSecItemNotFound {
          result(nil)
        } else {
          result(FlutterError(code: "keychain_delete_failed", message: "OSStatus \(status)", details: nil))
        }
      }
    }
  }
}
