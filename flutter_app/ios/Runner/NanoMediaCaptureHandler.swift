import AVFoundation
import Flutter
import UIKit

/// Canal nativo iOS (`com.nanoai/media_capture`) para cámara, escaneo y multimedia.
///
/// QUÉ HACE: atiende `capturePhoto`, `scanDocument`, `openMediaFile` y
/// `videoThumbnail`. Devuelve mapas con ruta, nombre y bytes reales; si el usuario
/// cancela responde un FlutterError explícito, nunca un éxito ficticio.
/// CÓMO SE CONECTA: lo registra `NanoChannelRegistrar`; lo consume
/// `AndroidCameraCaptureBackend` y `StoreMediaStorage` desde Dart.
/// POR QUÉ: iOS no comparte los intents de Android y necesita UIKit/VisionKit
/// para capturar y previsualizar archivos dentro del sandbox.
internal final class NanoMediaCaptureHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?
  private var picker: NanoMediaCapturePicker?
  private let ioQueue = DispatchQueue(label: "dev.nanoai.media.capture", qos: .userInitiated)

  func register(with messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.nanoai/media_capture", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handle(call: call, result: result)
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
    picker?.cancel()
    picker = nil
  }

  /// Enruta cada método del contrato Dart sin mezclar UI e I/O.
  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "capturePhoto": capturePhoto(result)
    case "scanDocument": scanDocument(result)
    case "openMediaFile": openMediaFile(call, result)
    case "videoThumbnail": videoThumbnail(call, result)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func capturePhoto(_ result: @escaping FlutterResult) {
    guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
      result(Self.cameraError("camera_unavailable", "La cámara no está disponible."))
      return
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      presentCamera(result)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
        DispatchQueue.main.async {
          guard granted else {
            result(Self.cameraError("camera_denied", "Permiso de cámara denegado."))
            return
          }
          self?.presentCamera(result)
        }
      }
    default:
      result(Self.cameraError("camera_denied", "Permiso de cámara denegado."))
    }
  }

  /// Presenta la cámara y persiste la imagen fuera del hilo principal.
  private func presentCamera(_ result: @escaping FlutterResult) {
    guard let host = Self.hostController() else { result(nil); return }
    let picker = NanoMediaCapturePicker()
    self.picker = picker
    picker.presentCamera(from: host) { [weak self] outcome in
      self?.picker = nil
      switch outcome {
      case .success(let image):
        self?.saveImages(
          [image],
          folder: "nano_captures",
          errorCode: "capture_failed",
          map: { rows in
            var payload = rows.first ?? [:]
            payload["pageCount"] = 1
            return payload
          },
          result: { result($0) }
        )
      case .failure(.cancelled):
        result(Self.cameraError("capture_cancelled", "Captura cancelada."))
      case .failure(let error):
        result(Self.cameraError("capture_failed", "No se pudo capturar: \(error)."))
      }
    }
  }

  private func scanDocument(_ result: @escaping FlutterResult) {
    guard let host = Self.hostController() else { result(nil); return }
    let picker = NanoMediaCapturePicker()
    self.picker = picker
    picker.presentDocument(from: host) { [weak self] outcome in
      self?.picker = nil
      switch outcome {
      case .success(let images):
        self?.saveImages(
          images,
          folder: "nano_scans",
          errorCode: "scan_failed",
          map: { rows in
            let paths = rows.compactMap { $0["path"] as? String }
            let first = rows.first ?? [:]
            return [
              "path": first["path"] ?? "",
              "name": first["name"] ?? "",
              "sizeBytes": first["sizeBytes"] ?? 0,
              "pageCount": rows.count,
              "pagePaths": paths,
              "previewImagePath": paths.first ?? ""
            ]
          },
          result: { result($0) }
        )
      case .failure(.unsupported):
        self?.presentCamera(result)
      case .failure(.cancelled):
        result(Self.cameraError("capture_cancelled", "Escaneo cancelado."))
      case .failure(let error):
        result(Self.cameraError("scan_failed", "No se pudo escanear: \(error)."))
      }
    }
  }

  /// Escribe las imágenes en segundo plano y responde en el hilo de Flutter.
  private func saveImages(
    _ images: [UIImage],
    folder: String,
    errorCode: String,
    map: @escaping ([[String: Any]]) -> [String: Any],
    result: @escaping (Any?) -> Void
  ) {
    ioQueue.async {
      do {
        let rows = try NanoMediaCaptureStore.saveImages(images, folder: folder)
        let payload = map(rows)
        DispatchQueue.main.async { result(payload) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: errorCode, message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private func openMediaFile(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let path = (call.arguments as? [String: Any])?["path"] as? String ?? ""
    guard !path.isEmpty, FileManager.default.fileExists(atPath: path),
          let host = Self.hostController() else { result(false); return }
    let controller = UIActivityViewController(
      activityItems: [URL(fileURLWithPath: path)], applicationActivities: nil
    )
    if let pop = controller.popoverPresentationController {
      pop.sourceView = host.view
      pop.sourceRect = CGRect(
        x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1
      )
    }
    host.present(controller, animated: true) { result(true) }
  }

  private func videoThumbnail(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let path = (call.arguments as? [String: Any])?["path"] as? String ?? ""
    guard !path.isEmpty else { result(nil); return }
    ioQueue.async {
      let thumbnail = try? NanoMediaCaptureStore.saveThumbnail(for: path)
      DispatchQueue.main.async { result(thumbnail) }
    }
  }

  /// Localiza el controlador superior para presentar UI desde un canal.
  private static func hostController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var current = scenes.flatMap { $0.windows }
      .first(where: { $0.isKeyWindow })?.rootViewController
    while let presented = current?.presentedViewController { current = presented }
    return current
  }

  private static func cameraError(_ code: String, _ message: String) -> FlutterError {
    FlutterError(code: code, message: message, details: nil)
  }
}
