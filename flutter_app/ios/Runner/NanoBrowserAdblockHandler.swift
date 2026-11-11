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
  private var views: [String: WeakBrowserView] = [:]
  private let applied = NSMapTable<WKWebView, WKContentRuleList>(
    keyOptions: .weakMemory, valueOptions: .strongMemory)

  /// Limita la búsqueda de WebViews a la jerarquía Flutter de este engine.
  init(controller: FlutterViewController) { self.controller = controller }

  /// Registra exclusivamente operaciones de filtros; no ofrece navegación remota.
  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nano/browser_adblock", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self, let args = call.arguments as? [String: String] else {
        result(FlutterError(code: "ADBLOCK_ARGUMENTS", message: "Canal no disponible", details: nil))
        return
      }
      if call.method == "prepare", let id = args["id"], let json = args["json"] {
        self.prepare(id: id, json: json, result: result)
      } else if call.method == "bind", let token = args["token"], let id = args["id"] {
        self.bind(token: token, id: id, result: result)
      } else { result(FlutterMethodNotImplemented) }
    }
  }

  /// Un fallo devuelve error y no altera ninguna lista aplicada a una vista.
  private func prepare(id: String, json: String, result: @escaping FlutterResult) {
    if rules[id] != nil { result(true); return }
    guard id.hasPrefix("nano_brave_"), json.utf8.count <= 48 * 1024 * 1024 else {
      result(FlutterError(code: "ADBLOCK_RULES", message: "Filtros inválidos", details: nil))
      return
    }
    WKContentRuleListStore.default().compileContentRuleList(
      forIdentifier: id, encodedContentRuleList: json
    ) { [weak self] rule, error in
      guard let self = self, let rule = rule, error == nil else {
        result(FlutterError(code: "ADBLOCK_COMPILE", message: error?.localizedDescription,
          details: nil)); return
      }
      // Las vistas mantienen las listas anteriores mientras se aplica la nueva.
      self.rules[id] = rule
      self.latestRule = rule
      self.generations.append(id)
      // Incluye PiP, que tiene controlador propio fuera del registro de pestañas.
      for view in self.views.values.compactMap({ $0.view }) {
        self.apply(rule, to: view)
      }
      if self.generations.count > 2 {
        let old = self.generations.removeFirst()
        self.rules[old] = nil
        WKContentRuleListStore.default().removeContentRuleList(forIdentifier: old) { _ in }
      }
      result(true)
    }
  }

  /// Vincula una vista conocida o encuentra su marcador privado una sola vez.
  private func bind(token: String, id: String, result: @escaping FlutterResult) {
    // Un bind retrasado nunca debe reinstalar una generación anterior.
    guard rules[id] != nil, let rule = latestRule else {
      result(FlutterError(code: "ADBLOCK_GENERATION", message: "Filtros no preparados", details: nil))
      return
    }
    if let view = views[token]?.view { apply(rule, to: view); result(true); return }
    guard let root = controller?.view else { result(false); return }
    let candidates = webViews(in: root)
    guard !candidates.isEmpty else { result(false); return }
    var remaining = candidates.count
    var completed = false
    for view in candidates {
      view.evaluateJavaScript("globalThis.__nanoBraveView", in: nil,
        in: WKContentWorld.world(name: "nano_brave")) { [weak self] response in
        guard !completed else { return }
        if case .success(let value) = response, let found = value as? String,
           found == token, let self = self {
          completed = true
          self.views = self.views.filter { $0.value.view != nil }
          self.views[token] = WeakBrowserView(view)
          self.apply(rule, to: view)
          result(true)
        } else {
          remaining -= 1
          if remaining == 0 { completed = true; result(false) }
        }
      }
    }
  }

  /// Añade primero la regla confirmada y retira únicamente la propia anterior.
  private func apply(_ rule: WKContentRuleList, to view: WKWebView) {
    let previous = applied.object(forKey: view)
    if previous?.identifier == rule.identifier { return }
    let content = view.configuration.userContentController
    content.add(rule)
    if let previous = previous { content.remove(previous) }
    applied.setObject(rule, forKey: view)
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
    generations.removeAll()
    views.removeAll()
    applied.removeAllObjects()
  }
}

/// No prolonga la vida de una pestaña que Flutter haya destruido.
private final class WeakBrowserView {
  weak var view: WKWebView?
  /// Conserva identidad nativa sin impedir que Flutter libere la vista.
  init(_ view: WKWebView) { self.view = view }
}
