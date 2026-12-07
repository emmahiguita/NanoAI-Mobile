import AVFoundation
import Flutter

/// Conserva el contrato de notas de voz de Flutter con grabación y reproducción reales.
internal final class NanoSpeechAudioFiles {
  private var recorder: AVAudioRecorder?
  private var player: AVAudioPlayer?
  private var pendingRecording: FlutterResult?
  private var generation = 0
  private var recordingSession: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

  /// Comparte resultados con Android: ruta de grabación, éxito o duración en milisegundos.
  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) -> Bool {
    let path = (call.arguments as? [String: Any])?["path"] as? String ?? ""
    switch call.method {
    case "playAudioFile":
      result(play(path))
    case "stopAudioFile":
      result(stopPlayer())
    case "getAudioDuration":
      audioDuration(path, result: result)
    case "stopRecordingAudio":
      result(finishRecording())
    case "cancelRecordingAudio":
      result(cancelRecording())
    default:
      return false
    }
    return true
  }

  /// Solicita micrófono y espera la respuesta sin permitir que un callback viejo grabe.
  func startRecording(result: @escaping FlutterResult) {
    _ = cancelRecording()
    _ = stopPlayer()
    let id = generation
    pendingRecording = result
    AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
      DispatchQueue.main.async {
        guard let self = self, self.generation == id, let completion = self.pendingRecording else { return }
        self.pendingRecording = nil
        guard granted else { completion(nil); return }
        completion(self.beginRecording())
      }
    }
  }

  /// Descarta únicamente el borrador activo al liberar el canal o ceder el micrófono.
  func detach() {
    _ = cancelRecording()
    _ = stopPlayer()
  }

  /// Valida el archivo local antes de abrirlo con el decodificador de iOS.
  private func localAudioURL(_ path: String) -> URL? {
    let url: URL
    if path.hasPrefix("/") {
      url = URL(fileURLWithPath: path)
    } else if let parsed = URL(string: path), parsed.isFileURL, parsed.path.hasPrefix("/") {
      url = parsed
    } else {
      return nil
    }
    guard FileManager.default.isReadableFile(atPath: url.path) else { return nil }
    return url
  }

  /// Reemplaza una reproducción previa solo cuando el nuevo archivo es válido.
  private func play(_ path: String) -> Bool {
    guard recorder == nil, let url = localAudioURL(path),
          let next = try? AVAudioPlayer(contentsOf: url) else { return false }
    _ = stopPlayer()
    guard next.play() else { return false }
    player = next
    return true
  }

  /// Suelta el decodificador para que cerrar una nota no retenga su archivo.
  private func stopPlayer() -> Bool {
    player?.stop()
    player = nil
    return true
  }

  /// Lee metadatos del archivo fuera de la UI, sin iniciar reproducción.
  private func audioDuration(_ path: String, result: @escaping FlutterResult) {
    guard let url = localAudioURL(path) else { result(0); return }
    DispatchQueue.global(qos: .utility).async {
      let duration = (try? AVAudioPlayer(contentsOf: url).duration) ?? 0
      let milliseconds = duration.isFinite && duration >= 0 && duration < Double(Int.max) / 1_000
        ? Int((duration * 1_000).rounded(.down))
        : 0
      DispatchQueue.main.async { result(milliseconds) }
    }
  }

  /// Abre una grabación AAC temporal y devuelve la ruta solo si comenzó la captura.
  private func beginRecording() -> String? {
    let audio = AVAudioSession.sharedInstance()
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nano_voice_\(UUID().uuidString).m4a")
    recordingSession = (audio.category, audio.mode, audio.categoryOptions)
    do {
      try audio.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
      try audio.setActive(true)
      let next = try AVAudioRecorder(url: url, settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: 44_100,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
      ])
      guard next.record() else {
        restoreRecordingSession()
        try? FileManager.default.removeItem(at: url)
        return nil
      }
      recorder = next
      return url.path
    } catch {
      restoreRecordingSession()
      try? FileManager.default.removeItem(at: url)
      return nil
    }
  }

  /// Cierra el contenedor y conserva solo una nota con bytes escritos.
  private func finishRecording() -> String? {
    guard let active = recorder else {
      _ = cancelRecording()
      return nil
    }
    active.stop()
    recorder = nil
    restoreRecordingSession()
    let size = (try? active.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    guard size > 0 else {
      try? FileManager.default.removeItem(at: active.url)
      return nil
    }
    return active.url.path
  }

  /// Cancela la solicitud pendiente y borra el archivo de la grabación activa.
  private func cancelRecording() -> Bool {
    generation += 1
    let waiting = pendingRecording
    pendingRecording = nil
    waiting?(nil)
    if let active = recorder {
      active.stop()
      recorder = nil
      restoreRecordingSession()
      try? FileManager.default.removeItem(at: active.url)
    }
    return true
  }

  /// Devuelve la sesión de audio a la configuración previa de la app.
  private func restoreRecordingSession() {
    guard let (category, mode, options) = recordingSession else { return }
    let audio = AVAudioSession.sharedInstance()
    try? audio.setActive(false, options: [.notifyOthersOnDeactivation])
    try? audio.setCategory(category, mode: mode, options: options)
    recordingSession = nil
  }
}
