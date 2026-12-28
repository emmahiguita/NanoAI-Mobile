/// Parser de órdenes de voz naturales, compuestas y navegación universal.
///
/// QUÉ HACE: divide una transcripción hablada en pasos secuenciales (ej.
/// `"escribe hola y dale enviar"` o `"abre whatsapp, entra al chat de juan y escríbele hola"`)
/// y extrae operaciones tipadas para [VoiceActionOrchestrator] o interacción UI directa.
/// CÓMO FUNCIONA: normaliza conectores (`","`, `" y luego "`, `" y "`), evalúa envío
/// de borrador activo (`VoiceUiInputKeywords.isSendActiveDraftCommand`) antes de
/// dictado de mensajes y propaga la app destino entre segmentos.
/// POR QUÉ EXISTE: mantiene `chat_voice_action_interceptor.dart` < 140 líneas (SRP).
library;

import '../../automation/engine/voice/orchestration/nano_voice_route_catalog.dart';
import '../../automation/engine/voice/orchestration/voice_action_models.dart';
import '../../automation/engine/voice/orchestration/voice_ui_input_keywords.dart';
import 'nano_youtube_command_matcher.dart';
import 'voice_utterance_device_parser.dart';

/// Paso parseado de una orden hablada (orquestado o gesto UI directo).
sealed class ParsedVoiceStep {
  const ParsedVoiceStep();
}

final class OrchestratedVoiceStep extends ParsedVoiceStep {
  const OrchestratedVoiceStep(this.operation);
  final VoiceActionOperation operation;
}

final class UiInteractionVoiceStep extends ParsedVoiceStep {
  const UiInteractionVoiceStep({required this.tool, required this.value});
  final String tool; // 'tap' | 'type' | 'send_active' | 'swipe'
  final String value;
}

abstract final class VoiceUtteranceParser {
  /// QUÉ HACE: separa órdenes encadenadas y propaga el canal (`whatsapp`/`telegram`) entre pasos.
  static List<ParsedVoiceStep> parse(String rawTranscript) {
    // Extrae el canal global antes de dividir segmentos para que
    // "en Telegram entra al chat de Camila Ruiz" no se rompa en dos trozos.
    final globalLead = VoiceUtteranceDeviceParser.extractLeadingChannel(rawTranscript);
    final segments = _splitSegments(globalLead.rest);
    final steps = <ParsedVoiceStep>[];
    String? inferredApp = globalLead.app;

    for (final rawSeg in segments) {
      final lead = VoiceUtteranceDeviceParser.extractLeadingChannel(rawSeg);
      if (lead.app != null) inferredApp = lead.app;
      final step = _parseSingle(lead.rest, inferredApp: inferredApp);
      if (step == null) continue;
      if (step is OrchestratedVoiceStep &&
          step.operation.kind == VoiceActionKind.openApp &&
          step.operation.targetApp != null) {
        final lowerApp = step.operation.targetApp!.toLowerCase();
        if (lowerApp.contains('whatsapp')) inferredApp = 'whatsapp';
        if (lowerApp.contains('telegram') || lowerApp.contains('telegran')) {
          inferredApp = 'telegram';
        }
      }
      steps.add(step);
    }
    return _coalesceMessagingSteps(steps);
  }

  /// Une `openChat(juan)` + `composeMessage(hola)` en una sola operación.
  static List<ParsedVoiceStep> _coalesceMessagingSteps(List<ParsedVoiceStep> raw) {
    final out = <ParsedVoiceStep>[];
    for (final step in raw) {
      if (out.isNotEmpty &&
          out.last is OrchestratedVoiceStep &&
          step is OrchestratedVoiceStep) {
        final prev = (out.last as OrchestratedVoiceStep).operation;
        final curr = step.operation;
        if (prev.kind == VoiceActionKind.openChat &&
            curr.kind == VoiceActionKind.composeMessage &&
            (curr.recipient == null || curr.recipient!.isEmpty) &&
            (curr.message?.isNotEmpty == true)) {
          out[out.length - 1] = OrchestratedVoiceStep(
            VoiceActionOperation(
              kind: VoiceActionKind.composeMessage,
              targetApp: curr.targetApp ?? prev.targetApp,
              recipient: prev.recipient,
              message: curr.message,
            ),
          );
          continue;
        }
      }
      out.add(step);
    }
    return out;
  }

  static List<String> _splitSegments(String raw) {
    const verbs =
        r'(?:abre|abrir|abra|entra|entrar|entre|ve\s+a|vaya\s+a|cambia|cierra|cerrar|'
        r'escr[ií]be(?:le)?|escribir|m[aá]nda(?:le)?|mandar|env[ií]a(?:le)?|enviar|dile|'
        r'dale|oprime|oprimir|presiona|aprieta|toca|tocar|pulsa|selecciona|'
        r'baja|sube|desliza|vuelve|regresa|pausa|reproduce|pon|busca|busque)';
    final normalized = raw
        .trim()
        .replaceAll(RegExp(r'\s*,\s*'), '|')
        // Separa por conectores explícitos ("y", "luego", "después") antes de un verbo.
        .replaceAll(
          RegExp(r'\s+(?:y\s+luego|despu[eé]s|luego|y)\s+(?=' + verbs + r'\b)', caseSensitive: false),
          '|',
        )
        // Separa también verbos encadenados sin coma (ej. "entra al whatsapp entra al chat de...").
        .replaceAll(
          RegExp(r'(?<=\S)\s+(?=(?:entra\s+(?:a|al)|abre\s+|escr[ií]bele\s+|escribe\s+que\s+|dile\s+|m[aá]ndale\s+|env[ií]ale\s+|dale\s+enviar)\b)', caseSensitive: false),
          '|',
        );
    return normalized.split('|').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  static ParsedVoiceStep? _parseSingle(String clean, {String? inferredApp}) {
    final lower = clean.toLowerCase().replaceAll(RegExp(r'[.!?¡¿]+$'), '').trim();
    if (lower.isEmpty) return null;

    final ytOp = NanoYouTubeCommandMatcher.tryMatch(clean);
    if (ytOp != null) {
      return OrchestratedVoiceStep(ytOp);
    }

    if (RegExp(r'^(?:abre|abrir|entra\s+a|ve\s+a|ir\s+a|muestra|mostrar)\s+').hasMatch(lower) &&
        NanoVoiceRouteCatalog.resolve(lower) != null) {
      return OrchestratedVoiceStep(VoiceActionOperation(kind: VoiceActionKind.openNanoSection, query: clean));
    }

    final contactStep = VoiceUtteranceDeviceParser.parseOpenContact(lower, inferredApp);
    if (contactStep != null) return contactStep;

    // Prioridad máxima antes de dictado/tap: "dale enviar", "oprime enviar", "envía el mensaje".
    if (VoiceUiInputKeywords.isSendActiveDraftCommand(lower)) {
      return const UiInteractionVoiceStep(tool: 'send_active', value: '');
    }
    if (RegExp(r'^(?:borra|borrar|limpia|limpiar)(?:\s+(?:el\s+texto|lo\s+escrito|el\s+campo|todo))?$')
        .hasMatch(lower)) {
      return const UiInteractionVoiceStep(tool: 'clear_text', value: '');
    }
    if (RegExp(r'^(?:atr[aá]s|volver\s+atr[aá]s|dale\s+atr[aá]s|retrocede|retroceder)$')
        .hasMatch(lower)) {
      return const UiInteractionVoiceStep(tool: 'back', value: '');
    }

    // "escríbele hola" / "escribe que ya voy" / "mándale hola" / "dile que ya voy"
    // Si incluye destinatario explícito ("mándale un mensaje a Juan diciendo hola",
    // "envíale hola a María por WhatsApp", "dile a Pedro que..."), NO lo secuestramos:
    // lo dejamos pasar a ChatMessagingTurnRouter (WhatsAppIntentParser / MessageIntentParser).
    final msgPronounMatch = RegExp(
      r'^(?:escr[ií]be(?:le)?|m[aá]nda(?:le)?|env[ií]a(?:le)?|dile)\s+(?:que\s+)?(.+)$',
      caseSensitive: false,
    ).firstMatch(lower);
    final isBareWrite = lower.startsWith('escribe ') && !lower.startsWith('escribe que ');
    final msgBody = msgPronounMatch?.group(1)?.trim() ?? '';
    final hasExplicitRecipient = RegExp(
      r'^(?:a|para)\s+\S+'
      r'|^(?:un\s+)?(?:mensaje|audio|nota|correo|email|sms|texto|foto|archivo)\s+(?:a|para)\s+\S+'
      r'|\s+(?:diciendo|que\s+diga)\s+'
      r'|\s+(?:por|en)\s+(?:whatsapp|wpp|telegram|telegran|messenger|facebook|instagram|ig)\b',
      caseSensitive: false,
    ).hasMatch(msgBody);
    if (msgPronounMatch != null &&
        !lower.startsWith('escribe en ') &&
        !isBareWrite &&
        !hasExplicitRecipient) {
      return OrchestratedVoiceStep(
        VoiceActionOperation(
          kind: VoiceActionKind.composeMessage,
          message: msgBody,
          targetApp: inferredApp,
        ),
      );
    }

    // "toca X" / "oprime X" / "pulsa X" / "dale a X"
    final tapMatch = RegExp(
      r'^(?:toca|tocar|pulsa|pulsar|presiona|presionar|oprime|oprimir|aprieta|apretar|pica|picar|'
      r'dale\s+(?:a|al|en)|click|clic|haz\s+clic(?:k)?(?:\s+en)?|selecciona|seleccionar)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (tapMatch != null) {
      return UiInteractionVoiceStep(tool: 'tap', value: tapMatch.group(1)!.trim());
    }

    final typeMatch = RegExp(
      r'^(?:escribe|escribir|teclea|teclear)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (typeMatch != null) {
      return UiInteractionVoiceStep(tool: 'type', value: typeMatch.group(1)!.trim());
    }

    return VoiceUtteranceDeviceParser.parse(clean);
  }
}
