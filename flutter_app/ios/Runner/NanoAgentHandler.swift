import Flutter
import ImageIO
import UIKit
import Vision

/// Manejador de capacidades de agente y visión OCR: com.nanoai/agent.
/// Implementa OCR local mediante Apple Vision y garantiza respuestas de tipo seguro.
internal final class NanoAgentHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?
  private let visionQueue = DispatchQueue(label: "dev.nanoai.vision", qos: .userInitiated)

  func register(with messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.nanoai/agent", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] (call, result) in
      self?.handle(call: call, result: result)
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getStatus":
      probeLocalWda(urlString: "http://127.0.0.1:8100/status") { wdaReady in
        result([
          "enabled": wdaReady,
          "platform": "ios",
          "accessibilitySupported": wdaReady,
          "localWdaReady": wdaReady,
          "visionOcrSupported": true,
          "reason": wdaReady
            ? "Local WDA runner active on 127.0.0.1:8100 (sideload loopback mode)."
            : "iOS sandbox restricts cross-app inspection. Local Vision OCR is available; start WDA on 127.0.0.1:8100 for full UI automation."
        ])
      }

    case "probeLocalWda":
      let args = call.arguments as? [String: Any]
      let baseUrl = (args?["baseUrl"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
      let target = (baseUrl?.isEmpty == false ? baseUrl! : "http://127.0.0.1:8100") + "/status"
      probeLocalWda(urlString: target) { ready in
        result(["ready": ready, "url": target])
      }

    case "dumpScreen", "findNodes":
      // IMPORTANTE: Devuelve lista vacía [Any] para coincidir con Dart invokeListMethod
      result([])

    case "dumpSnapshot":
      result([:])

    case "ocrRegion":
      handleOcr(call: call, result: result)

    case "visionLabel":
      labelImage(call: call, result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Analiza los bytes elegidos por el usuario sin decodificar la foto completa en la UI.
  private func labelImage(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let bytes = (call.arguments as? [String: Any])?["png"] as? FlutterStandardTypedData,
          !bytes.data.isEmpty, bytes.data.count <= 24 * 1024 * 1024 else {
      result([])
      return
    }
    visionQueue.async {
      let labels: [[String: Any]] = autoreleasepool {
        guard let source = CGImageSourceCreateWithData(bytes.data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1024
              ] as CFDictionary) else { return [] }
        let request = VNClassifyImageRequest()
        do {
          try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
          return (request.results ?? []).filter { $0.confidence >= 0.15 }.prefix(10).map {
            ["label": $0.identifier, "confidence": $0.confidence]
          }
        } catch {
          return []
        }
      }
      DispatchQueue.main.async { result(labels) }
    }
  }

  /// Lee una imagen explícita en segundo plano y devuelve una sola respuesta por llamada.
  private func handleOcr(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    let path = args?["path"] as? String
    let data = (args?["bytes"] as? FlutterStandardTypedData)?.data
    visionQueue.async {
      let rows = autoreleasepool {
        Self.recognizeImage(path: path, data: data)
      }
      DispatchQueue.main.async { result(rows) }
    }
  }

  /// Reduce la decodificación sin perder las coordenadas de la imagen orientada.
  private static func recognizeImage(path: String?, data: Data?) -> [[String: Any]] {
    let source: CGImageSource?
    if let path = path, let file = NanoMessageDocumentHandler.localFile(path) {
      source = CGImageSourceCreateWithURL(file as CFURL, nil)
    } else if let data = data, !data.isEmpty, data.count <= 24 * 1024 * 1024 {
      source = CGImageSourceCreateWithData(data as CFData, nil)
    } else {
      source = nil
    }
    guard let source = source,
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1800
          ] as CFDictionary) else { return [] }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any]
    let width = (properties?[kCGImagePropertyPixelWidth as String] as? NSNumber)?.doubleValue
    let height = (properties?[kCGImagePropertyPixelHeight as String] as? NSNumber)?.doubleValue
    let orientation = (properties?[kCGImagePropertyOrientation as String] as? NSNumber)?.intValue ?? 1
    let rotated = (5...8).contains(orientation)
    let pixelsWide = CGFloat((rotated ? height : width) ?? Double(image.width))
    let pixelsHigh = CGFloat((rotated ? width : height) ?? Double(image.height))
    return recognizeText(image).compactMap { observation in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      let box = observation.boundingBox
      return [
        "text": candidate.string,
        "confidence": candidate.confidence,
        "bounds": [
          Int(box.minX * pixelsWide), Int((1 - box.maxY) * pixelsHigh),
          Int(box.maxX * pixelsWide), Int((1 - box.minY) * pixelsHigh)
        ]
      ]
    }
  }

  /// Verifica con timeout corto (1.5s) si existe un runner WDA local escuchando en loopback.
  private func probeLocalWda(urlString: String, completion: @escaping (Bool) -> Void) {
    guard let url = URL(string: urlString) else {
      DispatchQueue.main.async { completion(false) }
      return
    }
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 1.5)
    req.httpMethod = "GET"
    let cfg = URLSessionConfiguration.ephemeral
    cfg.timeoutIntervalForRequest = 1.5
    cfg.timeoutIntervalForResource = 2.0
    let session = URLSession(configuration: cfg)
    session.dataTask(with: req) { _, response, error in
      let ok = error == nil && (response as? HTTPURLResponse)?.statusCode == 200
      session.finishTasksAndInvalidate()
      DispatchQueue.main.async { completion(ok) }
    }.resume()
  }

  /// Comparte OCR local entre el agente y los lectores de adjuntos.
  static func recognizeText(_ image: CGImage) -> [VNRecognizedTextObservation] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    if #available(iOS 15.0, *), let languages = try? request.supportedRecognitionLanguages() {
      let preferred = ["es-ES", "en-US"].filter { languages.contains($0) }
      if !preferred.isEmpty { request.recognitionLanguages = preferred }
    }
    do {
      try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
      return request.results ?? []
    } catch {
      return []
    }
  }
}
