// nano_secure_action_policy.dart — Políticas y modelos de riesgo para acciones del navegador.
// QUÉ HACE: Define la clasificación de riesgo, el resultado de evaluación y las listas
// blancas/negras de herramientas web para NanoSecureActionGateway.
// POR QUÉ: Separa las reglas declarativas de seguridad del orquestador de ejecución (< 199 líneas).
library;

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

  factory GatewayActionEvaluation.deny(String reason) =>
      GatewayActionEvaluation(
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

/// Catálogo declarativo de herramientas permitidas y bloqueadas para orígenes web.
class NanoBrowserToolPolicy {
  const NanoBrowserToolPolicy._();

  /// Herramientas explícitamente permitidas para la interacción web/asistida,
  /// sincronizadas con `AgentToolExecutionRouter`, DevTools y Plugin PC7.
  static const Set<String> allowedBrowserTools = {
    'open_url',
    'fetch_web',
    'search_knowledge',
    'browser.open',
    'browser.extract',
    'browser.search',
    'browser.ai.ask',
    'browser.ai.providers',
    'browser.ai.open',
    'browser.ai.get_response',
    'browser.navigate',
    'browser.read_page',
    'browser.scroll',
    'browser.nav',
    'browser.back',
    'browser.forward',
    'browser.reload',
    'browser.select_tab',
    'browser.close_tab',
    'browser.wait_for',
    'browser.inspect_dom',
    'browser.inspect_services',
    'browser_inspect_services',
    'browser.audit_security',
    'browser_audit_security',
    'browser.fill_form',
    'browser.click',
    'browser.download',
    'browser.list_tabs',
    'pc7.resolve_library',
    'pc7.query_docs',
    'whatsapp.prepare_reply',
  };

  /// Herramientas privilegiadas estrictamente prohibidas para cualquier origen web.
  static const Set<String> forbiddenBrowserTools = {
    'shizuku.exec',
    'adb.command',
    'linux.exec',
    'linux.script.run',
    'backup.import_crypt15',
    'messaging.search_history',
    'system.file.write',
  };

  /// Determina si el nombre normalizado de herramienta corresponde a un canal privilegiado.
  static bool isForbidden(String cleanTool) =>
      forbiddenBrowserTools.contains(cleanTool) ||
      cleanTool.startsWith('shizuku.') ||
      cleanTool.startsWith('linux.') ||
      cleanTool.startsWith('adb.');
}
