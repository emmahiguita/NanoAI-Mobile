// nano_plugin_manager.dart — Registro de plugins de capacidades de Nano.
// QUÉ HACE: Define los plugins (Web, DevTools, PC7 Context7, Linux, MCP, Mensajería) y persiste estado.
// CÓMO FUNCIONA: Cada plugin cubre prefijos de herramientas; `isToolEnabled` evalúa el prefijo
//   más específico primero para que `browser.inspect_services` o `mcp.context7` nunca queden eclipsados.
// POR QUÉ: Desactivar un plugin revoca sus herramientas para el navegador y los Skills sin
//   tocar permisos Android; activarlo NO concede permisos que el código nativo no otorgue.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Descripción inmutable de un plugin y de las herramientas que agrupa.
class NanoPlugin {
  final String id;
  final String title;
  final String description;
  final List<String> toolPrefixes;
  final bool enabledByDefault;

  const NanoPlugin({
    required this.id,
    required this.title,
    required this.description,
    required this.toolPrefixes,
    this.enabledByDefault = true,
  });

  /// Devuelve la longitud del prefijo más específico que cubre [tool], o 0 si no aplica.
  int bestMatchLength(String tool) {
    var best = 0;
    for (final p in toolPrefixes) {
      if (tool.startsWith(p) && p.length > best) best = p.length;
    }
    return best;
  }

  /// Indica si [tool] pertenece a este plugin por prefijo exacto de familia.
  bool covers(String tool) => bestMatchLength(tool) > 0;
}

/// Catálogo fijo: solo capacidades reales conectadas en el repositorio.
abstract final class NanoPluginCatalog {
  static const all = <NanoPlugin>[
    NanoPlugin(
      id: 'devtools_inspector',
      title: 'DevTools & Análisis de Red',
      description:
          'Inspector web en tiempo real: cascada HTTP/WS, cabeceras, DOM/CSS vivo, Cookies HttpOnly, Consola JS y Auditoría Web/TLS.',
      toolPrefixes: [
        'browser_inspect_services',
        'browser.inspect_services',
        'browser_audit_security',
        'browser.audit_security',
      ],
    ),
    NanoPlugin(
      id: 'pc7_context7',
      title: 'Plugin PC7 (Context7 Docs)',
      description:
          'Consulta en vivo documentación oficial y código actualizado vía MCP Context7 en el navegador y agentes.',
      toolPrefixes: ['pc7.', 'context7.', 'mcp.context7'],
    ),
    NanoPlugin(
      id: 'web_automation',
      title: 'Automatización web',
      description: 'Leer páginas, inspeccionar y rellenar formularios aprobados.',
      toolPrefixes: ['browser.'],
    ),
    NanoPlugin(
      id: 'linux_embedded',
      title: 'Linux embebido',
      description: 'Scripts Bash/Python en el entorno Linux privado de Nano.',
      toolPrefixes: ['linux.'],
      enabledByDefault: false,
    ),
    NanoPlugin(
      id: 'mcp_connectors',
      title: 'Conectores MCP',
      description: 'Herramientas de servidores MCP conectados y autorizados.',
      toolPrefixes: ['mcp.'],
    ),
    NanoPlugin(
      id: 'messaging_assistant',
      title: 'Asistente de mensajería',
      description: 'Preparar respuestas de WhatsApp; el envío exige confirmación.',
      toolPrefixes: ['whatsapp.'],
    ),
  ];
}

/// Estado activo/inactivo por plugin, persistido en SharedPreferences.
class NanoPluginManager extends StateNotifier<Map<String, bool>> {
  static const _prefix = 'nano_plugin_enabled.';

  NanoPluginManager()
    : super({for (final p in NanoPluginCatalog.all) p.id: p.enabledByDefault}) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = {
      for (final p in NanoPluginCatalog.all)
        p.id: prefs.getBool('$_prefix${p.id}') ?? p.enabledByDefault,
    };
  }

  /// Activa o revoca un plugin y lo guarda; la revocación aplica a la siguiente llamada.
  Future<void> setEnabled(String id, bool enabled) async {
    state = {...state, id: enabled};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_prefix$id', enabled);
  }

  /// Evalúa el plugin con el prefijo más específico; falla cerrado si ninguno aplica.
  bool isToolEnabled(String tool) {
    NanoPlugin? matched;
    var matchedLen = 0;
    for (final plugin in NanoPluginCatalog.all) {
      final len = plugin.bestMatchLength(tool);
      if (len > matchedLen) {
        matched = plugin;
        matchedLen = len;
      }
    }
    if (matched == null) return false;
    return state[matched.id] ?? false;
  }
}

final nanoPluginManagerProvider =
    StateNotifierProvider<NanoPluginManager, Map<String, bool>>(
      (ref) => NanoPluginManager(),
    );
