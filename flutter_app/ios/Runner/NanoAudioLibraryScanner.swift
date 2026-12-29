import AVFoundation
import CryptoKit
import Foundation

/// Escáner y extractor de carátulas para la biblioteca local de audio en iOS.
///
/// QUÉ HACE:
/// Recorre `Documents/NanoAI/Music` y `Documents/nano_downloads` para listar pistas reproducibles
/// con metadatos reales (`title`, `artist`, `album`, `durationMs`, `sizeBytes`) y extrae carátulas
/// embebidas (`commonKeyArtwork`) en `Caches/nano_audio_art`.
///
/// CÓMO FUNCIONA:
/// Usa `AVURLAsset` síncrono (iOS 15+) pensado para ejecutarse exclusivamente en `ioQueue`.
///
/// POR QUÉ EXISTE:
/// Separa la E/S de archivos y metadatos de la máquina de estados `AVPlayer` (< 90 líneas, SRP).
internal enum NanoAudioLibraryScanner {
  /// Formatos nativamente compatibles con `AVPlayer` en iOS 15+ (excluye WebM/OGG/Opus).
  static let audioExts: Set<String> = ["m4a", "mp3", "aac", "wav", "flac"]
  private static let forbiddenHosts = ["youtube.com", "youtu.be", "googlevideo.com", "youtube-nocookie.com"]

  static func isAuthorized(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased() else { return false }
    if scheme == "file" { return true }
    guard scheme == "https" || scheme == "http", let host = url.host?.lowercased(), !host.isEmpty else { return false }
    return !forbiddenHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
  }

  static func bitrateForMode(_ mode: String) -> Int {
    switch mode.lowercased() {
    case "ultra_saver": return 24_000
    case "saver": return 48_000
    case "high": return 96_000
    default: return 64_000
    }
  }

  static func scanLocalAudio() -> [[String: Any]] {
    let fm = FileManager.default
    guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return [] }
    let roots = [
      (docs.appendingPathComponent("NanoAI/Music", isDirectory: true), "NanoAI/Music"),
      (docs.appendingPathComponent("nano_downloads", isDirectory: true), "Descargas")
    ]
    var out: [[String: Any]] = []
    for (dir, folder) in roots {
      guard let files = try? fm.contentsOfDirectory(
        at: dir,
        includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
        options: [.skipsHiddenFiles]
      ) else { continue }
      for url in files {
        let ext = url.pathExtension.lowercased()
        guard audioExts.contains(ext) else { continue }
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let size = values?.fileSize ?? 0
        let addedMs = Int((values?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000)
        let asset = AVURLAsset(url: url)
        let durSec = CMTimeGetSeconds(asset.duration)
        let durMs = durSec.isFinite && durSec > 0 ? Int(durSec * 1000) : 0
        let meta = asset.commonMetadata
        let title = meta.first(where: { $0.commonKey == .commonKeyTitle })?.stringValue ?? ""
        let artist = meta.first(where: { $0.commonKey == .commonKeyArtist })?.stringValue ?? ""
        let album = meta.first(where: { $0.commonKey == .commonKeyAlbumName })?.stringValue ?? ""
        let mime = ext == "mp3" ? "audio/mpeg" : (ext == "flac" ? "audio/flac" : (ext == "wav" ? "audio/wav" : "audio/mp4"))
        out.append([
          "id": url.path, "uri": url.absoluteString, "filename": url.lastPathComponent,
          "title": title, "artist": artist, "album": album, "folder": folder,
          "mimeType": mime, "durationMs": durMs, "sizeBytes": size, "addedAtMs": addedMs
        ])
      }
    }
    return out.sorted { ($0["addedAtMs"] as? Int ?? 0) > ($1["addedAtMs"] as? Int ?? 0) }
  }

  static func extractArtwork(uriString: String) -> String? {
    guard let url = URL(string: uriString), url.isFileURL else { return nil }
    let asset = AVURLAsset(url: url)
    guard let artData = asset.commonMetadata.first(where: { $0.commonKey == .commonKeyArtwork })?.dataValue,
          !artData.isEmpty,
          let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
    let dir = caches.appendingPathComponent("nano_audio_art", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let hash = SHA256.hash(data: Data(url.path.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    let target = dir.appendingPathComponent("\(hash).jpg")
    if !FileManager.default.fileExists(atPath: target.path) {
      try? artData.write(to: target, options: .atomic)
    }
    return FileManager.default.fileExists(atPath: target.path) ? target.path : nil
  }
}
