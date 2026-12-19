import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Push notifications: show banners while the app is open and ask iOS for an APNs device token.
    UNUserNotificationCenter.current().delegate = self
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerAppIconChannel(engineBridge)
  }

  /// Seasonal app icons. The Dart side (lib/services/app_icon_service.dart) asks for "christmas", "winter" ...;
  /// the matching alternate icon sets are AppIcon-Christmas, AppIcon-Winter ... in Assets.xcassets and are listed in the
  /// ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES build setting. iOS shows its own confirmation popup when the icon changes.
  private func registerAppIconChannel(_ engineBridge: FlutterImplicitEngineBridge) {
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LivinkeyAppIcon") else { return }
    let channel = FlutterMethodChannel(name: "com.livinkey.app/app_icon", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      let app = UIApplication.shared
      func currentName() -> String {
        guard let alt = app.alternateIconName, alt.hasPrefix("AppIcon-") else { return "default" }
        return String(alt.dropFirst("AppIcon-".count)).lowercased()
      }
      switch call.method {
      case "isSupported":
        result(app.supportsAlternateIcons)
      case "getIcon":
        result(currentName())
      case "setIcon":
        guard app.supportsAlternateIcons else { result(currentName()); return }
        let args = call.arguments as? [String: Any]
        let wanted = ((args?["name"] as? String) ?? "default").lowercased()
        if wanted == currentName() { result(wanted); return }
        let target: String? = wanted == "default" ? nil : "AppIcon-" + wanted.prefix(1).uppercased() + wanted.dropFirst()
        app.setAlternateIconName(target) { error in
          if let error = error { result(FlutterError(code: "APP_ICON", message: error.localizedDescription, details: nil)) }
          else { result(wanted) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
