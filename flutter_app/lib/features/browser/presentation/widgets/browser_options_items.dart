// QUÉ: Catálogo limpio de opciones reales del navegador Nano Browser estilo iOS Safari.
// CÓMO: Define ítems con iconos Cupertino sobrios, título semántico, subtítulo y acción real.
// POR QUÉ: Integra los Escudos de Privacidad Nano, Ahorro de Datos y el análisis IA (< 175 líneas).

import 'package:flutter/cupertino.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_system_web_session.dart';

part 'browser_options_data_items.part.dart';

class BrowserOptionItemDef {
  final IconData icon;
  final String title, action;
  final String? subtitle;
  final bool isHighlighted;
  const BrowserOptionItemDef(this.icon, this.title, this.action, {this.subtitle, this.isHighlighted = false});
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
      CupertinoIcons.printer,
      'Imprimir o guardar PDF',
      'print_pdf',
      subtitle: 'Exporta la página como documento PDF',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.arrow_uturn_left,
      'Reabrir pestaña cerrada',
      'reopen_closed_tab',
      subtitle: 'Restaura la última pestaña estándar cerrada',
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
    const BrowserOptionItemDef(
      CupertinoIcons.arrow_down_circle,
      'Descargar media de la página',
      'capture_page_media',
      subtitle: 'Video, audio o foto en curso',
    ),
  ];

  /// Ajustes reales de visualización, escala, desktop, modo oscuro, música e IA.
  static List<BrowserOptionItemDef> displayItems({
    required BrowserTabModel tab,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
    bool isMusicMode = false,
  }) => [
    const BrowserOptionItemDef(
      CupertinoIcons.sparkles,
      'Analizar página con Nano IA',
      'ask_owl_context',
      subtitle: 'Extrae y resume el contenido de forma segura',
      isHighlighted: true,
    ),
    if (_isYouTube(tab)) ...[
      BrowserOptionItemDef(
        CupertinoIcons.music_note_2,
        'Modo música en YouTube',
        'toggle_music_mode',
        subtitle: isMusicMode
            ? 'Activado · Audio Opus 240p y vista limpia sin recargar'
            : 'Desactivado · Ahorra batería y oculta Shorts en YouTube',
        isHighlighted: isMusicMode,
      ),
      const BrowserOptionItemDef(
        CupertinoIcons.play_rectangle,
        'Abrir en YouTube',
        'open_youtube',
        subtitle: 'Acceso con Google y reproducción en la app oficial',
      ),
    ],
    if (!_isYouTube(tab))
      const BrowserOptionItemDef(
        CupertinoIcons.doc_text,
        'Vista de lectura',
        'reader_mode',
        subtitle: 'Lectura limpia sin publicidad ni distracciones',
      ),
    BrowserOptionItemDef(
      CupertinoIcons.textformat_size,
      'Tamaño de texto y zoom',
      'show_zoom_sheet',
      subtitle:
          '${(tab.zoomLevel * 100).round()} % · ${tab.isGridView ? 'Vista en cuadro' : 'Vista columna'}',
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
  }) => _buildBrowserDataItems(
    externalAppModeLabel: externalAppModeLabel,
    isDataSaver: isDataSaver,
  );
}
