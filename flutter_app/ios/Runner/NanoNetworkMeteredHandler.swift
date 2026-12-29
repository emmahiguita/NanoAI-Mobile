import Flutter
import Network

/// Canal nativo iOS de política de red (`com.nanoai/network_metered`).
///
/// QUÉ HACE: publica si la conexión es cellular, Wi-Fi, medida o si hay red, y
/// emite el mismo mapa por EventChannel cuando cambia la ruta.
/// CÓMO SE CONECTA: lo registra `NanoChannelRegistrar`; lo consume
/// `BrowserNetworkPolicyGuard` para activar el ahorro de datos.
/// POR QUÉ: NWPathMonitor es la API oficial de Apple y no requiere permisos;
/// `setWifiLowLatency` no existe en iOS y responde false sin fingir soporte.
internal final class NanoNetworkMeteredHandler: NSObject, NanoChannelHandler, FlutterStreamHandler {
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var sink: FlutterEventSink?
  private var monitor: NWPathMonitor?
  private var started = false
  private var networkEpoch = 0
  private let queue = DispatchQueue(label: "dev.nanoai.network.metered")
  private var snapshot: [String: Any] = [
    "isMetered": false, "isCellular": false, "isWifi": false, "online": true, "epoch": 0
  ]

  func register(with messenger: FlutterBinaryMessenger) {
    methodChannel = FlutterMethodChannel(
      name: "com.nanoai/network_metered", binaryMessenger: messenger
    )
    methodChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "getNetworkPolicy":
        self.queue.async {
          let value = self.snapshot
          DispatchQueue.main.async { result(value) }
        }
      case "setWifiLowLatency":
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    eventChannel = FlutterEventChannel(
      name: "com.nanoai/network_metered_events", binaryMessenger: messenger
    )
    eventChannel?.setStreamHandler(self)
    startIfNeeded()
  }

  func detach() {
    methodChannel?.setMethodCallHandler(nil)
    methodChannel = nil
    eventChannel?.setStreamHandler(nil)
    eventChannel = nil
    stop()
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    let current = queue.sync { snapshot }
    events(current)
    startIfNeeded()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    stop()
    return nil
  }

  /// Crea un monitor nuevo porque NWPathMonitor no se puede reiniciar tras cancel.
  private func startIfNeeded() {
    guard !started else { return }
    started = true
    let monitor = NWPathMonitor()
    self.monitor = monitor
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      let isCellular = path.usesInterfaceType(.cellular)
      let isWifi = path.usesInterfaceType(.wifi)
      let online = path.status == .satisfied
      let isMetered = path.isExpensive || isCellular
      self.queue.async {
        let prevOnline = (self.snapshot["online"] as? Bool) ?? false
        let prevCellular = (self.snapshot["isCellular"] as? Bool) ?? false
        let prevWifi = (self.snapshot["isWifi"] as? Bool) ?? false
        if online && (!prevOnline || isCellular != prevCellular || isWifi != prevWifi) {
          self.networkEpoch += 1
        }
        let payload: [String: Any] = [
          "isMetered": isMetered,
          "isCellular": isCellular,
          "isWifi": isWifi,
          "online": online,
          "epoch": self.networkEpoch
        ]
        self.snapshot = payload
        DispatchQueue.main.async { self.sink?(payload) }
      }
    }
    monitor.start(queue: queue)
  }

  private func stop() {
    guard started else { return }
    started = false
    monitor?.cancel()
    monitor = nil
  }
}
