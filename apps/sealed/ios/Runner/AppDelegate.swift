import AVFoundation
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
    configureLauncherIcons(engineBridge.applicationRegistrar.messenger())
    let camera = FlutterMethodChannel(
      name: "sealed/intruder_camera",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    camera.setMethodCallHandler { call, result in
      let status = AVCaptureDevice.authorizationStatus(for: .video)
      switch call.method {
      case "authorized":
        result(status == .authorized)
      case "authorize":
        if status == .notDetermined {
          AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async { result(granted) }
          }
        } else {
          result(status == .authorized)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let channel = FlutterMethodChannel(
      name: "sealed/private_storage",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludeFromBackup", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        var directory = URL(fileURLWithPath: path, isDirectory: true)
        var properties = URLResourceValues()
        properties.isExcludedFromBackup = true
        try directory.setResourceValues(properties)
        result(nil)
      } catch {
        result(FlutterError(code: "backup_exclusion_failed", message: nil, details: nil))
      }
    }
  }
  private func configureLauncherIcons(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "sealed/launcher_icon", binaryMessenger: messenger)
    let icons = [
      "calculator": "AppIcon-Calculator",
      "health": "AppIcon-Health",
      "clock": "AppIcon-Clock",
      "calendar": "AppIcon-Calendar",
    ]
    channel.setMethodCallHandler { call, result in
      let application = UIApplication.shared
      switch call.method {
      case "current":
        guard application.supportsAlternateIcons else {
          result(FlutterError(code: "icons_unavailable", message: nil, details: nil))
          return
        }
        result(icons.first(where: { $0.value == application.alternateIconName })?.key ?? "sealed")
      case "select":
        guard let name = call.arguments as? String, name == "sealed" || icons[name] != nil else {
          result(FlutterError(code: "unknown_icon", message: nil, details: nil))
          return
        }
        guard application.supportsAlternateIcons else {
          result(FlutterError(code: "icons_unavailable", message: nil, details: nil))
          return
        }
        application.setAlternateIconName(icons[name]) { error in
          DispatchQueue.main.async {
            if error == nil {
              result(nil)
            } else {
              result(FlutterError(code: "icon_change_failed", message: nil, details: nil))
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

}
