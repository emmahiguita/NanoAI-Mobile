import Flutter
import Foundation
import NaturalLanguage

/// Coprocesador lingüístico nativo en iOS usando Apple NaturalLanguage: com.nanoai/language_assist.
internal final class NanoLanguageHandler: NanoChannelHandler {
  private var channel: FlutterMethodChannel?

  func register(with messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "com.nanoai/language_assist", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "capabilities":
      result([
        "normalize": true,
        "detectLanguage": true,
        "spellCheck": false,
        "suggestActions": false,
        "conversationActions": false,
        "thermalStatus": true
      ])
    case "normalize":
      let raw = args["text"] as? String ?? ""
      let normalized = raw.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
      result([
        "normalized": normalized,
        "wordCount": countUnits(normalized, unit: .word),
        "sentenceCount": countUnits(normalized, unit: .sentence)
      ])
    case "detectLanguage":
      let text = args["text"] as? String ?? ""
      let recognizer = NLLanguageRecognizer()
      recognizer.processString(text)
      let hypotheses = recognizer.languageHypotheses(withMaximum: 1)
      if let best = hypotheses.first {
        result(["language": best.key.rawValue, "confidence": best.value])
      } else {
        result(["language": "", "confidence": 0.0])
      }
    case "thermalStatus":
      let code: Int
      switch ProcessInfo.processInfo.thermalState {
      case .nominal: code = 0
      case .fair: code = 1
      case .serious: code = 3
      case .critical: code = 4
      @unknown default: code = -1
      }
      result(code)
    case "spellCheck", "suggestActions", "conversationActions":
      result([])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func countUnits(_ text: String, unit: NLTokenUnit) -> Int {
    guard !text.isEmpty else { return 0 }
    let tokenizer = NLTokenizer(unit: unit)
    tokenizer.string = text
    var count = 0
    tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { _, _ in
      count += 1
      return true
    }
    return count
  }
}
