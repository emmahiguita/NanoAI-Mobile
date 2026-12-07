import Foundation

#if canImport(AppIntents)
import AppIntents

/// Intención de Siri / Atajos para consultar directamente al asistente NanoAI.
///
/// - QUÉ HACE: Permite enviar un prompt a NanoAI por voz o automatización iOS.
/// - CÓMO: Abre la app y despacha `nanoai://ask?q=...` al puente `NanoDeepLinkBridge`.
/// - POR QUÉ: Cubre el puente entrante de Siri/Atajos sin requerir App Extensions.
@available(iOS 16.0, *)
struct AskNanoIntent: AppIntent {
  static var title: LocalizedStringResource = "Preguntar a NanoAI"
  static var description = IntentDescription("Abre NanoAI y envía una consulta o instrucción al asistente.")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "Consulta")
  var prompt: String

  @MainActor
  func perform() async throws -> some IntentResult {
    let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    NanoDeepLinkBridge.shared.dispatch(method: "openAssistant")
    if !trimmed.isEmpty {
      NanoDeepLinkBridge.shared.dispatch(method: "submitPrompt", arguments: trimmed)
    }
    return .result()
  }
}

/// Intención de Siri / Atajos para abrir el navegador integrado de NanoAI.
@available(iOS 16.0, *)
struct OpenNanoBrowserIntent: AppIntent {
  static var title: LocalizedStringResource = "Abrir navegador en NanoAI"
  static var description = IntentDescription("Abre el navegador privado de NanoAI, opcionalmente en una URL.")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "URL (opcional)")
  var url: String?

  @MainActor
  func perform() async throws -> some IntentResult {
    if let raw = url?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
       let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
      NanoDeepLinkBridge.shared.dispatch(method: "navigate", arguments: "/browser?url=\(encoded)")
    } else {
      NanoDeepLinkBridge.shared.dispatch(method: "navigate", arguments: "/browser")
    }
    return .result()
  }
}

/// Intención de Siri / Atajos para abrir la terminal sandbox POSIX de NanoAI.
@available(iOS 16.0, *)
struct OpenNanoTerminalIntent: AppIntent {
  static var title: LocalizedStringResource = "Abrir terminal en NanoAI"
  static var description = IntentDescription("Abre la terminal local de NanoAI y ejecuta un comando opcional.")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "Comando (opcional)")
  var command: String?

  @MainActor
  func perform() async throws -> some IntentResult {
    if let cmd = command?.trimmingCharacters(in: .whitespacesAndNewlines), !cmd.isEmpty,
       let encoded = cmd.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
      NanoDeepLinkBridge.shared.dispatch(method: "navigate", arguments: "/terminal/shell?cmd=\(encoded)")
    } else {
      NanoDeepLinkBridge.shared.dispatch(method: "navigate", arguments: "/terminal/shell")
    }
    return .result()
  }
}

/// Intención de Siri / Atajos para abrir el módulo de mensajería en NanoAI.
@available(iOS 16.0, *)
struct OpenNanoMessagingIntent: AppIntent {
  static var title: LocalizedStringResource = "Abrir mensajería en NanoAI"
  static var description = IntentDescription("Abre el módulo de mensajería y difusión de NanoAI.")
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    NanoDeepLinkBridge.shared.dispatch(method: "navigate", arguments: "/automation/messages")
    return .result()
  }
}

/// Registra los atajos de voz sugeridos en Siri y la app Atajos de Apple.
@available(iOS 16.0, *)
struct NanoAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: AskNanoIntent(),
      phrases: [
        "Pregunta a \(.applicationName)",
        "Consulta a \(.applicationName)",
      ],
      shortTitle: "Preguntar a NanoAI",
      systemImageName: "sparkles"
    )
    AppShortcut(
      intent: OpenNanoBrowserIntent(),
      phrases: [
        "Abre el navegador en \(.applicationName)",
      ],
      shortTitle: "Navegador NanoAI",
      systemImageName: "safari"
    )
    AppShortcut(
      intent: OpenNanoTerminalIntent(),
      phrases: [
        "Abre la terminal en \(.applicationName)",
      ],
      shortTitle: "Terminal NanoAI",
      systemImageName: "terminal"
    )
    AppShortcut(
      intent: OpenNanoMessagingIntent(),
      phrases: [
        "Abre mensajería en \(.applicationName)",
      ],
      shortTitle: "Mensajería NanoAI",
      systemImageName: "message"
    )
  }
}
#endif
