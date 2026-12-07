import CoreMotion
import Flutter
import UIKit

/// Protocolo base para cada manejador de canal nativo iOS.
/// Permite modularizar la responsabilidad de cada Platform Channel bajo SOLID.
internal protocol NanoChannelHandler: AnyObject {
  func register(with messenger: FlutterBinaryMessenger)
  func detach()
}

/// Coordinador central de registro de Platform Channels en iOS.
/// Conecta los handlers especializados desacoplados de AppDelegate.
internal final class NanoChannelRegistrar {
  private var handlers: [NanoChannelHandler] = []

  /// Registra todos los canales nativos de NanoAI para el engine de Flutter.
  func registerAll(with controller: FlutterViewController) {
    detachAll()
    let messenger = controller.binaryMessenger

    handlers = [
      NanoBrowserAdblockHandler(controller: controller),
      NanoRuntimeHandler(),
      NanoMetricsHandler(),
      NanoEngineHandler(),
      NanoPermissionsHandler(),
      NanoContactsHandler(controller: controller),
      NanoAgentHandler(),
      NanoMediaCaptureHandler(),
      NanoNetworkMeteredHandler(),
      NanoNotificationsHandler(),
      NanoSpeechHandler(),
      NanoLiveAudioHandler(),
      NanoMessageDocumentHandler(),
      NanoDataStudioHandler(),
      NanoLanguageHandler(),
      NanoGyroscopeHandler(),
      NanoBrowserCompatibilityHandler(controller: controller)
    ]

    for handler in handlers {
      handler.register(with: messenger)
    }
  }

  /// Libera referencias a canales cuando el ciclo de vida de la vista finaliza.
  func detachAll() {
    for handler in handlers {
      handler.detach()
    }
    handlers.removeAll()
  }
}

/// Canal nativo iOS (`com.nanoai/owl_gyroscope`) para mirada y reflejos 3D del búho Nano.
/// Usa `CoreMotion` (`CMMotionManager`) a 30 Hz solo cuando hay un suscriptor activo
/// en Flutter (`onListen`) y detiene el sensor en `onCancel` / `detach` (0 % en reposo).
internal final class NanoGyroscopeHandler: NSObject, NanoChannelHandler, FlutterStreamHandler {
  private static let channelName = "com.nanoai/owl_gyroscope"
  private let motionManager = CMMotionManager()
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterEventChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setStreamHandler(self)
    eventChannel = channel
    let nc = NotificationCenter.default
    nc.addObserver(self, selector: #selector(handlePowerOrBg), name: UIApplication.didEnterBackgroundNotification, object: nil)
    nc.addObserver(self, selector: #selector(handlePowerOrBg), name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
    nc.addObserver(self, selector: #selector(handlePowerOrBg), name: .NSProcessInfoPowerStateDidChange, object: nil)
  }

  func detach() {
    NotificationCenter.default.removeObserver(self)
    stopMotion()
    eventChannel?.setStreamHandler(nil)
    eventChannel = nil
  }

  private var isPowerConstrained: Bool {
    let info = ProcessInfo.processInfo
    return info.isLowPowerModeEnabled || info.thermalState == .serious || info.thermalState == .critical
  }

  @objc private func handlePowerOrBg() {
    if UIApplication.shared.applicationState != .active || isPowerConstrained {
      if motionManager.isDeviceMotionActive { motionManager.stopDeviceMotionUpdates() }
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    guard motionManager.isDeviceMotionAvailable, !isPowerConstrained else { return nil }
    motionManager.deviceMotionUpdateInterval = 1.0 / 24.0
    motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
      guard let self = self, let sink = self.eventSink, let g = motion?.gravity else { return }
      let gx = max(-1.0, min(1.0, -g.x))
      let gy = max(-1.0, min(1.0, -g.y))
      sink([gx, gy])
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopMotion()
    return nil
  }

  private func stopMotion() {
    if motionManager.isDeviceMotionActive {
      motionManager.stopDeviceMotionUpdates()
    }
    eventSink = nil
  }
}

/// Canal nativo iOS (`com.nanoai/browser_compatibility`) para compatibilidad WebView.
/// Oculta el teclado del sistema sobre WKWebView (PlatformView) antes de abrir menús flotantes.
internal final class NanoBrowserCompatibilityHandler: NanoChannelHandler {
  private weak var controller: FlutterViewController?
  private var channel: FlutterMethodChannel?

  init(controller: FlutterViewController) {
    self.controller = controller
  }

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.nanoai/browser_compatibility",
      binaryMessenger: messenger
    )
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "hideSoftKeyboard" {
        DispatchQueue.main.async {
          self.controller?.view.endEditing(true)
          UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
          )
          result(true)
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }
}
