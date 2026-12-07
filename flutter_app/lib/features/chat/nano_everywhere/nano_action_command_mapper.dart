import '../../automation/engine/planning/whatsapp_automation_input.dart';
import 'nano_action_intent_resolver.dart';

/// Traductor puro de [NanoActionIntent] a comandos `@` del dispatcher.
///
/// QUÉ HACE: convierte una intención resuelta y su texto limpio en el comando
/// `@...` exacto que ejecuta `AgentToolDispatcher`.
/// CÓMO FUNCIONA: aplica el mapeo determinista de navegación global, ciclo de
/// vida de apps (`@abrir`, `@cerrar`), gestos (`@tap`, `@escribir`, `@scroll`) y
/// mensajería contextual (`@whatsapp`, `@telegram`, `@messenger`).
/// POR QUÉ EXISTE: mantiene `nano_action_port_adapter.dart` enfocado en ciclo de
/// vida y cancelación (< 200 líneas) cumpliendo SRP.
abstract final class NanoActionCommandMapper {
  /// Intenciones que se despachan directo al router `@` sin planificador LLM.
  static const Set<NanoActionIntent> directIntents = {
    NanoActionIntent.directCommand,
    NanoActionIntent.navBack,
    NanoActionIntent.navHome,
    NanoActionIntent.navRecents,
    NanoActionIntent.navNotifications,
    NanoActionIntent.navQuickSettings,
    NanoActionIntent.readScreen,
    NanoActionIntent.telegram,
    NanoActionIntent.messenger,
    NanoActionIntent.tapElement,
    NanoActionIntent.typeText,
    NanoActionIntent.swipe,
    NanoActionIntent.openApp,
    NanoActionIntent.closeApp,
  };

  /// Devuelve el comando `@` listo para ejecutar, o `null` si requiere aclaración.
  static String? toCommand(NanoActionIntent intent, String clean) =>
      switch (intent) {
        NanoActionIntent.directCommand => clean,
        NanoActionIntent.navBack => '@back',
        NanoActionIntent.navHome => '@home',
        NanoActionIntent.navRecents => '@recents',
        NanoActionIntent.navNotifications => '@sombra',
        NanoActionIntent.navQuickSettings => '@ajustes_rapidos',
        NanoActionIntent.readScreen => '@leer_pantalla',
        NanoActionIntent.whatsApp => WhatsAppAutomationInput.command(clean),
        NanoActionIntent.telegram => _messagingCommand(
          clean,
          'telegram',
          r'envía|envia|enviar|manda|telegram|tg',
        ),
        NanoActionIntent.messenger => _messagingCommand(
          clean,
          'messenger',
          r'envía|envia|enviar|manda|messenger|facebook|fb',
        ),
        NanoActionIntent.tapElement => '@tap text="${_argument(clean)}"',
        NanoActionIntent.typeText =>
          '@escribir ${_argument(clean)} | editable=true',
        NanoActionIntent.swipe =>
          '@scroll ${NanoActionIntentResolver.extractSwipeDirection(clean)}',
        NanoActionIntent.openApp =>
          '@abrir ${NanoActionIntentResolver.extractAppTarget(clean)}',
        NanoActionIntent.closeApp =>
          '@cerrar ${NanoActionIntentResolver.extractAppTarget(clean)}',
        // V32: correo, SMS y calendario no tienen comando `@`; se resuelven por el
        // orquestador en la ruta por turnos (`voice_utterance_device_parser`).
        NanoActionIntent.sendEmail => null,
        NanoActionIntent.sendSms => null,
        NanoActionIntent.addCalendarEvent => null,
        NanoActionIntent.unknown => null,
      };

  /// Separa solo el verbo inicial; mantiene espacios internos del argumento.
  static String _argument(String text) =>
      text.replaceFirst(RegExp(r'^\S+\s+'), '');

  /// Conserva las rutas existentes de Telegram y Messenger, sin otro ejecutor.
  static String _messagingCommand(String text, String command, String verbs) {
    final match = RegExp(
      '(?:$verbs)\\s+(?:a\\s+)?([a-zA-Z0-9_áéíóúÁÉÍÓÚñÑ\\s@]+?)(?:\\s+(?:que|diciendo|:)\\s+(.+))?\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (match != null) {
      final contact = match.group(1)?.trim() ?? '';
      final message = match.group(2)?.trim() ?? '';
      if (contact.isNotEmpty && message.isNotEmpty) {
        return '@$command $contact $message';
      }
    }
    return '@$command $text';
  }
}
