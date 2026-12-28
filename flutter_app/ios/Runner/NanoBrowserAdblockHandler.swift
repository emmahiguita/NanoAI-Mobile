import Flutter
import UIKit
import WebKit

/// Compila generaciones antes de sustituirlas y conserva el bloqueo anterior.
internal final class NanoBrowserAdblockHandler: NanoChannelHandler {
  private weak var controller: FlutterViewController?
  private var channel: FlutterMethodChannel?
  private var rules: [String: [WKContentRuleList]] = [:]
  private var latestRules: [WKContentRuleList] = []
  private var generations: [String] = []
  private var requestedRuleID: String?
  private var preparations: [String: [FlutterResult]] = [:]
  private var views: [String: WeakBrowserView] = [:]
  private var bindings: [String: BrowserRuleBinding] = [:]
  private let applied = NSMapTable<WKWebView, NSArray>(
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
      if call.method == "prepare", let id = args["id"] as? String {
        let chunks = (args["chunks"] as? [String]) ?? (args["json"] as? String).map { [$0] } ?? []
        self.prepare(id: id, chunks: chunks, result: result)
      } else if call.method == "bind", let token = args["token"] as? String, let id = args["id"] as? String {
        self.bind(token: token, id: id, enabled: args["enabled"] as? Bool ?? true, result: result)
      } else { result(FlutterMethodNotImplemented) }
    }
  }

  /// Compila bloques <= 40k reglas en paralelo; nunca borra el bloqueo anterior si falla.
  private func prepare(id: String, chunks: [String], result: @escaping FlutterResult) {
    let totalBytes = chunks.reduce(0) { $0 + $1.utf8.count }
    guard id.hasPrefix("nano_brave_"), !chunks.isEmpty, totalBytes <= 48 * 1024 * 1024 else {
      result(FlutterError(code: "ADBLOCK_RULES", message: "Filtros inválidos", details: nil))
      return
    }
    requestedRuleID = id
    if let cached = rules[id] { activate(cached, id: id); result(true); return }
    if preparations[id] != nil { preparations[id]?.append(result); return }
    preparations[id] = [result]
    guard let store = WKContentRuleListStore.default() else {
      finishPreparation(id: id, compiled: [], error: nil); return
    }
    let group = DispatchGroup()
    var compiled = Array<WKContentRuleList?>(repeating: nil, count: chunks.count)
    var lastError: Error?
    for (idx, chunkJson) in chunks.enumerated() {
      let chunkId = "\(id)_\(idx)"
      group.enter()
      store.lookUpContentRuleList(forIdentifier: chunkId) { cached, _ in
        if let cached = cached {
          DispatchQueue.main.async { compiled[idx] = cached; group.leave() }
          return
        }
        store.compileContentRuleList(forIdentifier: chunkId, encodedContentRuleList: chunkJson) { rule, err in
          DispatchQueue.main.async {
            compiled[idx] = rule
            if let err = err { lastError = err }
            group.leave()
          }
        }
      }
    }
    group.notify(queue: .main) { [weak self] in
      self?.finishPreparation(id: id, compiled: compiled.compactMap { $0 }, error: lastError)
    }
  }

  /// Una compilación antigua o vacía no puede sustituir la generación vigente.
  private func finishPreparation(id: String, compiled: [WKContentRuleList], error: Error?) {
    guard let callbacks = preparations.removeValue(forKey: id) else { return }
    let response: Any
    if !compiled.isEmpty, requestedRuleID == id {
      activate(compiled, id: id)
      response = true
    } else {
      response = FlutterError(code: "ADBLOCK_COMPILE",
        message: error?.localizedDescription ?? "La generación ya no está vigente.", details: nil)
    }
    for callback in callbacks { callback(response) }
  }

  /// Actualiza únicamente las vistas con protección activa, incluido el reproductor.
  private func activate(_ lists: [WKContentRuleList], id: String) {
    rules[id] = lists
    latestRules = lists
    generations.removeAll { $0 == id }
    generations.append(id)
    views = views.filter { $0.value.view != nil }
    for entry in views.values where entry.enabled {
      if let view = entry.view { apply(lists, to: view) }
    }
    if generations.count > 2 {
      let old = generations.removeFirst()
      let removed = rules.removeValue(forKey: old) ?? []
      for item in removed {
        WKContentRuleListStore.default()?.removeContentRuleList(forIdentifier: item.identifier) { _ in }
      }
    }
  }

  /// Identifica la vista por su marcador aislado y conserva su propia preferencia.
  private func bind(token: String, id: String, enabled: Bool, result: @escaping FlutterResult) {
    guard id.hasPrefix("nano_brave_"), !latestRules.isEmpty else {
      result(FlutterError(code: "ADBLOCK_GENERATION", message: "Filtros no preparados", details: nil))
      return
    }
    if let entry = views[token], let view = entry.view {
      entry.enabled = enabled
      apply(enabled ? latestRules : [], to: view)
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
      apply(binding.enabled ? latestRules : [], to: view)
    }
    for callback in binding.callbacks { callback(view != nil) }
  }

  /// Retira únicamente las listas que Nano aplicó a esa vista y añade la nueva generación.
  private func apply(_ lists: [WKContentRuleList], to view: WKWebView) {
    let previous = (applied.object(forKey: view) as? [WKContentRuleList]) ?? []
    if previous.map({ $0.identifier }) == lists.map({ $0.identifier }) { return }
    let content = view.configuration.userContentController
    for item in lists { content.add(item) }
    for item in previous { content.remove(item) }
    if lists.isEmpty { applied.removeObject(forKey: view) }
    else { applied.setObject(lists as NSArray, forKey: view) }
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
    latestRules.removeAll()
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
