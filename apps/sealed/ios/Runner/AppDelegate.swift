import AVFoundation
import CommonCrypto
import CoreImage
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var securityCamera: SecurityCamera?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    configureLauncherIcons(engineBridge.applicationRegistrar.messenger())
    configurePinCrypto(engineBridge.applicationRegistrar.messenger())
    let camera = FlutterMethodChannel(
      name: "sealed/intruder_camera",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    camera.setMethodCallHandler { [weak self] call, result in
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
      case "capture":
        guard let self, status == .authorized,
          UIApplication.shared.applicationState == .active,
          self.securityCamera == nil
        else {
          result(FlutterError(code: "camera_unavailable", message: nil, details: nil))
          return
        }
        let capture = SecurityCamera { [weak self] data in
          self?.securityCamera = nil
          guard UIApplication.shared.applicationState == .active, let data else {
            result(FlutterError(code: "photo_unavailable", message: nil, details: nil))
            return
          }
          result(FlutterStandardTypedData(bytes: data))
        }
        self.securityCamera = capture
        capture.start()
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

  private func configurePinCrypto(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "sealed/pin_crypto", binaryMessenger: messenger)
    let queue = DispatchQueue(label: "sealed.pin_crypto")
    channel.setMethodCallHandler { call, result in
      guard call.method == "derive" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let arguments = call.arguments as? [String: Any],
        let pin = arguments["pin"] as? String,
        let salt = arguments["salt"] as? FlutterStandardTypedData,
        let rounds = arguments["iterations"] as? Int,
        let iterations = UInt32(exactly: rounds), iterations > 0
      else {
        result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
        return
      }
      queue.async {
        var verifier = [UInt8](repeating: 0, count: 32)
        let status = salt.data.withUnsafeBytes { saltBytes in
          CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), pin, pin.utf8.count,
            saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.data.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations,
            &verifier, 32
          )
        }
        DispatchQueue.main.async {
          if status == kCCSuccess {
            result(FlutterStandardTypedData(bytes: Data(verifier)))
          } else {
            result(FlutterError(code: "pin_derivation_failed", message: nil, details: nil))
          }
        }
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

private final class SecurityCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
  private let queue = DispatchQueue(label: "sealed.security-camera")
  private let session = AVCaptureSession()
  private let output = AVCaptureVideoDataOutput()
  private let imageContext = CIContext()
  private let colorSpace = CGColorSpaceCreateDeviceRGB()
  private var completion: ((Data?) -> Void)?
  private var camera: AVCaptureDevice?
  private var firstFrameTime: DispatchTime?

  init(completion: @escaping (Data?) -> Void) {
    self.completion = completion
  }

  func start() {
    queue.async {
      guard let camera = AVCaptureDevice.default(
        .builtInWideAngleCamera, for: .video, position: .front
      ), camera.position == .front,
        let input = try? AVCaptureDeviceInput(device: camera),
        let port = input.ports.first(where: { $0.mediaType == .video }),
        self.session.canAddInput(input), self.session.canAddOutput(self.output)
      else {
        self.finish(nil)
        return
      }

      self.camera = camera
      self.session.beginConfiguration()
      if self.session.canSetSessionPreset(.hd1280x720) {
        self.session.sessionPreset = .hd1280x720
      }
      self.session.addInputWithNoConnections(input)
      self.session.addOutputWithNoConnections(self.output)
      let connection = AVCaptureConnection(inputPorts: [port], output: self.output)
      guard self.session.canAddConnection(connection) else {
        self.session.commitConfiguration()
        self.finish(nil)
        return
      }
      self.session.addConnection(connection)
      if #available(iOS 17.0, *), connection.isVideoRotationAngleSupported(90) {
        connection.videoRotationAngle = 90
      }
      self.output.videoSettings = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
      ]
      self.output.alwaysDiscardsLateVideoFrames = true
      self.output.setSampleBufferDelegate(self, queue: self.queue)
      self.session.commitConfiguration()
      self.session.startRunning()
      guard self.session.isRunning, connection.isActive else {
        self.finish(nil)
        return
      }
      self.queue.asyncAfter(deadline: .now() + 5) { [weak self] in
        self?.finish(nil)
      }
    }
  }

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard completion != nil, let camera,
      let buffer = CMSampleBufferGetImageBuffer(sampleBuffer)
    else { return }

    let now = DispatchTime.now()
    guard let firstFrameTime else {
      self.firstFrameTime = now
      return
    }
    let elapsed = now.uptimeNanoseconds - firstFrameTime.uptimeNanoseconds
    guard elapsed >= 500_000_000,
      !camera.isAdjustingExposure || elapsed >= 2_000_000_000,
      hasVisibleContent(buffer)
    else { return }

    let image = CIImage(cvPixelBuffer: buffer)
    let data = imageContext.jpegRepresentation(of: image, colorSpace: colorSpace)
    finish(data)
  }

  private func hasVisibleContent(_ buffer: CVPixelBuffer) -> Bool {
    guard CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess
    else { return false }
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

    guard let base = CVPixelBufferGetBaseAddress(buffer) else { return false }
    let stride = CVPixelBufferGetBytesPerRow(buffer)
    let width = CVPixelBufferGetWidth(buffer)
    let height = CVPixelBufferGetHeight(buffer)
    var visible = 0
    for row in 1...8 {
      for column in 1...8 {
        let offset = (row * height / 9) * stride + (column * width / 9) * 4
        let pixel = base.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
        if max(pixel[0], pixel[1], pixel[2]) >= 24 {
          visible += 1
        }
      }
    }
    return visible >= 4
  }

  private func finish(_ data: Data?) {
    guard let completion else { return }
    self.completion = nil
    output.setSampleBufferDelegate(nil, queue: nil)
    if session.isRunning { session.stopRunning() }
    DispatchQueue.main.async { completion(data) }
  }
}
