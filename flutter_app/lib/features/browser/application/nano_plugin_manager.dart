// nano_plugin_manager.dart — Registro de plugins de capacidades de Nano.
// QUÉ HACE: Define los plugins (Web, Linux, MCP, Skills, Mensajería) y persiste si están activos.
// CÓMO FUNCIONA: Cada plugin cubre prefijos de herramientas; NanoSecureActionGateway consulta
//   `isToolEnabled` antes de despachar. El estado vive en SharedPreferences.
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

  /// Indica si [tool] pertenece a este plugin por prefijo exacto de familia.
  bool covers(String tool) => toolPrefixes.any((p) => tool.startsWith(p));
}

/// Catálogo fijo: solo capacidades que existen en el repositorio.
abstract final class NanoPluginCatalog {
  static const all = <NanoPlugin>[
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
    NanoPlugin(
      id: 'devtools_inspector',
      title: 'DevTools & Microservicios',
      description: 'Inspección en vivo de fetch/XHR (status HTTP), consola JS y Service Workers.',
      toolPrefixes: ['browser_inspect_services', 'browser.inspect_services'],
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

  /// Falla cerrado: una herramienta sin plugin propietario no se considera habilitada.
  bool isToolEnabled(String tool) {
    for (final plugin in NanoPluginCatalog.all) {
      if (plugin.covers(tool)) return state[plugin.id] ?? false;
    }
    return false;
  }
}

final nanoPluginManagerProvider =
    StateNotifierProvider<NanoPluginManager, Map<String, bool>>(
      (ref) => NanoPluginManager(),
    );
