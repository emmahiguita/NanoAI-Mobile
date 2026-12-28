/// Catálogo unificado de pantallas y opciones internas de Nano para control por voz.
///
/// QUÉ HACE: resuelve frases habladas (ej. "abre modelos", "ve a conexiones",
/// "abre el centro de mensajería") a rutas reales de `AppRouter` o toca la
/// opción visible en pantalla mediante `VoiceUiInputHelper.tapByLabel`.
/// CÓMO FUNCIONA: normaliza acentos/conectores, busca en la tabla de rutas de
/// Nano y garantiza traer `dev.nanoai.mobile` al frente antes de navegar.
/// POR QUÉ EXISTE: hace operable por voz el 100 % de las secciones internas de Nano.
library;

import '../../../../../core/router/app_router.dart';
import '../../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import 'voice_ui_screen_helper.dart';

typedef NanoVoiceRouteEntry = ({String path, String label, bool isShellTab});

abstract final class NanoVoiceRouteCatalog {
  static const Map<String, NanoVoiceRouteEntry> _routes = {
    'inicio': (path: '/dashboard', label: 'Inicio', isShellTab: true),
    'dashboard': (path: '/dashboard', label: 'Inicio', isShellTab: true),
    'automatizacion': (path: '/automation', label: 'Automatización', isShellTab: true),
    'centro de mensajeria': (path: '/automation/messages', label: 'Centro de Mensajería', isShellTab: false),
    'mensajeria': (path: '/automation/messages', label: 'Centro de Mensajería', isShellTab: false),
    'mensajes': (path: '/automation/messages', label: 'Centro de Mensajería', isShellTab: false),
    'whatsapp web': (path: '/whatsapp-web', label: 'WhatsApp Web', isShellTab: false),
    'web whatsapp': (path: '/whatsapp-web', label: 'WhatsApp Web', isShellTab: false),
    'bot studio': (path: '/automation/bot-studio', label: 'Bot Studio', isShellTab: false),
    'studio bot': (path: '/automation/bot-studio', label: 'Bot Studio', isShellTab: false),
    'bots': (path: '/automation/bot-studio', label: 'Bot Studio', isShellTab: false),
    'conexiones': (path: '/automation/skills-mcp', label: 'Conexiones y API', isShellTab: false),
    'conexiones y api': (path: '/automation/skills-mcp', label: 'Conexiones y API', isShellTab: false),
    'api': (path: '/automation/skills-mcp', label: 'Conexiones y API', isShellTab: false),
    'mcp': (path: '/automation/skills-mcp', label: 'Conexiones y API', isShellTab: false),
    'nano negocio': (path: '/business', label: 'Nano Negocio', isShellTab: false),
    'negocio': (path: '/business', label: 'Nano Negocio', isShellTab: false),
    'tienda': (path: '/store', label: 'Tienda y Biblioteca', isShellTab: true),
    'biblioteca': (path: '/store', label: 'Tienda y Biblioteca', isShellTab: true),
    'tienda y biblioteca': (path: '/store', label: 'Tienda y Biblioteca', isShellTab: true),
    'modelos': (path: '/models', label: 'Modelos', isShellTab: true),
    'modelos locales': (path: '/models', label: 'Modelos locales', isShellTab: true),
    'chat ia': (path: '/chat', label: 'Chat IA', isShellTab: false),
    'terminal': (path: '/terminal', label: 'Terminal', isShellTab: true),
    'terminal linux': (path: '/terminal', label: 'Terminal Linux', isShellTab: true),
    'shell': (path: '/terminal/shell', label: 'Consola Linux', isShellTab: false),
    'consola': (path: '/terminal/shell', label: 'Consola Linux', isShellTab: false),
    'ajustes': (path: '/settings', label: 'Ajustes del sistema', isShellTab: true),
    'ajustes del sistema': (path: '/settings', label: 'Ajustes del sistema', isShellTab: true),
    'configuracion': (path: '/settings', label: 'Ajustes del sistema', isShellTab: true),
    'navegador': (path: '/browser', label: 'Navegador', isShellTab: true),
    'nano personal': (path: '/account', label: 'Nano Personal', isShellTab: false),
    'cuenta': (path: '/account', label: 'Cuenta', isShellTab: false),
    'perfil': (path: '/account', label: 'Perfil', isShellTab: false),
    'base de datos': (path: '/database', label: 'Base de datos', isShellTab: true),
  };

  /// Devuelve la ruta interna de Nano si [spoken] coincide con una sección conocida.
  static NanoVoiceRouteEntry? resolve(String spoken) {
    final norm = _normalize(spoken)
        .replaceFirst(
          RegExp(r'^(?:abre|abrir|entra\s+a|ve\s+a|ir\s+a|muestra|mostrar)\s+(?:el\s+|la\s+|los\s+|las\s+)?'),
          '',
        )
        .replaceFirst(RegExp(r'\s+(?:de\s+nano|en\s+nano)$'), '')
        .trim();
    if (norm.isEmpty) return null;
    if (_routes.containsKey(norm)) return _routes[norm];
    // Coincidencia de límites de palabra: evita falsos positivos por subcadena
    // dentro de palabras normales (p. ej. "rápido" con "api" o "cuéntame" con "cuenta").
    final candidates = _routes.entries
        .where(
          (e) =>
              norm == e.key ||
              RegExp('(?:^|\\s)${RegExp.escape(e.key)}(?:\\s|\$)').hasMatch(norm),
        )
        .toList(growable: false);
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.key.length.compareTo(a.key.length));
    return candidates.first.value;
  }

  /// Abre una sección de Nano por ruta o toca la opción visible por etiqueta.
  static Future<Map<String, dynamic>> openSection(String spoken) async {
    await VoiceAppLifecycleController.openApp('nano');
    final route = resolve(spoken);
    if (route != null) {
      try {
        if (route.isShellTab) {
          AppRouter.router.go(route.path);
        } else {
          AppRouter.router.push(route.path);
        }
        return {'ok': true, 'path': route.path, 'message': 'Abrí ${route.label}.'};
      } catch (e) {
        return {'ok': false, 'message': 'No pude abrir ${route.label}: $e'};
      }
    }
    final tapped = await VoiceUiScreenHelper.tapByLabel(spoken);
    return tapped
        ? {'ok': true, 'message': 'Abrí "$spoken" en Nano.'}
        : {'ok': false, 'message': 'No encontré la opción "$spoken" en Nano.'};
  }

  static String _normalize(String input) {
    const from = 'áàäéèëíìïóòöúùü', to = 'aaaeeeiiiooouuu';
    var out = input.toLowerCase().trim();
    for (var i = 0; i < from.length; i++) {
      out = out.replaceAll(from[i], to[i]);
    }
    return out.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
