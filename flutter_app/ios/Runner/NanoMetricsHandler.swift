import Flutter
import UIKit
import os

/// Manejador de telemetría y métricas de hardware: com.nanoai/device_metrics.
/// Obtiene el margen de memoria del proceso, almacenamiento y batería en iOS.
internal final class NanoMetricsHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?
  private var ownsBatteryMonitoring = false

  /// UIKit y la batería se consultan desde el hilo principal del canal.
  func register(with messenger: FlutterBinaryMessenger) {
    if !UIDevice.current.isBatteryMonitoringEnabled {
      UIDevice.current.isBatteryMonitoringEnabled = true
      ownsBatteryMonitoring = true
    }
    channel = FlutterMethodChannel(name: "com.nanoai/device_metrics", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] (call, result) in
      self?.handle(call: call, result: result)
    }
  }

  /// Libera el canal y el monitoreo que esta instancia activó.
  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
    if ownsBatteryMonitoring {
      UIDevice.current.isBatteryMonitoringEnabled = false
      ownsBatteryMonitoring = false
    }
  }

  /// Toma una instantánea de UIKit antes de delegar la lectura de almacenamiento.
  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getMetrics":
      let battery = UIDevice.current.batteryLevel
      let state = UIDevice.current.batteryState
      DispatchQueue.global(qos: .utility).async { [weak self] in
        let metrics = self?.collectMetrics(battery: battery, charging: state == .charging || state == .full) ?? [:]
        DispatchQueue.main.async { result(metrics) }
      }

    case "getDeviceIdentity":
      result(collectIdentity())

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Usa el margen del proceso que iOS publica, que puede ser menor que la RAM física.
  private func collectMetrics(battery: Float, charging: Bool) -> [String: Any] {
    let batteryPct = battery >= 0 ? Double(battery * 100) : -1.0
    let totalRamMb = Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0)
    let ramAvailableMb = min(totalRamMb, Double(os_proc_available_memory()) / (1024.0 * 1024.0))

    var storageTotalGb: Double = 0.0
    var storageFreeGb: Double = 0.0
    if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) {
      if let total = attrs[.systemSize] as? NSNumber {
        storageTotalGb = total.doubleValue / (1024.0 * 1024.0 * 1024.0)
      }
      if let free = attrs[.systemFreeSize] as? NSNumber {
        storageFreeGb = free.doubleValue / (1024.0 * 1024.0 * 1024.0)
      }
    }

    let thermalStateStr: String
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: thermalStateStr = "nominal"
    case .fair: thermalStateStr = "fair"
    case .serious: thermalStateStr = "serious"
    case .critical: thermalStateStr = "critical"
    @unknown default: thermalStateStr = "unknown"
    }

    return [
      "ramAvailableMb": ramAvailableMb,
      "ramTotalMb": totalRamMb,
      "batteryPct": batteryPct,
      "isCharging": charging,
      "storageTotalGb": storageTotalGb,
      "storageFreeGb": storageFreeGb,
      "cpuTempC": NSNull(),
      "cpuCores": ProcessInfo.processInfo.activeProcessorCount,
      "thermalState": thermalStateStr
    ]
  }

  /// Recopila metadatos verificables del dispositivo iOS físico o simulador.
  private func collectIdentity() -> [String: Any?] {
    #if targetEnvironment(simulator)
    let isPhysical = false
    #else
    let isPhysical = true
    #endif

    return [
      "manufacturer": "Apple",
      "model": UIDevice.current.model,
      "productName": UIDevice.current.name,
      "osVersion": UIDevice.current.systemVersion,
      "deviceType": "ios",
      "isPhysicalDevice": isPhysical
    ]
  }
}
