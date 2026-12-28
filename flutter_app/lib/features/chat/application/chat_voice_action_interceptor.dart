/// Interceptor de acciones por voz para Inicio y Chat (Clean Architecture).
///
/// QUÉ HACE: evalúa transcripciones de voz antes de enviarlas al LLM o al
/// planificador lento, ejecutando órdenes simples y encadenadas mediante
/// [VoiceUtteranceParser] y [VoiceActionOrchestrator.shared].
/// CÓMO FUNCIONA: resuelve confirmaciones pendientes, descompone pasos
/// secuenciales (apps, contactos, dictado, taps, escritura, scroll, YouTube) y
/// verifica Accesibilidad antes de interactuar con elementos en pantalla.
/// POR QUÉ EXISTE: hace fluida la navegación universal por voz (< 115 líneas, SRP).
library;

import '../../../core/services/voice/voice_agent_ui_tools.dart';
import '../../../core/services/voice/voice_ui_action_approval_gate.dart';
import '../../automation/engine/voice/orchestration/voice_action_models.dart';
import '../../automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import '../../automation/engine/voice/orchestration/voice_transcript_asr_aliases.dart';
import '../../automation/engine/voice/orchestration/voice_ui_screen_helper.dart';
import '../../automation/engine/voice/orchestration/voice_whatsapp_ui_fallback.dart';
import '../nano_everywhere/nano_voice_command_classifier.dart';
import 'voice_utterance_parser.dart';

abstract final class ChatVoiceActionInterceptor {
  /// Ejecuta órdenes directas o encadenadas; devuelve `null` si es charla normal.
  static Future<String?> tryHandle(
    String transcript, {
    void Function(String status)? onStatus,
  }) async {
    // Normaliza errores fonéticos ("abre telegran", "abr whatspp", "abre guasap")
    // antes de clasificar y parsear para que funcione igual por voz o texto.
    final clean = VoiceTranscriptAsrAliases.normalize(transcript);
    if (clean.isEmpty) return null;
    final orchestrator = VoiceActionOrchestrator.shared;

    final pending = await orchestrator.tryResolvePending(clean);
    if (pending != null) return pending.message;

    // V12: una frase negativa cancela la acción UI pendiente; afirmativa la ejecuta.
    if (VoiceUiActionApprovalGate.consumeCancellation(clean)) {
      return 'Acción cancelada.';
    }
    final approved = VoiceUiActionApprovalGate.consumeApproval(clean);
    if (approved != null) {
      final res = await VoiceUiActionApprovalGate.executeApproved(
        approved.$1,
        approved.$2,
      );
      if (res?['code'] == 'SCREEN_CHANGED_TOCTOU') {
        return 'La pantalla cambió antes de confirmar; cancelé la acción por seguridad.';
      }
      return res?['ok'] == true
          ? 'Listo, acción ejecutada.'
          : 'No pude ejecutar la acción.';
    }

    if (!NanoVoiceCommandClassifier.isActionCommand(clean)) return null;

    final steps = VoiceUtteranceParser.parse(clean);
    if (steps.isEmpty) return null;
    onStatus?.call('Ejecutando orden…');

    final messages = <String>[];
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 550));
      switch (step) {
        case OrchestratedVoiceStep(:final operation):
          final res = await orchestrator.execute(operation);
          messages.add(res.message);
          if (res.state == VoiceActionState.failed ||
              res.state == VoiceActionState.dispatchedUnverified ||
              res.state == VoiceActionState.waitingConfirmation) {
            return messages.join(' ');
          }
        case UiInteractionVoiceStep(:final tool, :final value):
          final uiMsg = await _runUiStep(tool, value);
          messages.add(uiMsg);
      }
    }
    return messages.isEmpty ? null : messages.join(' ');
  }

  static Future<String> _runUiStep(String tool, String value) async {
    if (!await VoiceUiScreenHelper.isAccessibilityConnected()) {
      return 'Accesibilidad de Nano desconectada para tocar o escribir en pantalla.';
    }
    switch (tool) {
      case 'tap':
        final ok = await VoiceUiScreenHelper.tapByLabel(value);
        return ok ? 'Toqué "$value".' : 'No encontré "$value" en pantalla.';
      case 'type':
        final ok = await VoiceWhatsAppUiFallback.typeInActiveField(value);
        return ok ? 'Escribí "$value".' : 'No pude escribir en el campo activo.';
      case 'clear_text':
        final res = await VoiceAgentUiTools.tryExecute('clear_text', const {});
        return res?['ok'] == true ? 'Borré el texto.' : 'No pude borrar el campo activo.';
      case 'back':
        final res = await VoiceAgentUiTools.tryExecute('press_back', const {});
        return res?['ok'] == true ? 'Retrocedí.' : 'No pude retroceder.';
      case 'send_active':
        final ok = await VoiceWhatsAppUiFallback.sendInActiveChat();
        return ok ? 'Mensaje enviado.' : 'No encontré el botón de enviar en pantalla.';
      case 'swipe':
        final res = await VoiceAgentUiTools.tryExecute('swipe_screen', {'direction': value});
        return res?['ok'] == true ? 'Deslicé la pantalla.' : 'No pude deslizar.';
      default:
        return 'Acción no soportada.';
    }
  }
}
