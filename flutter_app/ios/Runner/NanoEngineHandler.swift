import Flutter
import UIKit

/// Manejador de com.nanoai/engine y com.nanoai/exec_bin en iOS.
/// Provee rutas del sandbox, permisos ejecutables y descargas locales seguras.
internal final class NanoEngineHandler: NanoChannelHandler {
  private var engineChannel: FlutterMethodChannel?
  private var execChannel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    engineChannel = FlutterMethodChannel(name: "com.nanoai/engine", binaryMessenger: messenger)
    engineChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleEngine(call: call, result: result)
    }
    execChannel = FlutterMethodChannel(name: "com.nanoai/exec_bin", binaryMessenger: messenger)
    execChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleExec(call: call, result: result)
    }
  }

  func detach() {
    engineChannel?.setMethodCallHandler(nil)
    engineChannel = nil
    execChannel?.setMethodCallHandler(nil)
    execChannel = nil
  }

  private func handleEngine(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let reason = "El supervisor de procesos Android no está disponible en iOS."
    switch call.method {
    case "state":
      result(["state": "idle", "platform": "ios", "reason": reason])
    case "health":
      result(["status": "unsupported", "reason": reason])
    case "start":
      result(["accepted": false, "reason": reason])
    case "stop":
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleExec(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getFilesDir":
      if let dir = try? FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
      ) {
        result(dir.path)
      } else {
        result(nil)
      }
    case "makeExecutable":
      guard let path = call.arguments as? String, !path.isEmpty,
            FileManager.default.fileExists(atPath: path) else {
        result(false)
        return
      }
      let ok = (try? FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: path
      )) != nil
      result(ok)
    case "downloadFile":
      guard let args = call.arguments as? [String: Any],
            let urlStr = args["url"] as? String,
            let destPath = args["destPath"] as? String,
            let url = URL(string: urlStr) else {
        result(false)
        return
      }
      URLSession.shared.downloadTask(with: url) { tmp, resp, err in
        guard err == nil,
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let tmp = tmp else {
          DispatchQueue.main.async { result(false) }
          return
        }
        let dst = URL(fileURLWithPath: destPath)
        do {
          try FileManager.default.createDirectory(
            at: dst.deletingLastPathComponent(), withIntermediateDirectories: true
          )
          if FileManager.default.fileExists(atPath: dst.path) {
            try FileManager.default.removeItem(at: dst)
          }
          try FileManager.default.moveItem(at: tmp, to: dst)
          DispatchQueue.main.async { result(true) }
        } catch {
          DispatchQueue.main.async { result(false) }
        }
      }.resume()
    case "isBootstrapInstalled", "downloadBootstrap", "workerKill", "workerKillTask", "stopDesktop", "isDesktopRunning":
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
