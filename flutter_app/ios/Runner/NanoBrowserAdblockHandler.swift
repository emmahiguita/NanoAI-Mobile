import Flutter
import UIKit
import WebKit

/// Compila generaciones antes de sustituirlas y conserva el bloqueo anterior.
internal final class NanoBrowserAdblockHandler: NanoChannelHandler {
  private weak var controller: FlutterViewController?
  private var channel: FlutterMethodChannel?
  private var rules: [String: WKContentRuleList] = [:]
  private var latestRule: WKContentRuleList?
  private var generations: [String] = []
  private var requestedRuleID: String?
  private var preparations: [String: [FlutterResult]] = [:]
  private var views: [String: WeakBrowserView] = [:]
  private var bindings: [String: BrowserRuleBinding] = [:]
  private let applied = NSMapTable<WKWebView, WKContentRuleList>(
    keyOptions: .weakMemory, valueOptions: .strongMemory)

  /// Limita la búsqueda de WebViews a la jerarquía Flutter de este engine.
  init(controller: FlutterViewController) { self.controller = controller }

  /// Registra exclusivamente operaciones de filtros; no ofrece navegación remota.
  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nano/browser_adblock", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self, let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "ADBLOCK_ARGUMENTS", message: "Canal no disponible", details: nil))
        return
      }
      if call.method == "prepare", let id = args["id"] as? String, let json = args["json"] as? String {
        self.prepare(id: id, json: json, result: result)
      } else if call.method == "bind", let token = args["token"] as? String, let id = args["id"] as? String {
        self.bind(token: token, id: id, enabled: args["enabled"] as? Bool ?? true, result: result)
      } else { result(FlutterMethodNotImplemented) }
    }
  }

  /// Un fallo devuelve error y no altera ninguna lista aplicada a una vista.
  private func prepare(id: String, json: String, result: @escaping FlutterResult) {
    guard id.hasPrefix("nano_brave_"), json.utf8.count <= 48 * 1024 * 1024 else {
      result(FlutterError(code: "ADBLOCK_RULES", message: "Filtros inválidos", details: nil))
      return
    }
    requestedRuleID = id
    if let rule = rules[id] { activate(rule, id: id); result(true); return }
    if preparations[id] != nil { preparations[id]?.append(result); return }
    preparations[id] = [result]
    let store = WKContentRuleListStore.default()
    store?.lookUpContentRuleList(forIdentifier: id) { [weak self] cached, _ in
      DispatchQueue.main.async {
        guard let self = self, self.preparations[id] != nil else { return }
        if let cached = cached {
          self.finishPreparation(id: id, rule: cached, error: nil)
        } else {
          store?.compileContentRuleList(forIdentifier: id, encodedContentRuleList: json) { [weak self] rule, error in
            DispatchQueue.main.async { self?.finishPreparation(id: id, rule: rule, error: error) }
          }
        }
      }
    }
    if store == nil { finishPreparation(id: id, rule: nil, error: nil) }
  }

  /// Una compilación antigua o fallida no puede sustituir la generación vigente.
  private func finishPreparation(id: String, rule: WKContentRuleList?, error: Error?) {
    guard let callbacks = preparations.removeValue(forKey: id) else { return }
    let response: Any
    if let rule = rule, requestedRuleID == id {
      activate(rule, id: id)
      response = true
    } else {
      response = FlutterError(code: "ADBLOCK_COMPILE",
        message: error?.localizedDescription ?? "La generación ya no está vigente.", details: nil)
    }
    for callback in callbacks { callback(response) }
  }

  /// Actualiza únicamente las vistas con protección activa, incluido el reproductor.
  private func activate(_ rule: WKContentRuleList, id: String) {
    rules[id] = rule
    latestRule = rule
    generations.removeAll { $0 == id }
    generations.append(id)
    views = views.filter { $0.value.view != nil }
    for entry in views.values where entry.enabled {
      if let view = entry.view { apply(rule, to: view) }
    }
    if generations.count > 2 {
      let old = generations.removeFirst()
      rules[old] = nil
      WKContentRuleListStore.default()?.removeContentRuleList(forIdentifier: old) { _ in }
    }
  }

  /// Identifica la vista por su marcador aislado y conserva su propia preferencia.
  private func bind(token: String, id: String, enabled: Bool, result: @escaping FlutterResult) {
    guard id.hasPrefix("nano_brave_"), latestRule != nil else {
      result(FlutterError(code: "ADBLOCK_GENERATION", message: "Filtros no preparados", details: nil))
      return
    }
    if let entry = views[token], let view = entry.view {
      entry.enabled = enabled
      apply(enabled ? latestRule : nil, to: view)
      result(true)
      return
    }
    if let binding = bindings[token] {
      binding.enabled = enabled
      binding.callbacks.append(result)
      return
    }
    guard let root = controller?.view else { result(false); return }
    let candidates = webViews(in: root)
    guard !candidates.isEmpty else { result(false); return }
    var remaining = candidates.count
    let binding = BrowserRuleBinding(enabled: enabled, callbacks: [result])
    bindings[token] = binding
    DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self, weak binding] in
      guard let binding = binding else { return }
      self?.finishBinding(token: token, binding: binding, view: nil)
    }
    for view in candidates {
      view.evaluateJavaScript("globalThis.__nanoBraveView", in: nil,
        in: WKContentWorld.world(name: "nano_brave")) { [weak self] response in
        guard let self = self, self.bindings[token] === binding else { return }
        if case .success(let value) = response, value as? String == token {
          self.finishBinding(token: token, binding: binding, view: view)
        } else {
          remaining -= 1
          if remaining == 0 { self.finishBinding(token: token, binding: binding, view: nil) }
        }
      }
    }
  }

  /// Usa la generación más reciente, incluso si cambió durante la búsqueda de la vista.
  private func finishBinding(token: String, binding: BrowserRuleBinding, view: WKWebView?) {
    guard bindings[token] === binding else { return }
    bindings[token] = nil
    if let view = view {
      views = views.filter { $0.value.view != nil }
      views[token] = WeakBrowserView(view, enabled: binding.enabled)
      apply(binding.enabled ? latestRule : nil, to: view)
    }
    for callback in binding.callbacks { callback(view != nil) }
  }

  /// Retira únicamente la lista que Nano aplicó a esa vista.
  private func apply(_ rule: WKContentRuleList?, to view: WKWebView) {
    let previous = applied.object(forKey: view)
    if previous?.identifier == rule?.identifier { return }
    let content = view.configuration.userContentController
    if let rule = rule { content.add(rule) }
    if let previous = previous { content.remove(previous) }
    if let rule = rule { applied.setObject(rule, forKey: view) }
    else { applied.removeObject(forKey: view) }
  }

  /// Recorre vistas nativas, sin acceder a propiedades privadas del plugin.
  private func webViews(in view: UIView) -> [WKWebView] {
    if let web = view as? WKWebView { return [web] }
    return view.subviews.flatMap { webViews(in: $0) }
  }

  /// Suelta referencias y canal; las vistas conservan su protección hasta cerrar.
  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
    rules.removeAll()
    latestRule = nil
    requestedRuleID = nil
    generations.removeAll()
    views.removeAll()
    applied.removeAllObjects()
    let callbacks = preparations.values.flatMap { $0 } + bindings.values.flatMap { $0.callbacks }
    preparations.removeAll()
    bindings.removeAll()
    for callback in callbacks { callback(false) }
  }
}

/// No prolonga la vida de una pestaña que Flutter haya destruido.
private final class WeakBrowserView {
  weak var view: WKWebView?
  var enabled: Bool
  init(_ view: WKWebView, enabled: Bool) { self.view = view; self.enabled = enabled }
}

/// Una sola búsqueda nativa recibe los cambios de preferencia concurrentes.
private final class BrowserRuleBinding {
  var enabled: Bool
  var callbacks: [FlutterResult]
  init(enabled: Bool, callbacks: [FlutterResult]) { self.enabled = enabled; self.callbacks = callbacks }
}
