import CoreMotion
import Flutter
import UIKit
import WebKit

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
      NanoAudioCoreHandler(),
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

/// Canal nativo iOS (`com.nanoai/owl_gyroscope`) de ultra bajo consumo para inclinación 3D.
/// Usa acelerómetro pasivo a 12 Hz en cola propia (evita fusión 9-ejes/magnetómetro de CLSensorFusionService)
/// y filtra cambios menores a 0.015 antes de cruzar a Flutter, deteniéndose ante calor `.fair` o superior.
internal final class NanoGyroscopeHandler: NSObject, NanoChannelHandler, FlutterStreamHandler {
  private static let channelName = "com.nanoai/owl_gyroscope"
  private let motionManager = CMMotionManager()
  private let sensorQueue = OperationQueue()
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var lastGx = 0.0
  private var lastGy = 0.0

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
    return info.isLowPowerModeEnabled || info.thermalState != .nominal
  }

  @objc private func handlePowerOrBg() {
    if UIApplication.shared.applicationState != .active || isPowerConstrained {
      if motionManager.isAccelerometerActive { motionManager.stopAccelerometerUpdates() }
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    guard motionManager.isAccelerometerAvailable, !isPowerConstrained else { return nil }
    sensorQueue.maxConcurrentOperationCount = 1
    sensorQueue.qualityOfService = .utility
    motionManager.accelerometerUpdateInterval = 1.0 / 12.0
    motionManager.startAccelerometerUpdates(to: sensorQueue) { [weak self] data, _ in
      guard let self = self, let a = data?.acceleration else { return }
      let gx = max(-1.0, min(1.0, -a.x))
      let gy = max(-1.0, min(1.0, -a.y))
      if abs(gx - self.lastGx) < 0.015 && abs(gy - self.lastGy) < 0.015 { return }
      self.lastGx = gx
      self.lastGy = gy
      DispatchQueue.main.async { [weak self] in
        self?.eventSink?([gx, gy])
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopMotion()
    return nil
  }

  private func stopMotion() {
    if motionManager.isAccelerometerActive {
      motionManager.stopAccelerometerUpdates()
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
      } else if call.method == "ensurePinchZoom" {
        DispatchQueue.main.async {
          if let root = self.controller?.view { Self.enablePinchZoom(in: root) }
          result(true)
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Garantiza zoom táctil de 2 dedos en todo `WKWebView` activo de iOS.
  private static func enablePinchZoom(in view: UIView) {
    if let web = view as? WKWebView {
      web.configuration.ignoresViewportScaleLimits = true
      let sv = web.scrollView
      sv.isMultipleTouchEnabled = true
      sv.bouncesZoom = true
      sv.minimumZoomScale = 0.25
      sv.maximumZoomScale = 5.0
      sv.pinchGestureRecognizer?.isEnabled = true
    }
    for sub in view.subviews { enablePinchZoom(in: sub) }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }
}
