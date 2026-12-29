import AVFoundation
import Flutter
import UIKit

/// Canal nativo iOS (`dev.nanoai.mobile/audio_core`) basado en `AVPlayer`.
///
/// QUÉ HACE:
/// Reproduce audio local/descargado (`Documents/NanoAI/Music` y formatos nativos iOS),
/// observa errores de `AVPlayerItem.status` vía KVO, integra `NanoAudioSessionBridge`
/// (interrupciones, desconexión de audífonos y pantalla bloqueada) y emite progreso cada `0.5 s`.
///
/// POR QUÉ EXISTE:
/// Da paridad real en iPhone al reproductor de Descargas cumpliendo Apple HIG (< 199 líneas).
internal final class NanoAudioCoreHandler: NanoChannelHandler {
  private static let methodChannelName = "dev.nanoai.mobile/audio_core"
  private static let eventChannelName = "dev.nanoai.mobile/audio_core_events"

  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var player: AVPlayer?
  private var timeObserver: Any?
  private var endObserver: NSObjectProtocol?
  private var statusObservation: NSKeyValueObservation?
  private let sessionBridge = NanoAudioSessionBridge()
  private var currentTitle: String?
  private var playbackSpeed: Float = 1.0
  private var maxBitrateBps: Int = 64_000
  private var isEnded = false
  private var lastError: String?
  private let ioQueue = DispatchQueue(label: "dev.nanoai.audio_core.io", qos: .utility)

  func register(with messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(name: Self.methodChannelName, binaryMessenger: messenger)
    methods.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    methodChannel = methods
    let events = FlutterEventChannel(name: Self.eventChannelName, binaryMessenger: messenger)
    events.setStreamHandler(NanoAudioCoreStreamHandler(owner: self))
    eventChannel = events

    sessionBridge.onPauseRequested = { [weak self] in self?.player?.pause(); self?.emitState() }
    sessionBridge.onResumeRequested = { [weak self] in
      guard let self, let p = self.player else { return }
      self.lastError = nil; self.isEnded = false
      p.playImmediately(atRate: self.playbackSpeed); self.emitState()
    }
    sessionBridge.onSeekRequested = { [weak self] sec in
      self?.player?.seek(to: CMTime(seconds: max(0, sec), preferredTimescale: 600)) { [weak self] _ in self?.emitState() }
    }
    sessionBridge.isPlayingProvider = { [weak self] in
      guard let self, let p = self.player else { return false }
      return p.rate > 0 && !self.isEnded
    }
  }

  func detach() {
    stopPlayer(clearTitle: true)
    sessionBridge.detach()
    methodChannel?.setMethodCallHandler(nil); methodChannel = nil
    eventChannel?.setStreamHandler(nil); eventChannel = nil
    eventSink = nil
  }

  fileprivate func setSink(_ sink: FlutterEventSink?) {
    eventSink = sink
    if sink != nil { emitState() }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "play": handlePlay(args: args, result: result)
    case "pause": player?.pause(); emitState(); result(stateMap())
    case "resume":
      lastError = nil; isEnded = false
      player?.playImmediately(atRate: playbackSpeed); emitState(); result(stateMap())
    case "stop":
      stopPlayer(clearTitle: true); sessionBridge.detach()
      lastError = nil; isEnded = false; emitState(); result(stateMap())
    case "seek":
      let ms = (args?["positionMs"] as? NSNumber)?.doubleValue ?? 0
      player?.seek(to: CMTime(seconds: max(0, ms / 1000.0), preferredTimescale: 600)) { [weak self] _ in
        self?.emitState()
      }
      result(stateMap())
    case "setSpeed":
      playbackSpeed = max(0.5, min(2.5, (args?["speed"] as? NSNumber)?.floatValue ?? 1.0))
      if let p = player, p.rate > 0 { p.rate = playbackSpeed }
      emitState(); result(["speed": Double(playbackSpeed)])
    case "setDataMode":
      let mode = args?["mode"] as? String ?? "balanced"
      maxBitrateBps = NanoAudioLibraryScanner.bitrateForMode(mode)
      player?.currentItem?.preferredPeakBitRate = Double(maxBitrateBps)
      result(["mode": mode, "maxAudioBitrateBps": maxBitrateBps])
    case "listLocalAudio":
      ioQueue.async { let rows = NanoAudioLibraryScanner.scanLocalAudio(); DispatchQueue.main.async { result(rows) } }
    case "extractArtwork":
      let rawUri = args?["uri"] as? String ?? ""
      ioQueue.async { let path = NanoAudioLibraryScanner.extractArtwork(uriString: rawUri); DispatchQueue.main.async { result(path) } }
    case "listDownloads": result([[String: Any]]())
    case "download": result(false)
    case "removeDownload", "setWifiOnly": result(true)
    case "getState": result(stateMap())
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func handlePlay(args: [String: Any]?, result: @escaping FlutterResult) {
    let rawUrl = (args?["url"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: rawUrl), NanoAudioLibraryScanner.isAuthorized(url) else {
      result(FlutterError(code: "UNAUTHORIZED_SOURCE", message: "Solo fuentes locales o directas autorizadas", details: nil))
      return
    }
    let ext = url.pathExtension.lowercased()
    if url.isFileURL && !ext.isEmpty && !NanoAudioLibraryScanner.audioExts.contains(ext) {
      result(FlutterError(code: "UNSUPPORTED_FORMAT", message: "Formato .$ext no compatible con AVPlayer en iOS (usa M4A/MP3).", details: nil))
      return
    }
    if let bps = (args?["maxBitrateBps"] as? NSNumber)?.intValue, (16_000...320_000).contains(bps) {
      maxBitrateBps = bps
    }
    sessionBridge.configurePlaybackIfSafe()
    sessionBridge.attach()
    stopPlayer(clearTitle: false)
    currentTitle = url.deletingPathExtension().lastPathComponent
    lastError = nil; isEnded = false

    let item = AVPlayerItem(url: url)
    item.preferredPeakBitRate = Double(maxBitrateBps)
    let p = AVPlayer(playerItem: item)
    player = p
    statusObservation = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
      guard let self, observed.status == .failed else { return }
      self.lastError = observed.error?.localizedDescription ?? "No se pudo decodificar el audio en iOS"
      self.isEnded = false; self.emitState()
    }
    endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      self?.isEnded = true; self?.emitState()
    }
    timeObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] _ in
      self?.emitState()
    }
    p.playImmediately(atRate: playbackSpeed)
    emitState(); result(stateMap())
  }

  private func stopPlayer(clearTitle: Bool) {
    statusObservation?.invalidate(); statusObservation = nil
    if let obs = timeObserver, let p = player { p.removeTimeObserver(obs) }
    timeObserver = nil
    if let end = endObserver { NotificationCenter.default.removeObserver(end) }
    endObserver = nil
    player?.pause(); player?.replaceCurrentItem(with: nil); player = nil
    if clearTitle { currentTitle = nil }
  }

  private func stateMap() -> [String: Any] {
    let p = player
    let posSec = p.map { CMTimeGetSeconds($0.currentTime()) } ?? 0
    let durSec = p?.currentItem.map { CMTimeGetSeconds($0.duration) } ?? 0
    let safePos = posSec.isFinite && posSec > 0 ? posSec : 0
    let safeDur = durSec.isFinite && durSec > 0 ? durSec : 0
    let playing = (p?.rate ?? 0) > 0 && !isEnded && lastError == nil
    let ps = isEnded ? 4 : (lastError != nil ? 1 : (p?.currentItem == nil ? 1 : (p?.timeControlStatus == .waitingToPlayAtSpecifiedRate ? 2 : 3)))
    let label = isEnded ? "ended" : (lastError != nil ? "error" : (ps == 2 ? "buffering" : (ps == 3 ? "ready" : "idle")))
    sessionBridge.updateNowPlaying(title: currentTitle, positionSec: safePos, durationSec: safeDur, rate: playing ? playbackSpeed : 0)
    var map: [String: Any] = [
      "playing": playing, "positionMs": Int(safePos * 1000), "durationMs": Int(safeDur * 1000),
      "maxAudioBitrateBps": maxBitrateBps, "playbackState": ps, "state": label, "speed": Double(playbackSpeed)
    ]
    if let err = lastError { map["error"] = err }
    return map
  }

  private func emitState() {
    guard let sink = eventSink else { return }
    let snapshot = stateMap()
    DispatchQueue.main.async { sink(snapshot) }
  }
}

private final class NanoAudioCoreStreamHandler: NSObject, FlutterStreamHandler {
  weak var owner: NanoAudioCoreHandler?
  init(owner: NanoAudioCoreHandler) { self.owner = owner }
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? { owner?.setSink(events); return nil }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { owner?.setSink(nil); return nil }
}
