import Flutter
import Foundation

/// Puente de deep-links y acciones externas (`nanoai://`, AppIntents, notificaciones).
///
/// - QUÉ HACE: Enruta URLs `nanoai://...` y comandos de Siri/Atajos hacia Flutter.
/// - CÓMO: Almacena acciones en arranque en frío y las entrega por `com.nanoai/navigation`
///   en cuanto Dart señala `ready` (o tras un respaldo breve si ya está montado).
/// - POR QUÉ: Evita perder prompts o rutas lanzadas desde Atajos/Siri antes del primer frame.
final class NanoDeepLinkBridge {
  static let shared = NanoDeepLinkBridge()

  private var channel: FlutterMethodChannel?
  private var isDartReady = false
  private var pendingCalls: [(method: String, arguments: Any?)] = []

  private init() {}

  /// Conecta el canal `com.nanoai/navigation` y escucha la señal `ready` de Dart.
  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
    isDartReady = false
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "ready" {
        self?.markReady()
        result(true)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Libera el canal al cerrarse la app.
  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
    isDartReady = false
  }

  /// Encola o ejecuta inmediatamente una llamada hacia Dart.
  func dispatch(method: String, arguments: Any? = nil) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if self.isDartReady, let channel = self.channel {
        channel.invokeMethod(method, arguments: arguments)
      } else {
        self.pendingCalls.append((method, arguments))
        // Respaldo si el canal ya estaba montado antes de recibir `ready`.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
          self?.flushIfReady()
        }
      }
    }
  }

  /// Parsea URLs `nanoai://` provenientes de Atajos, Safari o enlaces externos.
  @discardableResult
  func handle(url: URL) -> Bool {
    guard url.scheme?.lowercased() == "nanoai" else { return false }
    let host = (url.host ?? "").lowercased()
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    let query: (String) -> String? = { key in
      items.first(where: { $0.name == key })?.value
    }

    switch host {
    case "ask", "assistant", "owl":
      let prompt = (query("q") ?? query("prompt") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      dispatch(method: "openAssistant")
      if !prompt.isEmpty {
        dispatch(method: "submitPrompt", arguments: prompt)
      }
      return true
    case "browser":
      if let rawUrl = query("url"), !rawUrl.isEmpty,
         let encoded = rawUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
        dispatch(method: "navigate", arguments: "/browser?url=\(encoded)")
      } else {
        dispatch(method: "navigate", arguments: "/browser")
      }
      return true
    case "terminal":
      if let cmd = query("cmd"), !cmd.isEmpty,
         let encoded = cmd.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
        dispatch(method: "navigate", arguments: "/terminal/shell?cmd=\(encoded)")
      } else {
        dispatch(method: "navigate", arguments: "/terminal/shell")
      }
      return true
    case "messaging", "messages":
      var comps = URLComponents()
      comps.path = "/automation/messages"
      let filtered = items.filter { $0.name == "sender" || $0.name == "draftText" }
      if !filtered.isEmpty { comps.queryItems = filtered }
      let route = comps.string ?? "/automation/messages"
      dispatch(method: filtered.isEmpty ? "navigate" : "openComposer", arguments: route)
      return true
    case "settings":
      dispatch(method: "openSettings")
      return true
    case "dashboard", "models", "database":
      dispatch(method: "navigate", arguments: "/\(host)")
      return true
    default:
      let path = url.path.isEmpty ? "/dashboard" : url.path
      dispatch(method: "navigate", arguments: path)
      return true
    }
  }

  private func markReady() {
    isDartReady = true
    flushPending()
  }

  private func flushIfReady() {
    guard !pendingCalls.isEmpty, let _ = channel else { return }
    if isDartReady { flushPending() }
  }

  private func flushPending() {
    guard let channel, !pendingCalls.isEmpty else { return }
    let calls = pendingCalls
    pendingCalls.removeAll()
    for item in calls {
      channel.invokeMethod(item.method, arguments: item.arguments)
    }
  }
}
