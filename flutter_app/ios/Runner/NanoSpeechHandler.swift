import AVFoundation
import Flutter
import UIKit

/// Adapta la voz nativa de iOS a los tipos y eventos que usa Flutter en Android.
internal final class NanoSpeechHandler: NSObject, NanoChannelHandler, FlutterStreamHandler, AVSpeechSynthesizerDelegate {
  private let recognition = NanoSpeechRecognition()
  private let audioFiles = NanoSpeechAudioFiles()
  private let synthesizer = AVSpeechSynthesizer()
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var backgroundObserver: NSObjectProtocol?
  private var waitingSpeech: [ObjectIdentifier: FlutterResult] = [:]

  /// El sintetizador solo confirma las lecturas al recibir su callback real.
  override init() {
    super.init()
    synthesizer.delegate = self
  }

  /// Publica dictado parcial como texto y deja el resultado final en la llamada.
  func register(with messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(name: "com.nanoai/speech", binaryMessenger: messenger)
    methods.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(FlutterMethodNotImplemented); return }
      self.handle(call: call, result: result)
    }
    methodChannel = methods
    let events = FlutterEventChannel(name: "com.nanoai/speech_partial", binaryMessenger: messenger)
    events.setStreamHandler(self)
    eventChannel = events
    backgroundObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.releaseAudio() }
  }

  /// Resuelve las operaciones pendientes al soltar el motor de Flutter.
  func detach() {
    if let observer = backgroundObserver {
      NotificationCenter.default.removeObserver(observer)
      backgroundObserver = nil
    }
    releaseAudio()
    methodChannel?.setMethodCallHandler(nil)
    eventChannel?.setStreamHandler(nil)
    methodChannel = nil
    eventChannel = nil
    eventSink = nil
  }

  /// Resuelve dictado y lectura si iOS suspende la sesión de audio de Nano.
  private func releaseAudio() {
    recognition.cancel()
    stopSpeaking()
    audioFiles.detach()
  }

  /// Mantiene los contratos booleanos, textuales y de cancelación de NanoRuntimeApi.
  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    let language = arguments?["language"] as? String ?? "es-ES"
    switch call.method {
    case "isAvailable":
      result(recognition.isAvailable(language: language))
    case "startListening":
      stopSpeaking()
      audioFiles.detach()
      recognition.start(language: language, partial: { [weak self] text in
        self?.eventSink?(text)
      }, result: result)
    case "finishListening":
      recognition.finish()
      result(nil)
    case "transcribeAudioFile":
      let path = arguments?["path"] as? String ?? ""
      recognition.transcribeFile(path: path, language: language, result: result)
    case "stop", "cancel":
      if call.method == "stop" { stopSpeaking() }
      recognition.cancel()
      result(nil)
    case "speak", "speakAndWait":
      speak(arguments?["text"] as? String ?? "", wait: call.method == "speakAndWait", result: result)
    case "stopSpeaking":
      stopSpeaking()
      result(nil)
    case "isSpeaking":
      result(synthesizer.isSpeaking)
    case "startRecordingAudio":
      recognition.cancel()
      stopSpeaking()
      audioFiles.startRecording(result: result)
    default:
      if !audioFiles.handle(call: call, result: result) { result(FlutterMethodNotImplemented) }
    }
  }

  /// La llamada normal confirma que se encoló; la variante de lectura espera el final.
  private func speak(_ text: String, wait: Bool, result: @escaping FlutterResult) {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      result(false)
      return
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: "es-ES")
    if wait { waitingSpeech[ObjectIdentifier(utterance)] = result }
    synthesizer.speak(utterance)
    if !wait { result(true) }
  }

  /// Cancela tanto la locución activa como las llamadas que esperaban en cola.
  private func stopSpeaking() {
    let pending = waitingSpeech
    waitingSpeech.removeAll()
    synthesizer.stopSpeaking(at: .immediate)
    for completion in pending.values { completion(false) }
  }

  /// Confirma únicamente la lectura que terminó, aunque haya otras en cola.
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    resolveSpeech(utterance, completed: true)
  }

  /// Una interrupción o cancelación jamás se presenta como lectura completa.
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    resolveSpeech(utterance, completed: false)
  }

  /// Serializa la resolución con las llamadas recibidas por Flutter.
  private func resolveSpeech(_ utterance: AVSpeechUtterance, completed: Bool) {
    DispatchQueue.main.async { [weak self] in
      let identifier = ObjectIdentifier(utterance)
      self?.waitingSpeech.removeValue(forKey: identifier)?(completed)
    }
  }

  /// Conecta el único sink que consume el dictado en curso.
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  /// Desconecta la vista sin cancelar una llamada de dictado de otro consumidor.
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }
}
