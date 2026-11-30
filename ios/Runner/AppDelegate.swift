import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "ValenceSystemTheme"
    ) else {
      return
    }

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
}
