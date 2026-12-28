import AVFoundation
import Flutter
import UIKit

/// Handler iOS full-duplex para `com.nanoai/live_audio` y `com.nanoai/live_audio_mic`.
///
/// QUÉ HACE: captura PCM 16kHz con AEC hardware y reproduce PCM 24kHz en streaming.
/// CÓMO FUNCIONA: usa AVAudioSession(.voiceChat) + AVAudioEngine + AVAudioPlayerNode.
/// POR QUÉ: mantiene paridad bidireccional y flushOutput() <20ms en iOS y Android.
internal final class NanoLiveAudioHandler: NSObject, NanoChannelHandler, FlutterStreamHandler {
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var micSink: FlutterEventSink?

  private var engine: AVAudioEngine?
  private var playerNode: AVAudioPlayerNode?
  private var playbackFormat: AVAudioFormat?
  private var isRunning = false
  private let writeQueue = DispatchQueue(label: "dev.nanoai.live_audio.write")
  private let sessionQueue = DispatchQueue(label: "dev.nanoai.live_audio.session")

  func register(with messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(name: "com.nanoai/live_audio", binaryMessenger: messenger)
    methods.setMethodCallHandler { [weak self] call, result in
      self?.handle(call: call, result: result)
    }
    methodChannel = methods

    let events = FlutterEventChannel(name: "com.nanoai/live_audio_mic", binaryMessenger: messenger)
    events.setStreamHandler(self)
    eventChannel = events
  }

  func detach() {
    stopDuplex()
    methodChannel?.setMethodCallHandler(nil)
    eventChannel?.setStreamHandler(nil)
    methodChannel = nil
    eventChannel = nil
    micSink = nil
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    micSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    micSink = nil
    return nil
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "startDuplex":
      let args = call.arguments as? [String: Any]
      let captureMic = (args?["captureMic"] as? Bool) ?? true
      if captureMic {
        startDuplexWithPermission(result: result)
      } else {
        sessionQueue.async { [weak self] in
          let ok = self?.startDuplex(captureMic: false) ?? false
          DispatchQueue.main.async { result(ok) }
        }
      }
    case "writePcm":
      let args = call.arguments as? [String: Any]
      let typed = args?["pcm"] as? FlutterStandardTypedData
      result(writePcm(typed?.data))
    case "flushOutput":
      flushOutput()
      result(true)
    case "stopDuplex":
      stopDuplexAsync { result(true) }
    case "isRunning":
      result(isRunning)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startDuplexWithPermission(result: @escaping FlutterResult) {
    AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
      guard let self = self else { DispatchQueue.main.async { result(false) }; return }
      if !granted {
        DispatchQueue.main.async {
          result(FlutterError(code: "mic_permission_denied", message: "Permiso de micrófono denegado", details: nil))
        }
        return
      }
      self.sessionQueue.async { [weak self] in
        let ok = self?.startDuplex(captureMic: true) ?? false
        DispatchQueue.main.async { result(ok) }
      }
    }
  }

  private func startDuplex(captureMic: Bool) -> Bool {
    if isRunning { return true }
    let session = AVAudioSession.sharedInstance()
    do {
      if captureMic {
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setPreferredSampleRate(16000)
      } else {
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      }
      try session.setActive(true)
    } catch {
      return false
    }

    let audioEngine = AVAudioEngine()
    let player = AVAudioPlayerNode()
    guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24000, channels: 1, interleaved: true),
          let targetMic = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true) else {
      return false
    }

    audioEngine.attach(player)
    audioEngine.connect(player, to: audioEngine.mainMixerNode, format: outFormat)

    if captureMic {
      let inputNode = audioEngine.inputNode
      let hwFormat = inputNode.outputFormat(forBus: 0)
      guard let converter = AVAudioConverter(from: hwFormat, to: targetMic) else { return false }

      inputNode.installTap(onBus: 0, bufferSize: 1024, format: hwFormat) { [weak self] buffer, _ in
        guard let self = self, self.isRunning,
              let (data, rms) = NanoLiveAudioSupport.convertToPcm16k(
                buffer,
                converter: converter,
                targetFormat: targetMic
              ) else { return }
        DispatchQueue.main.async { [weak self] in
          guard let self = self, self.isRunning else { return }
          self.micSink?([
            "pcm": FlutterStandardTypedData(bytes: data),
            "rms": rms,
          ])
        }
      }
    }

    do {
      try audioEngine.start()
      player.play()
      engine = audioEngine
      playerNode = player
      playbackFormat = outFormat
      isRunning = true
      return true
    } catch {
      audioEngine.inputNode.removeTap(onBus: 0)
      return false
    }
  }

  private func writePcm(_ data: Data?) -> Bool {
    guard isRunning, let data = data, !data.isEmpty,
          let player = playerNode, let format = playbackFormat else { return false }
    let frameCount = UInt32(data.count / 2)
    guard frameCount > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return false }
    buffer.frameLength = frameCount
    data.withUnsafeBytes { raw in
      if let dst = buffer.int16ChannelData?[0], let src = raw.baseAddress {
        memcpy(dst, src, Int(frameCount) * 2)
      }
    }
    writeQueue.async {
      if !player.isPlaying { player.play() }
      player.scheduleBuffer(buffer)
    }
    return true
  }

  private func flushOutput() {
    writeQueue.async { [weak self] in
      guard let player = self?.playerNode else { return }
      player.stop()
      if self?.isRunning == true { player.play() }
    }
  }

  private func stopDuplexAsync(_ done: (() -> Void)? = nil) {
    sessionQueue.async { [weak self] in
      self?.stopDuplex()
      if let done = done { DispatchQueue.main.async { done() } }
    }
  }

  private func stopDuplex() {
    if !isRunning { return }
    isRunning = false
    engine?.inputNode.removeTap(onBus: 0)
    playerNode?.stop()
    engine?.stop()
    engine = nil
    playerNode = nil
    playbackFormat = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
