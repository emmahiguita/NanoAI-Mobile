import AVFoundation
import Flutter
import UIKit
import UserNotifications

/// AppDelegate principal de NanoAI en iOS.
/// Configura AVAudioSession(.playback) para PiP/audio en segundo plano,
/// registra canales nativos y conecta el toque de notificaciones con com.nanoai/navigation.
@main
@objc class AppDelegate: FlutterAppDelegate {
  private let registrar = NanoChannelRegistrar()
  private var navChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configurePlaybackAudioSession()
    configureBoundedCaches()
    UNUserNotificationCenter.current().delegate = self
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      registrar.registerAll(with: controller)
      let channel = FlutterMethodChannel(
        name: "com.nanoai/navigation",
        binaryMessenger: controller.binaryMessenger
      )
      navChannel = channel
      NanoDeepLinkBridge.shared.attach(channel: channel)
    }

    if let url = launchOptions?[.url] as? URL {
      NanoDeepLinkBridge.shared.handle(url: url)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    configurePlaybackAudioSession()
    super.applicationWillResignActive(application)
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    configurePlaybackAudioSession()
    // Concede una ventana breve para que WKWebView reanude audio HTML5 en segundo plano.
    var bgTask: UIBackgroundTaskIdentifier = .invalid
    bgTask = application.beginBackgroundTask(withName: "NanoAudioContinue") {
      application.endBackgroundTask(bgTask)
      bgTask = .invalid
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
      if bgTask != .invalid {
        application.endBackgroundTask(bgTask)
        bgTask = .invalid
      }
    }
    super.applicationDidEnterBackground(application)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if NanoDeepLinkBridge.shared.handle(url: url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }

  override func applicationWillTerminate(_ application: UIApplication) {
    registrar.detachAll()
    NanoDeepLinkBridge.shared.detach()
    navChannel = nil
    super.applicationWillTerminate(application)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound, .badge])
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let route = response.notification.request.content.userInfo["route"] as? String,
       !route.isEmpty {
      navChannel?.invokeMethod("navigate", arguments: route)
    }
    completionHandler()
  }

  private func configurePlaybackAudioSession() {
    let session = AVAudioSession.sharedInstance()
    guard session.category != .playAndRecord else { return }
    try? session.setCategory(
      .playback,
      mode: .default,
      options: [.allowAirPlay, .allowBluetoothA2DP]
    )
    try? session.setActive(true)
  }

  override func applicationDidReceiveMemoryWarning(_ application: UIApplication) {
    // No invocar super: FlutterAppDelegate no implementa este selector opcional y lanza
    // NSInvalidArgumentException (SIGABRT confirmado en Runner-2026-12-07-210415.ips).
    URLCache.shared.removeAllCachedResponses()
  }

  private func configureBoundedCaches() {
    URLCache.shared = URLCache(
      memoryCapacity: 16 * 1024 * 1024,
      diskCapacity: 64 * 1024 * 1024
    )
  }
}
