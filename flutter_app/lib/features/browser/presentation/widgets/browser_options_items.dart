// QUÉ: Catálogo limpio de opciones reales del navegador Nano Browser estilo iOS Safari.
// CÓMO: Define ítems con iconos Cupertino sobrios, título semántico, subtítulo y acción real.
// POR QUÉ: Integra los Escudos de Privacidad Nano, Ahorro de Datos y el análisis IA (< 175 líneas).

import 'package:flutter/cupertino.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_system_web_session.dart';

class BrowserOptionItemDef {
  final IconData icon;
  final String title, action;
  final String? subtitle;
  final bool isHighlighted;

  const BrowserOptionItemDef(
    this.icon,
    this.title,
    this.action, {
    this.subtitle,
    this.isHighlighted = false,
  });
}

class BrowserOptionsCatalog {
  const BrowserOptionsCatalog._();

  /// Acciones directas sobre la página web activa.
  static List<BrowserOptionItemDef> pageItems({required bool isBookmarked}) => [
    BrowserOptionItemDef(
      isBookmarked ? CupertinoIcons.star_fill : CupertinoIcons.star,
      isBookmarked ? 'Guardada en favoritos' : 'Añadir a favoritos',
      'toggle_bookmark',
      isHighlighted: isBookmarked,
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.search,
      'Buscar en la página',
      'find_in_page',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.share,
      'Compartir enlace',
      'share',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.shield_lefthalf_fill,
      'Escudos de privacidad',
      'show_privacy_shield',
      isHighlighted: true,
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.eye_slash_fill,
      'Nueva pestaña privada',
      'new_private_tab',
      subtitle: 'Perfil aislado que se destruye al cerrar',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.sparkles,
      'Pestaña aislada de agente',
      'new_agent_tab',
      subtitle: 'Sandbox agent-sandbox separado de tus sesiones',
    ),
  ];

  /// Ajustes reales de visualización, escala, desktop, modo oscuro, IA y PiP.
  static List<BrowserOptionItemDef> displayItems({
    required BrowserTabModel tab,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
  }) => [
    const BrowserOptionItemDef(
      CupertinoIcons.sparkles,
      'Analizar página con Nano IA',
      'ask_owl_context',
      subtitle: 'Extrae y resume el contenido de forma segura',
      isHighlighted: true,
    ),
    if (_isYouTube(tab))
      const BrowserOptionItemDef(
        CupertinoIcons.play_rectangle,
        'Abrir en YouTube',
        'open_youtube',
        subtitle: 'Acceso con Google y reproducción en la app oficial',
      ),
    if (!_isYouTube(tab))
      const BrowserOptionItemDef(
        CupertinoIcons.doc_text,
        'Vista de lectura',
        'reader_mode',
        subtitle: 'Lectura limpia sin publicidad ni distracciones',
      ),
    const BrowserOptionItemDef(
      CupertinoIcons.rectangle_on_rectangle,
      'Pantalla flotante (PiP)',
      'toggle_pip',
      subtitle: 'Sigue reproduciendo video fuera de Nano',
    ),
    BrowserOptionItemDef(
      CupertinoIcons.textformat_size,
      'Tamaño de texto y zoom',
      'show_zoom_sheet',
      subtitle: '${(tab.zoomLevel * 100).round()} %',
    ),
    BrowserOptionItemDef(
      CupertinoIcons.desktopcomputer,
      'Versión de escritorio',
      'toggle_desktop_mode',
      subtitle: isDesktopMode ? 'Activada' : 'Desactivada',
      isHighlighted: isDesktopMode,
    ),
    BrowserOptionItemDef(
      CupertinoIcons.moon,
      'Oscurecer páginas web',
      'toggle_dark_web',
      subtitle: isDarkModeWeb ? 'Activado' : 'Desactivado',
      isHighlighted: isDarkModeWeb,
    ),
  ];

  /// Las pestañas oficiales de YouTube ofrecen la ruta de reproducción del sitio.
  static bool _isYouTube(BrowserTabModel tab) {
    final uri = Uri.tryParse(tab.url);
    return uri != null && BrowserSystemWebSession.isYouTube(uri);
  }

  /// Datos reales: escudos, modo de ahorro, historial, contraseñas, apertura en apps externas y caché.
  static List<BrowserOptionItemDef> dataItems({
    required String externalAppModeLabel,
    bool isDataSaver = false,
  }) => [
    BrowserOptionItemDef(
      CupertinoIcons.bolt_fill,
      'Modo Ahorro de Datos',
      'toggle_data_saver',
      subtitle: isDataSaver
          ? 'Activado · Menos precargas y menor calidad en YouTube'
          : 'Desactivado · Toca para activar y ahorrar datos',
      isHighlighted: isDataSaver,
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.doc_on_doc,
      'Copiar enlace',
      'copy_url',
      subtitle: 'Copia la URL al portapapeles',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.shield_fill,
      'Escudos de privacidad y bloqueo',
      'show_privacy_shield',
      subtitle: 'Bloqueador de anuncios, rastreadores y cookies',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.lock_shield,
      'Seguridad de la conexión',
      'show_ssl',
      subtitle: 'Certificado HTTPS y estado del sitio',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.antenna_radiowaves_left_right,
      'Inspeccionar servicios y red',
      'inspect_services',
      subtitle: 'APIs, dominios externos y Service Workers',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.globe,
      'Abrir en el navegador del teléfono',
      'open_system_browser',
      subtitle: 'Usa la sesión web de ese navegador',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.book,
      'Historial y marcadores',
      'show_history',
      subtitle: 'Páginas visitadas y guardadas',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.lock,
      'Contraseñas guardadas',
      'show_credentials',
      subtitle: 'Bóveda local segura',
    ),
    BrowserOptionItemDef(
      CupertinoIcons.arrow_up_right_square,
      'Apertura en apps externas',
      'cycle_external_app_mode',
      subtitle: externalAppModeLabel,
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.trash,
      'Borrar datos de navegación',
      'clear_cache',
      subtitle: 'Libera caché web y cookies temporales',
    ),
  ];
}
