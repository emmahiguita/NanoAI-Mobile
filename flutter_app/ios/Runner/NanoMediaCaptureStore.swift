import AVFoundation
import CryptoKit
import UIKit

/// Persiste capturas y miniaturas dentro del sandbox de NanoAI.
///
/// QUÉ HACE: escribe JPEG reales en Application Support y devuelve rutas y
/// tamaños que Dart usa para validar la captura. La miniatura de video se
/// deriva del primer fotograma con AVAssetImageGenerator.
/// CÓMO SE CONECTA: lo usa `NanoMediaCaptureHandler` fuera del hilo principal.
/// POR QUÉ: evita bloquear la UI y nunca inventa una ruta si la escritura falla.
internal enum NanoMediaCaptureStore {
  /// Guarda una o más imágenes y devuelve una fila por página.
  static func saveImages(_ images: [UIImage], folder: String) throws -> [[String: Any]] {
    let dir = try directory(folder)
    return try images.enumerated().map { index, image in
      let name = "nano_\(folder)_\(UUID().uuidString)_\(index).jpg"
      let url = dir.appendingPathComponent(name)
      guard let data = image.jpegData(compressionQuality: 0.9), !data.isEmpty else {
        throw Failure.encode
      }
      try data.write(to: url, options: .atomic)
      return ["path": url.path, "name": name, "sizeBytes": data.count]
    }
  }

  /// Genera una miniatura JPEG cacheada por ruta y fecha de modificación.
  static func saveThumbnail(for videoPath: String) throws -> String? {
    let file = URL(fileURLWithPath: videoPath)
    guard FileManager.default.fileExists(atPath: file.path) else { return nil }
    let stamp = (try? file.resourceValues(forKeys: [.contentModificationDateKey])
      .contentModificationDate?.timeIntervalSince1970) ?? 0
    let digest = SHA256.hash(data: Data("\(file.path)#\(stamp)".utf8))
      .map { String(format: "%02x", $0) }.joined()
    let dir = try directory("nano_thumbs")
    let url = dir.appendingPathComponent("thumb_\(digest.prefix(32)).jpg")
    if FileManager.default.fileExists(atPath: url.path) { return url.path }

    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 640, height: 640)
    let frame = try generator.copyCGImage(at: .zero, actualTime: nil)
    guard let data = UIImage(cgImage: frame).jpegData(compressionQuality: 0.8) else {
      return nil
    }
    try data.write(to: url, options: .atomic)
    return url.path
  }

  /// Resuelve y crea el directorio persistente de una categoría.
  private static func directory(_ name: String) throws -> URL {
    guard let base = FileManager.default.urls(
      for: .applicationSupportDirectory, in: .userDomainMask
    ).first else {
      throw Failure.storage
    }
    let dir = base.appendingPathComponent(name, isDirectory: true)
    try FileManager.default.createDirectory(
      at: dir, withIntermediateDirectories: true, attributes: nil
    )
    return dir
  }

  enum Failure: Error { case encode, storage }
}
