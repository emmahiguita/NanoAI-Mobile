import '../../../features/automation/engine/voice/orchestration/voice_action_models.dart';
import '../../../features/automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import 'voice_action_ledger.dart';
import 'voice_agent_orchestrated_declarations.dart';
import 'voice_agent_system_tools.dart';
import 'voice_agent_ui_tools.dart';
import 'voice_ui_action_approval_gate.dart';

part 'voice_agent_tools_declarations.part.dart';

/// Declaraciones de herramientas y ejecutor orquestado para el agente de voz.
///
/// QUÉ HACE: expone el catálogo de herramientas de Gemini Live y enruta su
/// ejecución a través de [VoiceActionOrchestrator.shared] (contexto, contactos,
/// confirmación de envíos, verificación observable y auditoría).
/// CÓMO FUNCIONA: traduce cada `functionCall` a una [VoiceActionOperation] tipada
/// o a acciones UI acotadas en [VoiceAgentUiTools].
/// POR QUÉ EXISTE: elimina bypass sin verificación ni confirmación en Gemini Live.
abstract final class VoiceAgentTools {
  static List<Map<String, dynamic>> get declarations => _buildToolDeclarations();

  /// Ejecuta una herramienta invocada por el modelo de voz vía el orquestador único.
  static Future<Map<String, dynamic>> execute(
    String name,
    Map<String, dynamic> args,
  ) async {
    final orchestrator = VoiceActionOrchestrator.shared;
    try {
      String str(String key) => (args[key] ?? '').toString().trim();
      switch (name) {
        case 'open_app':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.openApp, targetApp: str('app')),
          )).toMap();
        case 'return_to_nano':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.returnToNano),
          )).toMap();
        case 'close_app' || 'close_current_app':
          final app = str('app');
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.closeApp,
              targetApp: app.isEmpty ? null : app,
            ),
          )).toMap();
        case 'find_contact':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.findContact, query: str('query')),
          )).toMap();
        case 'open_chat':
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.openChat,
              recipient: str('recipient'),
              targetApp: str('app').isEmpty ? null : str('app'),
            ),
          )).toMap();
        case 'compose_message':
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.composeMessage,
              recipient: str('recipient').isEmpty ? null : str('recipient'),
              message: str('message'),
              targetApp: str('app').isEmpty ? null : str('app'),
            ),
          )).toMap();
        case 'send_message' || 'send_whatsapp_message':
          final recipient = str('recipient').isNotEmpty ? str('recipient') : str('contact');
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.sendMessage,
              recipient: recipient.isEmpty ? null : recipient,
              message: str('message'),
              targetApp: str('app').isEmpty ? null : str('app'),
            ),
          )).toMap();
        case 'confirm_pending_action':
          final resolved = await orchestrator.tryResolvePending(str('response'));
          return resolved?.toMap() ??
              {'ok': false, 'message': 'No había ninguna acción pendiente de confirmar.'};
        case 'open_nano_browser':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.openNanoBrowser, query: str('url')),
          )).toMap();
        case 'search_youtube':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.searchYouTube, query: str('query')),
          )).toMap();
        case 'play_video':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.playVideo, query: str('query')),
          )).toMap();
        case 'pause_video':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.pauseVideo),
          )).toMap();
        case 'browse_web':
          final raw = str('query_or_url');
          final url = raw.startsWith('http://') || raw.startsWith('https://')
              ? raw
              : 'https://www.google.com/search?q=${Uri.encodeComponent(raw)}';
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.openNanoBrowser, query: url),
          )).toMap();
        case 'device_action':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.deviceAction, query: str('action')),
          )).toMap();
        case 'screen_read':
          return (await orchestrator.execute(
            VoiceActionOperation(kind: VoiceActionKind.screenRead),
          )).toMap();
        case 'send_email':
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.sendEmail,
              recipient: (str('to').isNotEmpty ? str('to') : str('recipient')),
              message: (str('body').isNotEmpty ? str('body') : str('message')),
              query: (str('subject').isNotEmpty ? str('subject') : str('title')),
              targetApp: 'gmail',
            ),
          )).toMap();
        case 'send_sms':
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.sendSms,
              recipient: (str('number').isNotEmpty ? str('number') : str('to')),
              message: (str('body').isNotEmpty ? str('body') : str('message')),
              targetApp: 'sms',
            ),
          )).toMap();
        case 'add_calendar_event':
          return (await orchestrator.execute(
            VoiceActionOperation(
              kind: VoiceActionKind.addCalendarEvent,
              query: str('title'),
              message: (str('when').isNotEmpty ? str('when') : str('date')),
            ),
          )).toMap();
        default:
          // V12: acciones irreversibles (press_send, tap_at, type_text+submit, dial_phone)
          // exigen aprobación vocal del usuario antes de ejecutarse.
          final gate = VoiceUiActionApprovalGate.gateIfNeeded(name, args);
          if (gate != null) return gate;
          final sysRes = await VoiceAgentSystemTools.tryExecute(name, args);
          if (sysRes != null) return sysRes;
          final uiRes = await VoiceAgentUiTools.tryExecute(name, args);
          return uiRes ?? {'ok': false, 'error': 'Herramienta desconocida: $name'};
      }
    } catch (e) {
      return {'ok': false, 'error': '$e'};
    }
  }

  /// Ejecuta un lote de `functionCalls` con protección de idempotencia en [VoiceActionLedger].
  static Future<List<Map<String, dynamic>>> executeBatch(
    List<Map<String, dynamic>> calls,
  ) => VoiceActionLedger.shared.executeBatch(calls, execute);
}
