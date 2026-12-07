import '../../domain/bot/bot_definition.dart';
import 'bot_capability_router.dart';
import 'bot_security_access.dart';

/// Construye las instrucciones de acción del modelo desde herramientas autorizadas.
abstract final class BotReactProtocolBuilder {
  /// Añade ejemplos de herramientas disponibles sin anunciar capacidades ausentes.
  static String build(
    BotDefinition bot,
    BotCapabilityRouter router,
    Set<String> tools,
  ) {
    final isSecurity = BotSecurityAccess.isEnabled(bot);
    final examples = <String>[
      if (isSecurity && tools.contains('security.full_defensive_audit'))
        '- Auditoría integral dispositivo y red: {"action":"security.full_defensive_audit","args":{}}',
      if (isSecurity && tools.contains('security.wifi_audit'))
        '- Auditoría Wi-Fi pasiva: {"action":"security.wifi_audit","args":{}}',
      if (isSecurity && tools.contains('security.capability_probe'))
        '- Diagnóstico local: {"action":"security.capability_probe","args":{}}',
      if (isSecurity && tools.contains('security.secret_generator'))
        '- Si el usuario pide generar una clave, indícale que ejecute genclave: en Studio.',
      if (isSecurity && tools.contains('security.apk_forensics'))
        '- APK: {"action":"security.apk_forensics","args":{"path":"/ruta/app.apk"}}',
      if (isSecurity && tools.contains('security.lan_sweep'))
        '- Inventario LAN propia: {"action":"security.lan_sweep","args":{}}',
      if (isSecurity && tools.contains('security.netstats_uid'))
        '- Red por paquete: {"action":"security.netstats_uid","args":{"package":"com.ejemplo.app"}}',
      if (isSecurity && tools.contains('security.pcapdroid_start'))
        '- Captura autorizada: {"action":"security.pcapdroid_start","args":{}}; detener con security.pcapdroid_stop.',
      if (isSecurity && tools.contains('security.web_bug_nav_audit'))
        '- Auditoría web en Scope: {"action":"security.web_bug_nav_audit","args":{"url":"https://dominio-en-scope"}}',
      if (tools.contains('linux.run'))
        '- Alpine Linux: {"action":"linux.run","args":{"distro":"alpine","command":"cat /etc/os-release"}}',
      if (tools.contains('browser.audit_security'))
        '- Auditoría web/TLS/cabeceras: {"action":"browser.audit_security","args":{"url":"https://ejemplo.com"}}',
      if (tools.contains('browser.search'))
        '- Buscar en web: {"action":"browser.search","args":{"query":"consulta"}}',
      if (tools.contains('browser.ai.ask'))
        '- Consultar IA web: {"action":"browser.ai.ask","args":{"provider":"auto","prompt":"pregunta"}}',
      if (tools.contains('browser.ai.providers'))
        '- Ver IAs web disponibles: {"action":"browser.ai.providers","args":{}}',
      if (tools.contains('browser.navigate'))
        '- Abrir URL: {"action":"browser.navigate","args":{"url":"https://ejemplo.com"}}',
      if (tools.contains('mcp.read'))
        '- Consultar MCP: {"action":"mcp.read","args":{"mcpTool":"servidor.herramienta"}}',
    ];
    return '${router.buildCapabilitiesPrompt().trim()}\n'
        'Si necesitas una herramienta autorizada, responde solo con JSON válido: '
        '{"action":"<nombre>","args":{...}}\n'
        '${examples.isEmpty ? '' : 'Ejemplos:\n${examples.join('\n')}\n'}'
        'Si no necesitas herramientas, responde en texto natural.';
  }
}
