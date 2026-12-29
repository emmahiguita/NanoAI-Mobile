import AVFoundation
import Foundation
import MediaPlayer

/// Puente iOS de `AVAudioSession` y `MediaPlayer` para `NanoAudioCoreHandler`.
///
/// QUÉ HACE:
/// - Configura `.playback` solo si no hay sesión `.playAndRecord` activa (voz/llamadas).
/// - Observa interrupciones (`interruptionNotification`) y desconexión de audífonos
///   (`routeChangeNotification` -> `oldDeviceUnavailable`) para pausar/reanudar según Apple HIG.
/// - Publica metadatos en `MPNowPlayingInfoCenter` y registra `MPRemoteCommandCenter`
///   (Play/Pause/Seek) para pantalla bloqueada y Centro de Control.
///
/// CÓMO FUNCIONA:
/// Se adjunta una vez por instancia de `NanoAudioCoreHandler` y libera todos los observadores
/// y targets de comandos en `detach()` para evitar fugas o duplicados.
///
/// POR QUÉ EXISTE:
/// Mantiene `NanoAudioCoreHandler.swift` bajo `< 200` líneas separando ciclo de vida del SO (SRP).
internal final class NanoAudioSessionBridge {
  private var interruptionObserver: NSObjectProtocol?
  private var routeObserver: NSObjectProtocol?
  private var commandTargets: [(MPRemoteCommand, Any)] = []
  private var pausedByInterruption = false

  var onPauseRequested: (() -> Void)?
  var onResumeRequested: (() -> Void)?
  var onSeekRequested: ((Double) -> Void)?
  var isPlayingProvider: (() -> Bool)?

  /// Activa `.playback` sin interrumpir una sesión activa de micrófono/voz.
  func configurePlaybackIfSafe() {
    let session = AVAudioSession.sharedInstance()
    guard session.category != .playAndRecord else { return }
    try? session.setCategory(
      .playback,
      mode: .default,
      options: [.allowAirPlay, .allowBluetoothA2DP]
    )
    try? session.setActive(true)
  }

  /// Conecta interrupciones, cambios de ruta y controles de pantalla bloqueada.
  func attach() {
    detach()
    let nc = NotificationCenter.default
    let session = AVAudioSession.sharedInstance()

    interruptionObserver = nc.addObserver(
      forName: AVAudioSession.interruptionNotification,
      object: session,
      queue: .main
    ) { [weak self] note in
      self?.handleInterruption(note)
    }

    routeObserver = nc.addObserver(
      forName: AVAudioSession.routeChangeNotification,
      object: session,
      queue: .main
    ) { [weak self] note in
      guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
            let reason = AVAudioSession.RouteChangeReason(rawValue: raw),
            reason == .oldDeviceUnavailable else { return }
      self?.pausedByInterruption = false
      self?.onPauseRequested?()
    }

    let cc = MPRemoteCommandCenter.shared()
    registerTarget(cc.playCommand) { [weak self] _ in
      self?.onResumeRequested?(); return .success
    }
    registerTarget(cc.pauseCommand) { [weak self] _ in
      self?.pausedByInterruption = false
      self?.onPauseRequested?(); return .success
    }
    registerTarget(cc.togglePlayPauseCommand) { [weak self] _ in
      guard let self else { return .commandFailed }
      if self.isPlayingProvider?() == true {
        self.pausedByInterruption = false
        self.onPauseRequested?()
      } else {
        self.onResumeRequested?()
      }
      return .success
    }
    registerTarget(cc.changePlaybackPositionCommand) { [weak self] event in
      guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
        return .commandFailed
      }
      self?.onSeekRequested?(posEvent.positionTime)
      return .success
    }
  }

  /// Actualiza o limpia la tarjeta de reproducción en pantalla bloqueada y Centro de Control.
  func updateNowPlaying(title: String?, positionSec: Double, durationSec: Double, rate: Float) {
    guard let title, !title.isEmpty else {
      MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
      return
    }
    var info: [String: Any] = [
      MPMediaItemPropertyTitle: title,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: max(0, positionSec),
      MPNowPlayingInfoPropertyPlaybackRate: rate
    ]
    if durationSec.isFinite && durationSec > 0 {
      info[MPMediaItemPropertyPlaybackDuration] = durationSec
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  /// Libera observadores y handlers remotos de forma determinista.
  func detach() {
    let nc = NotificationCenter.default
    if let o = interruptionObserver { nc.removeObserver(o) }
    if let o = routeObserver { nc.removeObserver(o) }
    interruptionObserver = nil
    routeObserver = nil
    for (cmd, target) in commandTargets { cmd.removeTarget(target) }
    commandTargets.removeAll()
    pausedByInterruption = false
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }

  private func registerTarget(
    _ command: MPRemoteCommand,
    handler: @escaping (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus
  ) {
    command.isEnabled = true
    let token = command.addTarget(handler: handler)
    commandTargets.append((command, token))
  }

  private func handleInterruption(_ note: Notification) {
    guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
          let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
    switch type {
    case .began:
      if isPlayingProvider?() == true {
        pausedByInterruption = true
        onPauseRequested?()
      }
    case .ended:
      guard pausedByInterruption else { return }
      pausedByInterruption = false
      let optsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
      if AVAudioSession.InterruptionOptions(rawValue: optsRaw).contains(.shouldResume) {
        onResumeRequested?()
      }
    @unknown default:
      break
    }
  }
}
