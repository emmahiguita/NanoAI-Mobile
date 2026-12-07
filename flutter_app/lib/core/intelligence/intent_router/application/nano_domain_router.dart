import '../domain/nano_intent_domain.dart';

/// Clasificador determinista de dominios funcionales (Fase 1 y Fase 5).
///
/// Evalúa el prompt del usuario en microsegundos para restringir el catálogo
/// de herramientas a suministrar a Needle 3, evitando saturar la ventana de contexto.
class NanoDomainRouter {
  const NanoDomainRouter._();

  static NanoIntentDomain routeDomain(String prompt) {
    final lower = prompt.toLowerCase().trim();

    // 1. Mensajería universal (WhatsApp, Telegram, Instagram, Messenger, etc.)
    if (lower.contains('whatsapp') ||
        lower.contains('telegram') ||
        lower.contains('instagram') ||
        lower.contains('messenger') ||
        lower.contains('facebook') ||
        RegExp(r'\b(wpp|wsp|tg|ig|fb)\b').hasMatch(lower) ||
        lower.contains('mensaje') ||
        lower.contains('chat') ||
        lower.contains('escríbele') ||
        lower.contains('escribe a') ||
        lower.contains('escribele')) {
      return NanoIntentDomain.messaging;
    }

    // 2. Navegador web (radar/clima se atienden en el visor nativo del chat, no en /browser)
    if (lower.startsWith('http') ||
        lower.contains('.com') ||
        lower.contains('.org') ||
        lower.contains('navega') ||
        lower.contains('browser') ||
        lower.contains('página')) {
      return NanoIntentDomain.browser;
    }

    // 3. Terminal / Shell
    if (lower.startsWith('@linux') ||
        lower.startsWith('ls ') ||
        lower.startsWith('cd ') ||
        lower.contains('terminal') ||
        lower.contains('bash') ||
        lower.contains('shell') ||
        lower.contains('busybox')) {
      return NanoIntentDomain.terminal;
    }

    // 4. Control de interfaz Android
    if (lower.contains('pantalla') ||
        lower.contains('toca ') ||
        lower.contains('click') ||
        lower.contains('abre la app') ||
        lower.contains('abrir ') ||
        lower.contains('desliza') ||
        lower.contains('ajustes')) {
      return NanoIntentDomain.android;
    }

    // 5. Estado y diagnóstico de sistema
    if (lower.contains('batería') ||
        lower.contains('alarma') ||
        lower.contains('temperatura') ||
        lower.contains('estado del dispositivo')) {
      return NanoIntentDomain.system;
    }

    // Por defecto pasa a conversación o razonamiento general
    return NanoIntentDomain.generalLlm;
  }
}
