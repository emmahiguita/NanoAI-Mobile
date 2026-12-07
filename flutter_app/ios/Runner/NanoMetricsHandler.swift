import Flutter
import UIKit
import UserNotifications
import os

/// Manejador de com.nanoai/device_metrics y com.nanoai/system en iOS.
/// Obtiene memoria, almacenamiento, batería, perfil del sistema, apps esquema-verificables y alarmas.
internal final class NanoMetricsHandler: NanoChannelHandler {
  private var metricsChannel: FlutterMethodChannel?
  private var systemChannel: FlutterMethodChannel?
  private var ownsBatteryMonitoring = false

  func register(with messenger: FlutterBinaryMessenger) {
    if !UIDevice.current.isBatteryMonitoringEnabled {
      UIDevice.current.isBatteryMonitoringEnabled = true
      ownsBatteryMonitoring = true
    }
    metricsChannel = FlutterMethodChannel(name: "com.nanoai/device_metrics", binaryMessenger: messenger)
    metricsChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleMetrics(call: call, result: result)
    }
    systemChannel = FlutterMethodChannel(name: "com.nanoai/system", binaryMessenger: messenger)
    systemChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleSystem(call: call, result: result)
    }
  }

  func detach() {
    metricsChannel?.setMethodCallHandler(nil)
    metricsChannel = nil
    systemChannel?.setMethodCallHandler(nil)
    systemChannel = nil
    if ownsBatteryMonitoring {
      UIDevice.current.isBatteryMonitoringEnabled = false
      ownsBatteryMonitoring = false
    }
  }

  private func handleMetrics(call: FlutterMethodCall, result: @escaping FlutterResult) {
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
    case "trimMemory":
      URLCache.shared.removeAllCachedResponses()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleSystem(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "getDeviceProfile":
      let major = Int(UIDevice.current.systemVersion.split(separator: ".").first ?? "17") ?? 17
      result([
        "manufacturer": "Apple",
        "model": UIDevice.current.model,
        "sdkInt": major,
        "release": UIDevice.current.systemVersion,
        "defaultLauncherPackage": "com.apple.springboard"
      ])
    case "getDefaultLauncher":
      result("com.apple.springboard")
    case "listLaunchableApps":
      let probes: [(String, String, String)] = [
        ("whatsapp://", "com.whatsapp", "WhatsApp"),
        ("chatgpt://", "com.openai.chat", "ChatGPT"),
        ("claude://", "com.anthropic.claude", "Claude")
      ]
      let installed: [[String: Any]] = probes.compactMap { scheme, pkg, label in
        guard let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) else { return nil }
        return [
          "packageName": pkg,
          "label": label,
          "enabled": true,
          "systemApp": false,
          "launchable": true
        ]
      }
      result(installed)
    case "openSystemDestination":
      let dest = (args["destination"] as? String ?? "").lowercased()
      if ["settings", "app_settings", "notification_settings", "wifi", "bluetooth"].contains(dest),
         let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url, options: [:]) { ok in
          result(["opened": ok, "error": ok ? "" : "launch_failed"])
        }
      } else {
        result(["opened": false, "error": "unsupported_destination"])
      }
    case "setSystemAlarm":
      let hour = (args["hour"] as? Int) ?? 8
      let minutes = (args["minutes"] as? Int) ?? 0
      let message = (args["message"] as? String) ?? "Alarma de NanoAI"
      scheduleLocalAlarm(hour: hour, minutes: minutes, message: message, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func scheduleLocalAlarm(hour: Int, minutes: Int, message: String, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
      guard granted else {
        DispatchQueue.main.async { result(["ok": false, "error": "permission_denied"]) }
        return
      }
      var comps = DateComponents()
      comps.hour = max(0, min(23, hour))
      comps.minute = max(0, min(59, minutes))
      let content = UNMutableNotificationContent()
      content.title = "Alarma · NanoAI"
      content.body = message.isEmpty ? "Recordatorio programado" : message
      content.sound = .default
      let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
      let req = UNNotificationRequest(identifier: "nano.alarm.\(hour).\(minutes)", content: content, trigger: trigger)
      center.add(req) { err in
        DispatchQueue.main.async { result(["ok": err == nil]) }
      }
    }
  }

  private func collectMetrics(battery: Float, charging: Bool) -> [String: Any] {
    let batteryPct = battery >= 0 ? Double(battery * 100) : -1.0
    let totalRamMb = Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0)
    let ramAvailableMb = min(totalRamMb, Double(os_proc_available_memory()) / (1024.0 * 1024.0))
    var storageTotalGb = 0.0, storageFreeGb = 0.0
    if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) {
      if let total = attrs[.systemSize] as? NSNumber { storageTotalGb = total.doubleValue / 1_073_741_824.0 }
      if let free = attrs[.systemFreeSize] as? NSNumber { storageFreeGb = free.doubleValue / 1_073_741_824.0 }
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
      "ramAvailableMb": ramAvailableMb, "ramTotalMb": totalRamMb,
      "batteryPct": batteryPct, "isCharging": charging,
      "storageTotalGb": storageTotalGb, "storageFreeGb": storageFreeGb,
      "cpuTempC": NSNull(), "cpuCores": ProcessInfo.processInfo.activeProcessorCount,
      "thermalState": thermalStateStr,
      "isLowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled
    ]
  }

  private func collectIdentity() -> [String: Any?] {
    #if targetEnvironment(simulator)
    let isPhysical = false
    #else
    let isPhysical = true
    #endif
    return [
      "manufacturer": "Apple", "model": UIDevice.current.model,
      "productName": UIDevice.current.name, "osVersion": UIDevice.current.systemVersion,
      "deviceType": "ios", "isPhysicalDevice": isPhysical
    ]
  }
}
