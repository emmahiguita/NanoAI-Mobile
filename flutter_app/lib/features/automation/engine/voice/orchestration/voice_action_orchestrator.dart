/// Orquestador unificado de acciones de voz (Clean Architecture · Application).
///
/// QUÉ HACE: ejecuta órdenes tipadas entre apps Android, mensajería y Nano
/// Browser con máquina de estados, memoria de contexto, desambiguación de
/// contactos, confirmación de envíos no idempotentes y verificación observable.
/// CÓMO FUNCIONA: combina `ConversationalWorldState`, `GroundingResolver`,
/// `UnifiedContactResolver`, `VoiceAppLifecycleController`,
/// `NanoYouTubeVoiceBridge` y `VoiceActionAuditLog` en un único punto de entrada.
/// POR QUÉ EXISTE: elimina el bypass sin verificación de Gemini Live y unifica
/// la gobernanza entre voz full-duplex y conversación por turnos (< 199 líneas).
library;

import '../../../../../core/services/nano_runtime_api.dart';
import '../../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import '../../../../../core/services/voice/voice_system_bridge.dart';
import '../../../../browser/application/nano_youtube_voice_bridge.dart';
import '../../../../chat/nano_everywhere/nano_voice_command_classifier.dart';
import '../../../domain/whatsapp_contact.dart';
import '../../execution/handlers/unified_contact_resolver.dart';
import '../../platform/whatsapp_media_share.dart';
import '../conversation/conversational_world_state.dart';
import '../conversation/grounding_resolver.dart';
import 'nano_voice_route_catalog.dart';
import 'voice_action_audit_log.dart';
import 'voice_action_models.dart';
import 'voice_messaging_app_helper.dart';
import 'voice_ui_screen_helper.dart';
import 'voice_whatsapp_ui_fallback.dart';
import 'voice_whatsapp_ui_scanner.dart';

part 'voice_action_app_control.part.dart';
part 'voice_action_contact_search.part.dart';
part 'voice_action_drafts.part.dart';
part 'voice_action_messaging.part.dart';
part 'voice_action_messaging_delivery.part.dart';
part 'voice_action_pending.part.dart';

final class VoiceActionOrchestrator {
  VoiceActionOrchestrator({
    ConversationalWorldState? world,
    UnifiedContactResolver? contactResolver,
    WhatsAppMediaShare share = const WhatsAppMediaShare(),
    VoiceActionAuditLog? auditLog,
  }) : world = world ?? ConversationalWorldState(),
       _contacts = contactResolver ?? UnifiedContactResolver(),
       _share = share,
       audit = auditLog ?? VoiceActionAuditLog();

  /// Instancia de sesión compartida entre Gemini Live y conversación por turnos.
  static final VoiceActionOrchestrator shared = VoiceActionOrchestrator();

  final ConversationalWorldState world;
  final UnifiedContactResolver _contacts;
  List<String> get cachedContactNames => _contacts.cachedContactNames;
  final WhatsAppMediaShare _share;
  final VoiceActionAuditLog audit;
  final GroundingResolver _grounding = const GroundingResolver();
  final Set<String> _executedNonIdempotentIds = <String>{};

  PendingVoiceConfirmation? _pending;
  PendingVoiceConfirmation? get pendingConfirmation =>
      (_pending != null && !_pending!.isExpired) ? _pending : null;

  /// Procesa una respuesta vocal a una confirmación o desambiguación pendiente.
  Future<VoiceActionResult?> tryResolvePending(String utterance) =>
      _resolvePendingUtterance(utterance);

  /// Ejecuta una operación tipada aplicando contexto, idempotencia y verificación.
  Future<VoiceActionResult> execute(
    VoiceActionOperation op, {
    String? resolvedDisplayName,
  }) async {
    final startMs = DateTime.now().millisecondsSinceEpoch;
    if (world.isStale) world.clear();
    if (!op.isIdempotent && _executedNonIdempotentIds.contains(op.operationId)) {
      return _finalize(
        op,
        VoiceActionState.cancelled,
        'Ese envío ya se procesó; se bloqueó un duplicado.',
        evidence: 'idempotency_guard',
        startMs: startMs,
      );
    }
    return switch (op.kind) {
      VoiceActionKind.openApp => _runOpenApp(op, op.targetApp ?? '', startMs),
      VoiceActionKind.returnToNano => _runOpenApp(op, 'nano', startMs),
      VoiceActionKind.closeApp => _runCloseApp(op, startMs),
      VoiceActionKind.findContact => _runFindContact(op, startMs),
      VoiceActionKind.openChat ||
      VoiceActionKind.composeMessage ||
      VoiceActionKind.sendMessage => _runMessaging(
        op,
        startMs,
        resolvedDisplayName: resolvedDisplayName,
      ),
      VoiceActionKind.openNanoBrowser => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.openBrowser(url: op.query),
        startMs,
      ),
      VoiceActionKind.openNanoSection => _runBrowser(
        op,
        () => NanoVoiceRouteCatalog.openSection(op.query ?? ''),
        startMs,
      ),
      VoiceActionKind.searchYouTube => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.searchYouTube(op.query ?? ''),
        startMs,
      ),
      VoiceActionKind.playVideo => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.playVideo(query: op.query),
        startMs,
      ),
      VoiceActionKind.pauseVideo => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.pauseVideo(),
        startMs,
      ),
      VoiceActionKind.listYouTubeResults => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.listResults(),
        startMs,
      ),
      VoiceActionKind.scrollYouTube => _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.scrollPage(down: op.query != 'up'),
        startMs,
      ),
      VoiceActionKind.deviceAction => _runDeviceAction(op, startMs),
      VoiceActionKind.screenRead => _runScreenRead(op, startMs),
      VoiceActionKind.sendEmail => _runSendEmail(op, startMs),
      VoiceActionKind.sendSms => _runSendSms(op, startMs),
      VoiceActionKind.addCalendarEvent => _runAddCalendarEvent(op, startMs),
    };
  }

  VoiceActionResult _finalize(
    VoiceActionOperation op,
    VoiceActionState state,
    String message, {
    required String evidence,
    required int startMs,
    Map<String, dynamic> data = const {},
    String? failureCause,
  }) {
    if (state == VoiceActionState.verified) _pending = null;
    final result = VoiceActionResult(
      operationId: op.operationId,
      state: state,
      message: message,
      evidence: evidence,
      durationMs: DateTime.now().millisecondsSinceEpoch - startMs,
      data: data,
    );
    audit.record(operation: op, result: result, failureCause: failureCause);
    return result;
  }
}
