import Flutter
import UIKit

/// Manejador de los canales com.nanoai/runtime y com.nanoai/share en iOS.
/// Reporta capacidades reales del sandbox y gestiona el catálogo local y
/// compartición hacia WhatsApp (`whatsapp://` / `wa.me`) o `UIActivityViewController`.
internal final class NanoRuntimeHandler: NanoChannelHandler {
  private var runtimeChannel: FlutterMethodChannel?
  private var shareChannel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    runtimeChannel = FlutterMethodChannel(name: "com.nanoai/runtime", binaryMessenger: messenger)
    runtimeChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleRuntime(call: call, result: result)
    }
    shareChannel = FlutterMethodChannel(name: "com.nanoai/share", binaryMessenger: messenger)
    shareChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleShare(call: call, result: result)
    }
  }

  func detach() {
    runtimeChannel?.setMethodCallHandler(nil)
    runtimeChannel = nil
    shareChannel?.setMethodCallHandler(nil)
    shareChannel = nil
  }

  private func handleRuntime(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getRuntimeVersion":
      result(1)
    case "getCapabilities":
      result([
        "device-metrics",
        "device-permissions",
        "apple-vision-ocr",
        "apple-vision-labels",
        "speech-recognition",
        "speech-synthesis",
        "local-sqlite-store",
        "whatsapp-url-scheme",
        "sandbox-files"
      ])
    case "getFilesDir":
      if let dir = Self.appSupportDir() {
        result(dir.path)
      } else {
        result(FlutterError(code: "files_unavailable", message: "Almacenamiento local no disponible.", details: nil))
      }
    case "getPlatformInfo":
      result([
        "os": "ios",
        "systemVersion": UIDevice.current.systemVersion,
        "model": UIDevice.current.model,
        "name": UIDevice.current.name
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleShare(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "copyToCatalog":
      guard let srcPath = args["sourcePath"] as? String, !srcPath.isEmpty,
            FileManager.default.fileExists(atPath: srcPath),
            let base = Self.catalogBaseDir() else { result(nil); return }
      let category = (args["category"] as? String ?? "documentos").replacingOccurrences(of: "/", with: "_")
      let folder = base.appendingPathComponent(category, isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let dst = folder.appendingPathComponent(URL(fileURLWithPath: srcPath).lastPathComponent)
        if FileManager.default.fileExists(atPath: dst.path) { try FileManager.default.removeItem(at: dst) }
        try FileManager.default.copyItem(at: URL(fileURLWithPath: srcPath), to: dst)
        result(dst.path)
      } catch { result(nil) }

    case "listCatalog":
      guard let base = Self.catalogBaseDir(),
            let categories = try? FileManager.default.contentsOfDirectory(
              at: base, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
            ) else { result([]); return }
      var items: [[String: Any]] = []
      let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
      for catUrl in categories {
        guard let files = try? FileManager.default.contentsOfDirectory(
          at: catUrl, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
        ) else { continue }
        for f in files {
          guard let vals = try? f.resourceValues(forKeys: Set(keys)), vals.isRegularFile == true else { continue }
          items.append([
            "name": f.lastPathComponent, "path": f.path, "category": catUrl.lastPathComponent,
            "sizeBytes": vals.fileSize ?? 0,
            "modifiedAtMs": Int64((vals.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000)
          ])
        }
      }
      result(items)

    case "openChat":
      let contact = args["contact"] as? String ?? ""
      let text = args["text"] as? String ?? ""
      let pkg = args["packageName"] as? String
      openWhatsAppUrl(contact: contact, text: text, packageName: pkg, completion: result)

    case "sendToRecipients":
      let text = args["text"] as? String ?? ""
      let recipients = args["recipients"] as? [String] ?? []
      let pkg = args["packageName"] as? String
      openWhatsAppUrl(contact: recipients.first ?? "", text: text, packageName: pkg) { ok in
        result(["ok": ok])
      }

    case "shareFile":
      let path = args["path"] as? String ?? ""
      let caption = args["caption"] as? String ?? ""
      presentShareSheet(path: path, caption: caption) { ok in result(ok) }

    case "sendMediaToRecipients":
      let path = args["path"] as? String ?? ""
      let caption = args["caption"] as? String ?? ""
      presentShareSheet(path: path, caption: caption) { ok in result(["ok": ok]) }

    case "isAccessibilityEnabled", "openAccessibilitySettings":
      result(false)

    case "runShortcut":
      let name = (args["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      let input = args["input"] as? String ?? ""
      runAppleShortcut(name: name, input: input, completion: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func encodeQuery(_ value: String) -> String {
    let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "+&=?"))
    return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
  }

  private func openFirstUrl(_ candidates: [String], completion: @escaping (Bool) -> Void) {
    DispatchQueue.main.async {
      for raw in candidates {
        if let url = URL(string: raw), (raw.hasPrefix("https") || UIApplication.shared.canOpenURL(url)) {
          UIApplication.shared.open(url, options: [:], completionHandler: completion); return
        }
      }
      completion(false)
    }
  }

  /// Dispara un Atajo de Apple (`shortcuts://run-shortcut`) con texto opcional.
  private func runAppleShortcut(name: String, input: String, completion: @escaping (Bool) -> Void) {
    guard !name.isEmpty else { completion(false); return }
    let encName = encodeQuery(name), encText = encodeQuery(input)
    let raw = encText.isEmpty
      ? "shortcuts://run-shortcut?name=\(encName)"
      : "shortcuts://run-shortcut?name=\(encName)&input=text&text=\(encText)"
    openFirstUrl([raw], completion: completion)
  }

  /// Abre WhatsApp o WhatsApp Business en iOS con borrador prellenado (o wa.me como fallback).
  private func openWhatsAppUrl(contact: String, text: String, packageName: String? = nil, completion: @escaping (Bool) -> Void) {
    let digits = contact.filter { $0.isNumber }, encoded = encodeQuery(text)
    let query = digits.count >= 7 ? "phone=\(digits)&text=\(encoded)" : "text=\(encoded)"
    let scheme = packageName == "com.whatsapp.w4b" ? "whatsapp-smb" : "whatsapp"
    let fallback = digits.count >= 7 ? "https://wa.me/\(digits)?text=\(encoded)" : "https://wa.me/?text=\(encoded)"
    openFirstUrl(["\(scheme)://send?\(query)", "whatsapp://send?\(query)", fallback], completion: completion)
  }

  private func presentShareSheet(path: String, caption: String, completion: @escaping (Bool) -> Void) {
    DispatchQueue.main.async {
      var items: [Any] = []
      if !path.isEmpty, FileManager.default.fileExists(atPath: path) { items.append(URL(fileURLWithPath: path)) }
      if !caption.isEmpty { items.append(caption) }
      guard !items.isEmpty,
            let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController else {
        completion(false); return
      }
      let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
      if let pop = vc.popoverPresentationController {
        pop.sourceView = root.view
        pop.sourceRect = CGRect(x: root.view.bounds.midX, y: root.view.bounds.midY, width: 1, height: 1)
      }
      root.present(vc, animated: true) { completion(true) }
    }
  }

  private static func appSupportDir() -> URL? {
    try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
  }
  private static func catalogBaseDir() -> URL? { appSupportDir()?.appendingPathComponent("nano/catalog", isDirectory: true) }
}
