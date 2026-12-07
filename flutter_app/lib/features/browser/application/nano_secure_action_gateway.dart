// nano_secure_action_gateway.dart — Puerta de enlace de seguridad para acciones del navegador y Skills.
// QUÉ HACE: Filtra, audita y valida solicitudes de acción web antes de delegar en AgentToolDispatcher.
// CÓMO FUNCIONA: Verifica orígenes con BrowserSecurityFirewall, aplica NanoBrowserToolPolicy y coordina
// el ciclo de vida de sesión (RUNNING, WAITING_USER, RESUMING, COMPLETED, FAILED).
// POR QUÉ: Previene prompt injection indirecto y conserva el contexto tras pausas humanas (< 199 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../automation/engine/agent_dependencies.dart'
    show agentDispatcherProvider;
import '../../automation/engine/execution/tool_call.dart';
import '../infrastructure/browser_security_firewall.dart';
import 'nano_action_session_tracker.dart';
import 'nano_plugin_manager.dart';
import 'nano_secure_action_policy.dart';

export 'nano_secure_action_policy.dart'
    show BrowserActionRisk, GatewayActionEvaluation;

/// [NanoSecureActionGateway]
/// Puerta de enlace segura que gobierna la interacción entre el navegador y el runtime nativo.
class NanoSecureActionGateway {
  final Ref _ref;

  NanoSecureActionGateway(this._ref);

  /// Evalúa si una llamada a herramienta desde una página o Skill web es segura y si exige confirmación.
  GatewayActionEvaluation evaluateAction({
    required String toolName,
    required Uri? currentOrigin,
    Map<String, dynamic>? arguments,
  }) {
    final cleanTool = toolName.trim().toLowerCase();

    if (NanoBrowserToolPolicy.isForbidden(cleanTool)) {
      return GatewayActionEvaluation.deny(
        'La herramienta "$toolName" es privilegiada y está estrictamente bloqueada para el navegador.',
      );
    }

    if (!NanoBrowserToolPolicy.allowedBrowserTools.contains(cleanTool)) {
      return GatewayActionEvaluation.deny(
        'La herramienta "$toolName" no está autorizada en el entorno del navegador.',
      );
    }

    // Respeta prefijos propios de otros plugins (pc7, context7, mcp, devtools) para que
    // la revocación del plugin correspondiente se aplique realmente.
    final hasOwnPluginNamespace = cleanTool.startsWith('browser.') ||
        cleanTool.startsWith('whatsapp.') ||
        cleanTool.startsWith('pc7.') ||
        cleanTool.startsWith('context7.') ||
        cleanTool.startsWith('mcp.') ||
        cleanTool == 'browser_inspect_services' ||
        cleanTool == 'browser_audit_security';
    final normalizedPluginTool =
        hasOwnPluginNamespace ? cleanTool : 'browser.$cleanTool';
    if (!_ref
        .read(nanoPluginManagerProvider.notifier)
        .isToolEnabled(normalizedPluginTool)) {
      return GatewayActionEvaluation.deny(
        'El plugin que contiene "$toolName" está desactivado.',
      );
    }

    if (currentOrigin != null) {
      final firewall = BrowserSecurityFirewall.evaluateUri(currentOrigin);
      if (!firewall.isAllowed) {
        return GatewayActionEvaluation.deny(
          'Origen web rechazado por el cortafuegos: ${firewall.reason}',
        );
      }
    }

    return switch (cleanTool) {
      'browser.fill_form' || 'browser.click' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.high,
        requiresConfirmation: true,
      ),
      'browser.download' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.medium,
        requiresConfirmation: true,
      ),
      _ => GatewayActionEvaluation.allow(risk: BrowserActionRisk.low),
    };
  }

  /// Ejecuta una acción validada registrando su estado en [NanoActionSessionTracker].
  Future<Map<String, dynamic>> executeAction({
    required String toolName,
    required Uri? origin,
    Map<String, Object?> arguments = const {},
    bool userConfirmed = false,
    String? sessionId,
  }) async {
    final tracker = _ref.read(nanoActionSessionTrackerProvider);
    final session = tracker.startOrResume(
      sessionId: sessionId,
      toolName: toolName,
      origin: origin,
      arguments: arguments,
      isResuming: sessionId != null && userConfirmed,
    );
    final evaluation = evaluateAction(
      toolName: toolName,
      currentOrigin: origin,
      arguments: arguments,
    );

    if (!evaluation.isAllowed) {
      final reason = evaluation.reason ?? 'Acción no permitida.';
      tracker.markFailed(session.id, reason);
      return {
        'success': false,
        'error': reason,
        'blocked': true,
        'sessionId': session.id,
        'sessionState': NanoActionSessionState.failed.name,
      };
    }

    if (evaluation.requiresUserConfirmation && !userConfirmed) {
      const waitMsg = 'Esta acción requiere confirmación explícita del usuario.';
      tracker.markWaitingUser(session.id, waitMsg);
      return {
        'success': false,
        'error': waitMsg,
        'requiresConfirmation': true,
        'tool': toolName,
        'origin': origin?.toString(),
        'sessionId': session.id,
        'sessionState': NanoActionSessionState.waitingUser.name,
      };
    }

    try {
      final outcome = await _ref.read(agentDispatcherProvider).runToolGuarded(
        ToolCall(tool: toolName, args: arguments),
        confirmed: userConfirmed,
      );
      final ok = !outcome.executionFailed;
      if (ok) {
        tracker.markCompleted(session.id);
      } else {
        tracker.markFailed(session.id, outcome.feedback);
      }
      return {
        'success': ok,
        'feedback': outcome.feedback,
        'data': outcome.data,
        'sessionId': session.id,
        'sessionState':
            (ok ? NanoActionSessionState.completed : NanoActionSessionState.failed).name,
      };
    } catch (e) {
      tracker.markFailed(session.id, '$e');
      return {
        'success': false,
        'error': 'Error ejecutando $toolName: $e',
        'sessionId': session.id,
        'sessionState': NanoActionSessionState.failed.name,
      };
    }
  }

  /// Reanuda una acción previamente pausada en `waitingUser` tras confirmación humana.
  Future<Map<String, dynamic>> resumeWaitingAction(String sessionId) async {
    final rec = _ref.read(nanoActionSessionTrackerProvider).getSession(sessionId);
    if (rec == null || rec.state != NanoActionSessionState.waitingUser) {
      return {'success': false, 'error': 'Sesión $sessionId no está en espera.'};
    }
    return executeAction(
      toolName: rec.toolName,
      origin: rec.origin,
      arguments: rec.arguments,
      userConfirmed: true,
      sessionId: rec.id,
    );
  }
}

final nanoSecureActionGatewayProvider = Provider<NanoSecureActionGateway>(
  (ref) => NanoSecureActionGateway(ref),
);
