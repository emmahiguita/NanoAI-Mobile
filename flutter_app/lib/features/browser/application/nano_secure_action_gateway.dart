// nano_secure_action_gateway.dart — Puerta de enlace de seguridad para acciones del navegador y Skills.
// QUÉ HACE: Filtra, audita y valida solicitudes de acción web antes de delegar en AgentToolDispatcher.
// CÓMO FUNCIONA: Verifica orígenes con BrowserSecurityFirewall, bloquea privilegios nativos y exige confirmación.
// POR QUÉ: Previene ataques de prompt injection indirecto y acceso no autorizado a Shizuku, terminal o DB (<190 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../automation/engine/agent_dependencies.dart'
    show agentDispatcherProvider;
import '../../automation/engine/execution/tool_call.dart';
import '../infrastructure/browser_security_firewall.dart';
import 'nano_plugin_manager.dart';

/// Clasificación de riesgo para cada acción solicitada desde el contexto del navegador.
enum BrowserActionRisk { low, medium, high, forbidden }

/// Resultado de la evaluación de seguridad de una acción web.
class GatewayActionEvaluation {
  final bool isAllowed;
  final bool requiresUserConfirmation;
  final BrowserActionRisk risk;
  final String? reason;

  const GatewayActionEvaluation({
    required this.isAllowed,
    required this.requiresUserConfirmation,
    required this.risk,
    this.reason,
  });

  factory GatewayActionEvaluation.deny(String reason) => GatewayActionEvaluation(
    isAllowed: false,
    requiresUserConfirmation: false,
    risk: BrowserActionRisk.forbidden,
    reason: reason,
  );

  factory GatewayActionEvaluation.allow({
    required BrowserActionRisk risk,
    bool requiresConfirmation = false,
  }) => GatewayActionEvaluation(
    isAllowed: true,
    requiresUserConfirmation: requiresConfirmation,
    risk: risk,
  );
}

/// [NanoSecureActionGateway]
/// Puerta de enlace segura que gobierna la interacción entre el navegador y el runtime nativo.
class NanoSecureActionGateway {
  final Ref _ref;

  /// Herramientas explícitamente permitidas para la interacción web/asistida.
  static const Set<String> _allowedBrowserTools = {
    'browser.navigate',
    'browser.read_page',
    'browser.inspect_dom',
    'browser.fill_form',
    'browser.click',
    'browser.download',
    'whatsapp.prepare_reply',
  };

  /// Herramientas privilegiadas estrictamente prohibidas para cualquier origen web.
  static const Set<String> _forbiddenBrowserTools = {
    'shizuku.exec',
    'adb.command',
    'linux.exec',
    'linux.script.run',
    'backup.import_crypt15',
    'messaging.search_history',
    'system.file.write',
  };

  NanoSecureActionGateway(this._ref);

  /// Evalúa si una llamada a herramienta desde una página o Skill web es segura y si exige confirmación.
  GatewayActionEvaluation evaluateAction({
    required String toolName,
    required Uri? currentOrigin,
    Map<String, dynamic>? arguments,
  }) {
    final cleanTool = toolName.trim().toLowerCase();

    // 1. Bloqueo inmediato de herramientas del sistema y almacenamiento privado
    if (_forbiddenBrowserTools.contains(cleanTool) ||
        cleanTool.startsWith('shizuku.') ||
        cleanTool.startsWith('linux.') ||
        cleanTool.startsWith('adb.')) {
      return GatewayActionEvaluation.deny(
        'La herramienta "$toolName" es privilegiada y está estrictamente bloqueada para el navegador.',
      );
    }

    // 2. Comprobar si la herramienta está en la lista blanca de capacidades del navegador
    if (!_allowedBrowserTools.contains(cleanTool)) {
      return GatewayActionEvaluation.deny(
        'La herramienta "$toolName" no está autorizada en el entorno del navegador.',
      );
    }

    // 2b. El plugin propietario debe estar activo en NanoPluginManager.
    if (!_ref.read(nanoPluginManagerProvider.notifier).isToolEnabled(cleanTool)) {
      return GatewayActionEvaluation.deny(
        'El plugin que contiene "$toolName" está desactivado.',
      );
    }

    // 3. Evaluar el origen de red con BrowserSecurityFirewall (anti-SSRF y loopback)
    if (currentOrigin != null) {
      final firewall = BrowserSecurityFirewall.evaluateUri(currentOrigin);
      if (!firewall.isAllowed) {
        return GatewayActionEvaluation.deny(
          'Origen web rechazado por el cortafuegos: ${firewall.reason}',
        );
      }
    }

    // 4. Asignar requerimiento de confirmación explícita según riesgo
    return switch (cleanTool) {
      'browser.fill_form' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.high,
        requiresConfirmation: true,
      ),
      'browser.click' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.high,
        requiresConfirmation: true,
      ),
      'browser.download' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.medium,
        requiresConfirmation: true,
      ),
      'whatsapp.prepare_reply' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.medium,
        requiresConfirmation: false,
      ),
      'browser.navigate' => GatewayActionEvaluation.allow(
        risk: BrowserActionRisk.medium,
        requiresConfirmation: false,
      ),
      _ => GatewayActionEvaluation.allow(risk: BrowserActionRisk.low),
    };
  }

  /// Ejecuta una acción validada a través del AgentToolDispatcher central con supervisión de permisos.
  Future<Map<String, dynamic>> executeAction({
    required String toolName,
    required Uri? origin,
    Map<String, Object?> arguments = const {},
    bool userConfirmed = false,
  }) async {
    final evaluation = evaluateAction(
      toolName: toolName,
      currentOrigin: origin,
      arguments: arguments,
    );

    if (!evaluation.isAllowed) {
      return {
        'success': false,
        'error': evaluation.reason ?? 'Acción no permitida.',
        'blocked': true,
      };
    }

    if (evaluation.requiresUserConfirmation && !userConfirmed) {
      return {
        'success': false,
        'error': 'Esta acción requiere confirmación explícita del usuario.',
        'requiresConfirmation': true,
        'tool': toolName,
        'origin': origin?.toString(),
      };
    }

    try {
      final dispatcher = _ref.read(agentDispatcherProvider);
      final outcome = await dispatcher.runToolGuarded(
        ToolCall(tool: toolName, args: arguments),
        confirmed: userConfirmed,
      );
      return {
        'success': !outcome.executionFailed,
        'feedback': outcome.feedback,
        'data': outcome.data,
      };
    } catch (e) {
      return {'success': false, 'error': 'Error ejecutando $toolName: $e'};
    }
  }
}

/// Provider global de Riverpod para NanoSecureActionGateway.
final nanoSecureActionGatewayProvider = Provider<NanoSecureActionGateway>((
  ref,
) {
  return NanoSecureActionGateway(ref);
});
