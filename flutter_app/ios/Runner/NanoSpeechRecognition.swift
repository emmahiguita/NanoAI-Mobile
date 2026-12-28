import AVFoundation
import Flutter
import Speech

/// Una escucha es dueña del permiso, micrófono y resultado final que espera Flutter.
internal final class NanoSpeechRecognition {
  private let engine = AVAudioEngine()
  private var recognizer: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var completion: FlutterResult?
  private var deadline: DispatchWorkItem?
  private var interruptionObserver: NSObjectProtocol?
  private var captureSession: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?
  private var tapInstalled = false
  private var generation = 0
  private var lastPartial = ""

  /// La disponibilidad acepta el modo offline cuando el idioma ya está
  /// descargado, aunque Apple no tenga servicio en red en ese momento.
  func isAvailable(language: String) -> Bool {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
      return false
    }
    return recognizer.isAvailable || recognizer.supportsOnDeviceRecognition
  }

  /// Conserva la llamada pendiente durante los permisos y la transcripción.
  func start(language: String, partial: @escaping (String) -> Void, result: @escaping FlutterResult) {
    cancel()
    lastPartial = ""
    let id = generation
    completion = result
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      DispatchQueue.main.async {
        guard let self = self, self.generation == id else { return }
        guard status == .authorized else {
          self.fail("speech_permission_denied", "Permite el reconocimiento de voz para dictar.")
          return
        }
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
          DispatchQueue.main.async {
            guard self.generation == id else { return }
            guard granted else {
              self.fail("mic_permission_denied", "Permite el micrófono para dictar.")
              return
            }
            self.beginCapture(language: language, id: id, partial: partial)
          }
        }
      }
    }
  }

  /// Resuelve cancelación una vez e invalida callbacks de permisos y audio anteriores.
  func cancel() {
    complete(nil)
  }

  /// Detiene la captura conservando y devolviendo lo último dictado.
  ///
  /// `finishListening` llega cuando el usuario pulsa detener. Si se cancelara
  /// la tarea aquí, el texto parcial ya mostrado se perdería y Flutter
  /// recibiría `nil`. Se cierra el audio y se espera el `isFinal` de Apple con
  /// un respaldo corto para no dejar la llamada pendiente.
  func finish() {
    guard completion != nil else { return }
    if engine.isRunning { engine.stop() }
    if tapInstalled {
      engine.inputNode.removeTap(onBus: 0)
      tapInstalled = false
    }
    request?.endAudio()
    deadline?.cancel()
    let fallback = DispatchWorkItem { [weak self] in
      guard let self = self else { return }
      self.complete(self.lastPartial.isEmpty ? nil : self.lastPartial)
    }
    deadline = fallback
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: fallback)
  }

  /// Transcribe archivos locales con Apple Speech solo cuando el idioma admite modo offline.
  func transcribeFile(path: String, language: String, result: @escaping FlutterResult) {
    guard completion == nil, let file = NanoMessageDocumentHandler.localFile(path),
          let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)),
          recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
      result(nil)
      return
    }
    let id = generation
    completion = result
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      DispatchQueue.main.async {
        guard let self = self, self.generation == id else { return }
        guard status == .authorized else { self.complete(nil); return }
        self.recognizer = recognizer
        let request = SFSpeechURLRecognitionRequest(url: file)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        self.runTask(recognizer, request: request, id: id, seconds: 22, partial: { _ in })
      }
    }
  }

  /// Valida formato y ruta antes de instalar el tap para evitar fallos nativos.
  private func beginCapture(language: String, id: Int, partial: @escaping (String) -> Void) {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)),
          recognizer.isAvailable || recognizer.supportsOnDeviceRecognition else {
      fail("speech_unavailable", "El reconocimiento no está disponible para este idioma.")
      return
    }
    self.recognizer = recognizer
    let audio = AVAudioSession.sharedInstance()
    captureSession = (audio.category, audio.mode, audio.categoryOptions)
    do {
      try audio.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers])
      try audio.setActive(true)
      let input = engine.inputNode
      let hardwareFormat = input.inputFormat(forBus: 0)
      let format = input.outputFormat(forBus: 0)
      guard hardwareFormat.sampleRate > 0, hardwareFormat.channelCount > 0,
            format.sampleRate > 0, format.channelCount > 0 else {
        fail("audio_input_unavailable", "No hay una entrada de audio disponible.")
        return
      }
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      if #available(iOS 13.0, *), recognizer.supportsOnDeviceRecognition {
        request.requiresOnDeviceRecognition = true
      }
      self.request = request
      input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        request.append(buffer)
      }
      tapInstalled = true
      engine.prepare()
      try engine.start()
      runTask(recognizer, request: request, id: id, seconds: 60, partial: partial)
      observeInterruption(audio)
    } catch {
      fail("audio_error", error.localizedDescription)
    }
  }

  /// Ignora respuestas tardías y termina la operación al vencer su plazo.
  private func runTask(
    _ recognizer: SFSpeechRecognizer, request: SFSpeechRecognitionRequest,
    id: Int, seconds: Double, partial: @escaping (String) -> Void
  ) {
    task = recognizer.recognitionTask(with: request) { [weak self] recognized, error in
      DispatchQueue.main.async {
        guard let self = self, self.generation == id else { return }
        if let recognized = recognized, recognized.isFinal {
          let text = recognized.bestTranscription.formattedString
          self.complete(text.isEmpty ? nil : text)
        } else if error != nil {
          self.complete(nil)
        } else if let text = recognized?.bestTranscription.formattedString, !text.isEmpty {
          self.lastPartial = text
          partial(text)
        }
      }
    }
    let timeout = DispatchWorkItem { [weak self] in self?.finish() }
    deadline = timeout
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: timeout)
  }

  /// Una llamada o pérdida de sesión cancela el turno sin enviar texto parcial.
  private func observeInterruption(_ audio: AVAudioSession) {
    interruptionObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification, object: audio, queue: .main
    ) { [weak self] note in
      let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
      if type == AVAudioSession.InterruptionType.began.rawValue { self?.cancel() }
    }
  }

  /// Devuelve un error tipado que el canal Dart puede manejar.
  private func fail(_ code: String, _ message: String) {
    complete(FlutterError(code: code, message: message, details: nil))
  }

  /// Cierra todos los recursos antes de devolver el resultado a Flutter.
  private func complete(_ value: Any?) {
    generation += 1
    let result = completion
    completion = nil
    deadline?.cancel()
    deadline = nil
    if let observer = interruptionObserver {
      NotificationCenter.default.removeObserver(observer)
      interruptionObserver = nil
    }
    if engine.isRunning { engine.stop() }
    if tapInstalled {
      engine.inputNode.removeTap(onBus: 0)
      tapInstalled = false
    }
    request?.endAudio()
    task?.cancel()
    request = nil
    task = nil
    recognizer = nil
    if let (category, mode, options) = captureSession {
      let audio = AVAudioSession.sharedInstance()
      try? audio.setActive(false, options: [.notifyOthersOnDeactivation])
      try? audio.setCategory(category, mode: mode, options: options)
      captureSession = nil
    }
    result?(value)
    lastPartial = ""
  }
}
