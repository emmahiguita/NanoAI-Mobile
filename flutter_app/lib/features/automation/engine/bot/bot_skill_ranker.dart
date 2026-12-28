// bot_skill_ranker.dart — Selección inteligente de herramientas por turno para modelos compactos.
//
// QUÉ HACE:
// Pre-filtra el conjunto de herramientas autorizadas de un bot según la intención del
// mensaje [userQuery], reduciendo hasta un ~70-80% los tokens de protocolo ReAct en
// modelos locales (GGUF / LiteRT-LM) sin perder capacidades autorizadas.
//
// CÓMO FUNCIONA:
// Puntúa cada herramienta autorizada comparando palabras clave en español/inglés contra
// [userQuery]; si hay coincidencias claras devuelve únicamente el top [maxTools], y si la
// consulta es abierta conserva un subconjunto compacto prioritario.
//
// POR QUÉ EXISTE:
// Evita desbordamientos de contexto (`CONTEXT_CAPACITY_EXCEEDED`) y mejora la precisión
// del bucle ReAct en dispositivos móviles (< 110 líneas, SRP).
library;

/// Selector ligero en RAM de herramientas relevantes por turno de conversación.
abstract final class BotSkillRanker {
  static const Map<String, List<String>> _toolKeywords = {
    'security.full_defensive_audit': ['auditoria', 'integral', 'dispositivo', 'seguridad', 'completo', 'audit'],
    'security.wifi_audit': ['wifi', 'wi-fi', 'red', 'router', 'bssid', 'wpa', 'senal'],
    'security.capability_probe': ['diagnostico', 'probe', 'capacidad', 'entorno', 'sistema'],
    'security.secret_generator': ['clave', 'password', 'contrasena', 'generar', 'genclave', 'secreto'],
    'security.apk_forensics': ['apk', 'paquete', 'app', 'forense', 'permisos', 'manifest'],
    'security.lan_sweep': ['lan', 'ip', 'hosts', 'puertos', 'red local', 'dispositivos'],
    'security.netstats_uid': ['trafico', 'datos', 'consumo', 'paquete', 'netstats', 'uid'],
    'security.pcapdroid_start': ['pcap', 'captura', 'paquetes', 'trafico', 'wireshark'],
    'security.pcapdroid_stop': ['detener', 'pcap', 'parar', 'captura'],
    'security.web_bug_nav_audit': ['web', 'bug', 'vulnerabilidad', 'scope', 'http', 'sitio'],
    'linux.run': ['linux', 'alpine', 'comando', 'shell', 'bash', 'terminal', 'archivo'],
    'browser.audit_security': ['tls', 'ssl', 'cabeceras', 'headers', 'https', 'web', 'seguridad'],
    'browser.search': ['buscar', 'busca', 'google', 'investiga', 'noticias', 'precio', 'internet'],
    'browser.ai.ask': ['consultar', 'otra ia', 'gemini', 'chatgpt', 'claude', 'deepseek', 'ia web'],
    'browser.ai.providers': ['proveedores', 'ias', 'modelos web', 'providers'],
    'browser.navigate': ['abrir', 'abre', 'url', 'pagina', 'navegar', 'http', 'https'],
    'mcp.read': ['mcp', 'servidor', 'herramienta', 'conector', 'externo'],
  };

  /// Devuelve un subconjunto acotado de [authorizedTools] relevante para [userQuery].
  static Set<String> selectForQuery(
    Set<String> authorizedTools,
    String userQuery, {
    int maxTools = 4,
  }) {
    if (authorizedTools.length <= maxTools) return authorizedTools;
    final norm = _normalize(userQuery);
    if (norm.isEmpty) return authorizedTools.take(maxTools).toSet();

    final scored = <({String tool, int score})>[];
    for (final tool in authorizedTools) {
      var score = 0;
      final keywords = _toolKeywords[tool];
      if (keywords != null) {
        for (final kw in keywords) {
          if (norm.contains(kw)) score += kw.length >= 5 ? 3 : 2;
        }
      }
      // Coincidencia directa con el nombre técnico del tool (ej. "wifi", "mcp", "linux").
      for (final part in tool.toLowerCase().split(RegExp(r'[._]'))) {
        if (part.length >= 3 && norm.contains(part)) score += 2;
      }
      if (score > 0) scored.add((tool: tool, score: score));
    }

    if (scored.isEmpty) {
      return authorizedTools.take(maxTools).toSet();
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(maxTools).map((e) => e.tool).toSet();
  }

  static String _normalize(String raw) => raw
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ñ', 'n')
      .trim();
}
