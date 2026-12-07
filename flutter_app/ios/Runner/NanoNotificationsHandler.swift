import Flutter
import UIKit
import UserNotifications

/// Manejador de notificaciones locales, panel propio y canales de eventos en iOS.
/// Publica borradores y promociones vía UNUserNotificationCenter y evita
/// MissingPluginException en EventChannels y com.nanoai/automation_background.
internal final class NanoNotificationsHandler: NSObject, NanoChannelHandler {
  private static let alwaysShowKey = "nano_always_show_in_panel"
  private static let confirmationId = "nano.automation.confirmation"

  private var notificationsChannel: FlutterMethodChannel?
  private var backgroundChannel: FlutterMethodChannel?
  private var eventChannels: [FlutterEventChannel] = []
  private let streamHandler = _NanoEmptyStreamHandler()

  func register(with messenger: FlutterBinaryMessenger) {
    notificationsChannel = FlutterMethodChannel(
      name: "com.nanoai/notifications",
      binaryMessenger: messenger
    )
    notificationsChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleNotifications(call: call, result: result)
    }

    backgroundChannel = FlutterMethodChannel(
      name: "com.nanoai/automation_background",
      binaryMessenger: messenger
    )
    backgroundChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handleBackground(call: call, result: result)
    }

    let streamNames = [
      "com.nanoai/notification_events",
      "com.nanoai/notification_history_events",
      "com.nanoai/automation_confirmation_events"
    ]
    eventChannels = streamNames.map { name in
      let ch = FlutterEventChannel(name: name, binaryMessenger: messenger)
      ch.setStreamHandler(streamHandler)
      return ch
    }
  }

  func detach() {
    notificationsChannel?.setMethodCallHandler(nil)
    notificationsChannel = nil
    backgroundChannel?.setMethodCallHandler(nil)
    backgroundChannel = nil
    for ch in eventChannels { ch.setStreamHandler(nil) }
    eventChannels.removeAll()
  }

  private func handleNotifications(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "status", "getStatus":
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        let localOk = settings.authorizationStatus == .authorized ||
          settings.authorizationStatus == .provisional
        DispatchQueue.main.async {
          result([
            "connected": false,
            "accessGranted": false,
            "enabled": localOk,
            "localAuthorization": localOk,
            "platform": "ios",
            "thirdPartyNotificationAccess": false,
            "reason": "iOS sandbox blocks cross-app notification listeners."
          ])
        }
      }
    case "isServiceEnabled", "requestAccess":
      result(false)
    case "requestLocalAuthorization":
      UNUserNotificationCenter.current().requestAuthorization(
        options: [.alert, .badge, .sound]
      ) { granted, _ in
        DispatchQueue.main.async { result(granted) }
      }
    case "notifyDraftReady":
      let sender = args["sender"] as? String ?? "Borrador de Nano"
      let body = args["draftText"] as? String ?? ""
      let draftId = args["draftId"] as? String ?? UUID().uuidString
      postLocalNotification(
        id: "nano.draft.\(draftId)",
        title: sender,
        subtitle: nil,
        body: body,
        imagePath: nil,
        userInfo: ["draftId": draftId, "route": "/messages"],
        result: result
      )
    case "notifyPromotionReady":
      let promoId = args["promoId"] as? String ?? UUID().uuidString
      let title = args["title"] as? String ?? "Nano Negocio"
      let benefit = args["benefit"] as? String ?? ""
      let details = args["details"] as? String ?? ""
      let body = details.isEmpty ? benefit : "\(benefit) — \(details)"
      postLocalNotification(
        id: "nano.promo.\(promoId)",
        title: title,
        subtitle: benefit.isEmpty ? nil : benefit,
        body: body,
        imagePath: args["imagePath"] as? String,
        userInfo: ["promoId": promoId, "route": args["route"] as? String ?? "/business"],
        result: result
      )
    case "showAutomationConfirmation":
      postLocalNotification(
        id: Self.confirmationId,
        title: "NanoAI",
        subtitle: nil,
        body: "Toca para confirmar la automatización pendiente.",
        imagePath: nil,
        userInfo: ["route": "/"],
        result: result
      )
    case "dismissAutomationConfirmation":
      UNUserNotificationCenter.current()
        .removeDeliveredNotifications(withIdentifiers: [Self.confirmationId])
      UNUserNotificationCenter.current()
        .removePendingNotificationRequests(withIdentifiers: [Self.confirmationId])
      result(nil)
    case "list", "getNotificationHistory", "claimInbox":
      result([])
    case "cleanupInbox":
      result(0)
    case "completeEvent":
      result(true)
    case "reply":
      result([
        "ok": false,
        "error": "iOS sandbox prevents automated third-party notification replies."
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleBackground(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let defaults = UserDefaults.standard
    switch call.method {
    case "status":
      let alwaysShow = defaults.object(forKey: Self.alwaysShowKey) as? Bool ?? true
      result(["alwaysShowInPanel": alwaysShow, "platform": "ios"])
    case "setAlwaysShowInPanel":
      let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? true
      defaults.set(enabled, forKey: Self.alwaysShowKey)
      result(true)
    case "openAppNotificationSettings":
      let target: String
      if #available(iOS 16.0, *) {
        target = UIApplication.openNotificationSettingsURLString
      } else {
        target = UIApplication.openSettingsURLString
      }
      guard let url = URL(string: target) else { result(false); return }
      UIApplication.shared.open(url, options: [:]) { result($0) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func postLocalNotification(
    id: String,
    title: String,
    subtitle: String?,
    body: String,
    imagePath: String?,
    userInfo: [AnyHashable: Any],
    result: @escaping FlutterResult
  ) {
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
      guard granted else {
        DispatchQueue.main.async { result(false) }
        return
      }
      let content = UNMutableNotificationContent()
      content.title = title
      if let subtitle = subtitle, !subtitle.isEmpty { content.subtitle = subtitle }
      content.body = body
      content.sound = .default
      content.userInfo = userInfo
      if let path = imagePath, !path.isEmpty, FileManager.default.fileExists(atPath: path) {
        let src = URL(fileURLWithPath: path)
        let tmp = FileManager.default.temporaryDirectory
          .appendingPathComponent("\(UUID().uuidString)_\(src.lastPathComponent)")
        if (try? FileManager.default.copyItem(at: src, to: tmp)) != nil,
           let attachment = try? UNNotificationAttachment(identifier: "media", url: tmp) {
          content.attachments = [attachment]
        }
      }
      let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
      center.add(req) { error in
        DispatchQueue.main.async { result(error == nil) }
      }
    }
  }
}

private final class _NanoEmptyStreamHandler: NSObject, FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? { nil }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { nil }
}
