import AVFoundation
import Flutter

/// Utilidades iOS de conversión PCM 16kHz y cálculo de RMS normalizado.
internal enum NanoLiveAudioSupport {
  static func convertToPcm16k(
    _ buffer: AVAudioPCMBuffer,
    converter: AVAudioConverter,
    targetFormat: AVAudioFormat
  ) -> (Data, Double)? {
    let ratio = targetFormat.sampleRate / buffer.format.sampleRate
    let outFrames = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16
    guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outFrames) else {
      return nil
    }
    var consumed = false
    var err: NSError?
    converter.convert(to: converted, error: &err) { _, outStatus in
      if consumed {
        outStatus.pointee = .noDataNow
        return nil
      }
      consumed = true
      outStatus.pointee = .haveData
      return buffer
    }
    guard err == nil, converted.frameLength > 0, let channelData = converted.int16ChannelData else {
      return nil
    }
    let count = Int(converted.frameLength)
    let data = Data(bytes: channelData[0], count: count * 2)
    return (data, normalizedRms(samples: channelData[0], count: count))
  }

  static func normalizedRms(samples: UnsafeMutablePointer<Int16>, count: Int) -> Double {
    guard count > 0 else { return 0 }
    var sum = 0.0
    for i in 0..<count {
      let norm = Double(samples[i]) / 32768.0
      sum += norm * norm
    }
    return min(1.0, max(0.0, sqrt(sum / Double(count)) * 3.2))
  }
}
