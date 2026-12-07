import Flutter
import ImageIO
import PDFKit
import UIKit
import Vision

/// Extrae evidencia local de los archivos privados adjuntos al chat o a la mensajería.
internal final class NanoMessageDocumentHandler: NanoChannelHandler {
  private let worker = OperationQueue()
  private var channel: FlutterMethodChannel?
  private var jobs: [String: (BlockOperation, FlutterResult)] = [:]

  /// Serializa OCR y PDF para limitar el pico de memoria de las imágenes decodificadas.
  init() {
    worker.maxConcurrentOperationCount = 1
    worker.qualityOfService = .userInitiated
  }

  /// Conserva los métodos y tipos que ya consumen los lectores de Flutter.
  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "dev.nanoai/pdf_text", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(FlutterMethodNotImplemented); return }
      self.handle(call, result)
    }
    self.channel = channel
  }

  /// Cancela los trabajos y resuelve sus llamadas al liberar el motor.
  func detach() {
    for id in Array(jobs.keys) { cancel(id) }
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  /// Rechaza entradas fuera del contrato y limita la cola a un trabajo y dos esperas.
  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    let requestId = args?["requestId"] as? String
    if call.method == "cancel" {
      if let requestId = requestId { cancel(requestId) }
      result(nil)
      return
    }
    let method = call.method
    guard ["readMessageImage", "readMessagePdf", "extractPages"].contains(method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    let id = requestId ?? UUID().uuidString
    guard jobs[id] == nil, worker.operationCount < 3 else {
      result(FlutterError(code: "document_busy", message: "Hay lecturas pendientes.", details: nil))
      return
    }
    let path = args?["path"] as? String ?? ""
    let operation = BlockOperation()
    jobs[id] = (operation, result)
    operation.addExecutionBlock { [weak self, weak operation] in
      guard let operation = operation, !operation.isCancelled else { return }
      let output: Any? = autoreleasepool {
        guard let file = Self.localFile(path) else { return nil }
        if method == "readMessageImage" { return Self.readImage(file) }
        return Self.readPdf(file, message: method == "readMessagePdf", operation: operation)
      }
      DispatchQueue.main.async {
        guard let self = self, let (registered, completion) = self.jobs[id],
              registered === operation else { return }
        self.jobs.removeValue(forKey: id)
        completion(output ?? FlutterError(code: "pdf_extract_failed", message: "No se pudo leer el archivo.", details: nil))
      }
    }
    worker.addOperation(operation)
  }

  /// Retira la llamada antes de cancelar para descartar una respuesta tardía.
  private func cancel(_ id: String) {
    guard let (operation, completion) = jobs.removeValue(forKey: id) else { return }
    operation.cancel()
    completion(FlutterError(code: "cancelled", message: "Lectura cancelada.", details: nil))
  }

  /// Acepta solo archivos regulares del sandbox, incluido el directorio temporal.
  static func localFile(_ path: String) -> URL? {
    guard path.hasPrefix("/") else { return nil }
    let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    let home = URL(fileURLWithPath: NSHomeDirectory()).resolvingSymlinksInPath().path
    guard url.path.hasPrefix(home + "/"),
          let resource = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
          resource.isRegularFile == true, let bytes = resource.fileSize,
          (1...(50 * 1024 * 1024)).contains(bytes) else { return nil }
    return url
  }

  /// Lee texto y etiquetas sin cargar la imagen a resolución original.
  private static func readImage(_ url: URL) -> [String: Any]? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1800
          ] as CFDictionary) else { return nil }
    let labels = VNClassifyImageRequest()
    try? VNImageRequestHandler(cgImage: image, options: [:]).perform([labels])
    let observations: [[String: Any]] = (labels.results ?? [])
      .filter { $0.confidence >= 0.15 }.prefix(10).map {
        ["label": $0.identifier, "confidence": $0.confidence]
      }
    return [
      "text": String(ocr(image).prefix(12_000)),
      "labels": observations,
      "coverage": "Texto OCR y etiquetas generales de Vision en el dispositivo"
    ]
  }

  /// Usa la capa de texto del PDF y solo rasteriza páginas escaneadas en mensajes.
  private static func readPdf(_ url: URL, message: Bool, operation: Operation) -> Any? {
    guard let document = PDFDocument(url: url), !document.isLocked else { return nil }
    let deadline = ProcessInfo.processInfo.systemUptime + 15
    let total = document.pageCount
    var remaining = 100_000
    var pages: [[String: Any]] = []
    var partial = false
    for index in 0..<min(total, message ? 8 : 200) {
      if operation.isCancelled { return nil }
      if remaining <= 0 || ProcessInfo.processInfo.systemUptime >= deadline { break }
      guard let page = document.page(at: index) else { partial = true; continue }
      let (text, scanned) = autoreleasepool {
        let embedded = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !embedded.isEmpty || !message { return (embedded, false) }
        let image = page.thumbnail(of: CGSize(width: 900, height: 900), for: .mediaBox).cgImage
        return (image.map(ocr) ?? "", image != nil)
      }
      let visible = String(text.prefix(remaining))
      partial = partial || visible.count < text.count
      remaining -= visible.count
      pages.append(["page": index + 1, "text": visible, "ocr": scanned])
    }
    if !message { return pages }
    return ["pages": pages, "totalPages": total, "partial": partial || pages.count < total] as [String: Any]
  }

  /// Vision produce observaciones de texto localizadas y no envía el archivo a un servicio.
  private static func ocr(_ image: CGImage) -> String {
    NanoAgentHandler.recognizeText(image)
      .compactMap { $0.topCandidates(1).first?.string }
      .joined(separator: "\n")
  }
}
