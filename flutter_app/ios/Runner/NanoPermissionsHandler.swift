import Flutter
import UIKit
import AVFoundation
import Speech
import Photos
import Contacts
import CoreLocation

/// Manejador de permisos de hardware y privacidad: com.nanoai/device_permissions.
/// Gestiona consultas e invocaciones de permisos respetando las APIs de Apple.
internal final class NanoPermissionsHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?
  private let contacts = CNContactStore()

  /// Registra el canal y resuelve llamadas que llegan al desmontar el motor.
  func register(with messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.nanoai/device_permissions", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] (call, result) in
      guard let self = self else { result(FlutterMethodNotImplemented); return }
      self.handle(call: call, result: result)
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  /// Mantiene el contrato booleano de Flutter y las consultas detalladas de iOS.
  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      let permissions = allPermissionsStatus()
      result([
        "microphone": Self.isUsable(permissions["microphone"]),
        "media": Self.isUsable(permissions["photos"]),
        "photos": Self.isUsable(permissions["photos"]),
        "camera": Self.isUsable(permissions["camera"]),
        "speech": Self.isUsable(permissions["speech"]),
        "contacts": Self.isUsable(permissions["contacts"]),
        "shortcutsAvailable": URL(string: "shortcuts://").map {
          UIApplication.shared.canOpenURL($0)
        } ?? false,
        "details": permissions,
        "accessibility": false,
        "notificationAccess": false,
        "allFiles": false
      ] as [String: Any])

    case "requestRuntime":
      requestPermission(name: "microphone") { [weak self] microphone in
        guard let self = self, microphone else { result(false); return }
        self.requestPermission(name: "photos") { photos in result(photos) }
      }

    case "openAppDetails":
      guard let settings = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      UIApplication.shared.open(settings, options: [:]) { result($0) }

    case "openShortcuts":
      guard let shortcuts = URL(string: "shortcuts://") else { result(false); return }
      UIApplication.shared.open(shortcuts, options: [:]) { result($0) }

    case "openAccessibility", "openNotificationAccess", "openAllFilesAccess":
      result(false)

    case "getAll":
      result(allPermissionsStatus())

    case "getPermission":
      let name = (call.arguments as? [String: Any])?["permission"] as? String ?? ""
      result(["permission": name, "status": checkPermission(name: name)])

    case "requestPermission":
      let name = (call.arguments as? [String: Any])?["permission"] as? String ?? ""
      requestPermission(name: name) { granted in
        result(granted)
      }

    case "openUrl":
      if let urlStr = (call.arguments as? [String: Any])?["url"] as? String,
         let url = URL(string: urlStr), let scheme = url.scheme?.lowercased(),
         ["http", "https"].contains(scheme), url.host?.isEmpty == false {
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      } else {
        result(false)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Publica estados detallados para distinguir acceso completo, limitado y pendiente.
  private func allPermissionsStatus() -> [String: String] {
    return [
      "microphone": checkPermission(name: "microphone"),
      "camera": checkPermission(name: "camera"),
      "speech": checkPermission(name: "speech"),
      "photos": checkPermission(name: "photos"),
      "contacts": checkPermission(name: "contacts"),
      "location": checkPermission(name: "location")
    ]
  }

  /// Fotos y contactos limitados son utilizables dentro de la selección del usuario.
  private static func isUsable(_ status: String?) -> Bool {
    status == "authorized" || status == "limited"
  }

  /// Consulta el estado de cada API sin disparar diálogos del sistema.
  private func checkPermission(name: String) -> String {
    switch name.lowercased() {
    case "microphone":
      switch AVAudioSession.sharedInstance().recordPermission {
      case .granted: return "authorized"
      case .denied: return "denied"
      case .undetermined: return "not_determined"
      @unknown default: return "unknown"
      }
    case "camera":
      switch AVCaptureDevice.authorizationStatus(for: .video) {
      case .authorized: return "authorized"
      case .denied, .restricted: return "denied"
      case .notDetermined: return "not_determined"
      @unknown default: return "unknown"
      }
    case "speech":
      switch SFSpeechRecognizer.authorizationStatus() {
      case .authorized: return "authorized"
      case .denied, .restricted: return "denied"
      case .notDetermined: return "not_determined"
      @unknown default: return "unknown"
      }
    case "photos":
      switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
      case .authorized: return "authorized"
      case .limited: return "limited"
      case .denied, .restricted: return "denied"
      case .notDetermined: return "not_determined"
      @unknown default: return "unknown"
      }
    case "contacts":
      let status = CNContactStore.authorizationStatus(for: .contacts)
      if #available(iOS 18.0, *), status == .limited { return "limited" }
      switch status {
      case .authorized: return "authorized"
      case .denied, .restricted: return "denied"
      case .notDetermined: return "not_determined"
      default: return "unknown"
      }

    case "location":
      switch CLLocationManager().authorizationStatus {
      case .authorizedAlways, .authorizedWhenInUse: return "authorized"
      case .denied, .restricted: return "denied"
      case .notDetermined: return "not_determined"
      @unknown default: return "unknown"
      }

    default:
      return "unsupported"
    }
  }

  /// Pide solo permisos aún sin decisión y entrega el resultado en el hilo de Flutter.
  private func requestPermission(name: String, completion: @escaping (Bool) -> Void) {
    let status = checkPermission(name: name)
    guard status == "not_determined" else {
      completion(Self.isUsable(status))
      return
    }
    switch name.lowercased() {
    case "microphone":
      AVAudioSession.sharedInstance().requestRecordPermission { granted in
        DispatchQueue.main.async { completion(granted) }
      }
    case "camera":
      AVCaptureDevice.requestAccess(for: .video) { granted in
        DispatchQueue.main.async { completion(granted) }
      }
    case "speech":
      SFSpeechRecognizer.requestAuthorization { status in
        DispatchQueue.main.async { completion(status == .authorized) }
      }
    case "photos":
      PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
        DispatchQueue.main.async { completion(status == .authorized || status == .limited) }
      }
    case "contacts":
      contacts.requestAccess(for: .contacts) { [weak self] _, _ in
        DispatchQueue.main.async {
          completion(Self.isUsable(self?.checkPermission(name: "contacts")))
        }
      }
    default:
      completion(false)
    }
  }
}
