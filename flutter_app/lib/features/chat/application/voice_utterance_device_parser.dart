/// Resolución de intenciones de dispositivo, canales y contactos para `VoiceUtteranceParser`.
///
/// QUÉ HACE: extrae canales iniciales (`"en telegram ..."`), órdenes de entrar o
/// buscar chats (`"entra al chat de X en telegram"`, `"cambia al chat de X"`) y
/// acciones globales Android (abrir/cerrar apps, atrás, inicio, lectura, scroll).
/// CÓMO FUNCIONA: normaliza variantes habladas (`telegram`/`telegran`/`whatsapp`/`wpp`)
/// y delega intenciones del sistema en `NanoActionIntentResolver`.
/// POR QUÉ EXISTE: mantiene `voice_utterance_parser.dart` por debajo de 200 líneas (SRP).
library;

import '../../automation/engine/voice/orchestration/voice_action_models.dart';
import '../nano_everywhere/nano_action_intent_resolver.dart';
import 'voice_utterance_parser.dart';

abstract final class VoiceUtteranceDeviceParser {
  /// QUÉ HACE: separa un prefijo de canal (`"en telegram ..."`) del resto de la orden.
  /// POR QUÉ: permite decir `"en telegram entra al chat de juan y escríbele hola"`.
  static ({String? app, String rest}) extractLeadingChannel(String raw) {
    final m = RegExp(
      r'^(?:dentro\s+de|en|por)\s+(whatsapp|wpp|telegram|telegran)\s*,?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (m == null) return (app: null, rest: raw);
    final ch = m.group(1)!.toLowerCase();
    final app = ch.startsWith('tele') ? 'telegram' : 'whatsapp';
    return (app: app, rest: m.group(2)!.trim());
  }

  /// QUÉ HACE: interpreta `"abre/entra/cambia al chat de X"` o `"busca a X [en telegram/whatsapp]"`.
  static ParsedVoiceStep? parseOpenContact(String lower, String? inferredApp) {
    final openContactMatch = RegExp(
      r'^(?:abre|abrir|abra|entra|entrar|entre|ve|vaya|ir|cambia|cambiar|cambie|pasa|pasar|pase|selecciona|seleccionar|busca|buscar|busque|busques)\s+'
      r'(?:(?:a|al)\s+)?(?:(?:el\s+)?(?:contacto|chat|conversaci[oó]n)\s+(?:de\s+|con\s+)?|(?:a\s+|al\s+)?)?(.+)$',
      caseSensitive: false,
    ).firstMatch(lower);
    if (openContactMatch == null) return null;
    final hasChatKeyword = RegExp(r'\b(?:contacto|chat|conversaci[oó]n|busca|buscar|busque|busques)\b')
        .hasMatch(lower);
    if (!hasChatKeyword) return null;
    var target = openContactMatch.group(1)?.trim() ?? '';
    var app = inferredApp;
    final channelTail = RegExp(
      r'\s+(?:dentro\s+de|en|por)\s+(whatsapp|wpp|telegram|telegran).*$',
      caseSensitive: false,
    ).firstMatch(target);
    if (channelTail != null) {
      app = channelTail.group(1)!.toLowerCase().startsWith('tele') ? 'telegram' : 'whatsapp';
      target = target.substring(0, channelTail.start).trim();
    }
    if (target.isEmpty || RegExp(r'^(?:el\s+)?chat$').hasMatch(target)) return null;
    return OrchestratedVoiceStep(
      VoiceActionOperation(kind: VoiceActionKind.openChat, recipient: target, targetApp: app),
    );
  }

  /// QUÉ HACE: convierte [clean] en un paso de ciclo de vida de app o gesto global.
  static ParsedVoiceStep? parse(String clean) {
    final intent = NanoActionIntentResolver.resolve(clean);
    return switch (intent) {
      NanoActionIntent.openApp => OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.openApp,
          targetApp: NanoActionIntentResolver.extractAppTarget(clean),
        ),
      ),
      NanoActionIntent.closeApp => OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.closeApp,
          targetApp: NanoActionIntentResolver.extractAppTarget(clean),
        ),
      ),
      NanoActionIntent.navBack => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: 'back'),
      ),
      NanoActionIntent.navHome => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: 'home'),
      ),
      NanoActionIntent.navRecents => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: 'recents'),
      ),
      NanoActionIntent.navNotifications => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: 'notifications'),
      ),
      NanoActionIntent.navQuickSettings => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: 'quick_settings'),
      ),
      NanoActionIntent.readScreen => OrchestratedVoiceStep(
        VoiceActionOperation(kind: VoiceActionKind.screenRead),
      ),
      NanoActionIntent.swipe => UiInteractionVoiceStep(
        tool: 'swipe',
        value: NanoActionIntentResolver.extractSwipeDirection(clean),
      ),
      NanoActionIntent.sendEmail => OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.sendEmail,
          recipient: NanoActionIntentResolver.extractEmailTarget(clean),
        ),
      ),
      NanoActionIntent.sendSms => OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.sendSms,
          recipient: NanoActionIntentResolver.extractPhoneTarget(clean),
        ),
      ),
      NanoActionIntent.addCalendarEvent => OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.addCalendarEvent,
          query: clean,
          message: clean,
        ),
      ),
      _ => null,
    };
  }
}
