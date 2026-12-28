import '../../domain/bot/bot_definition.dart';
import 'bot_capability_router.dart';
import 'bot_security_access.dart';
import 'bot_skill_ranker.dart';

/// Construye las instrucciones de acción del modelo desde herramientas autorizadas.
abstract final class BotReactProtocolBuilder {
  /// Añade ejemplos relevantes para [userQuery] (ahorra tokens en modelos compactos).
  static String build(
    BotDefinition bot,
    BotCapabilityRouter router,
    Set<String> tools, {
    String userQuery = '',
    int remainingSteps = 4,
    bool allowDelegate = false,
  }) {
    final activeTools = userQuery.trim().isEmpty
        ? tools
        : BotSkillRanker.selectForQuery(tools, userQuery, maxTools: 5);
    final isSecurity = BotSecurityAccess.isEnabled(bot);
    final examples = <String>[
      if (isSecurity && activeTools.contains('security.full_defensive_audit'))
        '- Auditoría integral dispositivo y red: {"action":"security.full_defensive_audit","args":{}}',
      if (isSecurity && activeTools.contains('security.wifi_audit'))
        '- Auditoría Wi-Fi pasiva: {"action":"security.wifi_audit","args":{}}',
      if (isSecurity && activeTools.contains('security.capability_probe'))
        '- Diagnóstico local: {"action":"security.capability_probe","args":{}}',
      if (isSecurity && activeTools.contains('security.secret_generator'))
        '- Si el usuario pide generar una clave, indícale que ejecute genclave: en Studio.',
      if (isSecurity && activeTools.contains('security.apk_forensics'))
        '- APK: {"action":"security.apk_forensics","args":{"path":"/ruta/app.apk"}}',
      if (isSecurity && activeTools.contains('security.lan_sweep'))
        '- Inventario LAN propia: {"action":"security.lan_sweep","args":{}}',
      if (isSecurity && activeTools.contains('security.netstats_uid'))
        '- Red por paquete: {"action":"security.netstats_uid","args":{"package":"com.ejemplo.app"}}',
      if (isSecurity && activeTools.contains('security.pcapdroid_start'))
        '- Captura autorizada: {"action":"security.pcapdroid_start","args":{}}; detener con security.pcapdroid_stop.',
      if (isSecurity && activeTools.contains('security.web_bug_nav_audit'))
        '- Auditoría web en Scope: {"action":"security.web_bug_nav_audit","args":{"url":"https://dominio-en-scope"}}',
      if (activeTools.contains('linux.run'))
        '- Alpine Linux: {"action":"linux.run","args":{"distro":"alpine","command":"cat /etc/os-release"}}',
      if (activeTools.contains('browser.audit_security'))
        '- Auditoría web/TLS/cabeceras: {"action":"browser.audit_security","args":{"url":"https://ejemplo.com"}}',
      if (activeTools.contains('browser.search'))
        '- Buscar en web: {"action":"browser.search","args":{"query":"consulta"}}',
      if (activeTools.contains('browser.ai.ask'))
        '- Consultar IA web: {"action":"browser.ai.ask","args":{"provider":"auto","prompt":"pregunta"}}',
      if (activeTools.contains('browser.ai.providers'))
        '- Ver IAs web disponibles: {"action":"browser.ai.providers","args":{}}',
      if (activeTools.contains('browser.navigate'))
        '- Abrir URL: {"action":"browser.navigate","args":{"url":"https://ejemplo.com"}}',
      if (activeTools.contains('mcp.read'))
        '- Consultar MCP: {"action":"mcp.read","args":{"mcpTool":"servidor.herramienta"}}',
      if (allowDelegate)
        '- Delegar subtarea a otro bot: {"action":"bot.delegate","args":{"bot":"auditor","task":"<subtarea>"}}',
    ];
    final stepHint = remainingSteps <= 1
        ? 'ÚLTIMO PASO: no llames más herramientas; responde ya al usuario en texto natural.'
        : 'Pasos restantes: $remainingSteps. Si necesitas una herramienta autorizada, responde solo JSON válido: {"action":"<nombre>","args":{...}}';
    return '${router.buildCapabilitiesPrompt(onlyTools: activeTools).trim()}\n'
        '$stepHint\n'
        '${examples.isEmpty ? '' : 'Ejemplos:\n${examples.join('\n')}\n'}'
        'Si no necesitas herramientas, responde en texto natural.';
  }
}
