import Flutter
import UIKit

/// Manejador del ciclo de vida del motor de inferencia: com.nanoai/engine.
/// El contrato del supervisor de procesos permanece disponible para diagnosticar iOS.
internal final class NanoEngineHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.nanoai/engine", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] (call, result) in
      self?.handle(call: call, result: result)
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  /// El supervisor de binarios de Android no controla inferencia local en iOS.
  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let reason = "El supervisor de procesos Android no está disponible en iOS."
    switch call.method {
    case "state":
      result([
        "state": "idle",
        "platform": "ios",
        "reason": reason
      ])

    case "health":
      result([
        "status": "unsupported",
        "reason": reason
      ])

    case "start":
      result([
        "accepted": false,
        "reason": reason
      ])

    case "stop":
      result(false)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
