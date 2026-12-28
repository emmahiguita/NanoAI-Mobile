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

  /// 5 accesos rápidos en 1 sola fila compacta (estilo Chrome/Safari móvil).
  static List<BrowserOptionItemDef> pageItems({
    required bool isBookmarked,
    bool isShieldActive = true,
  }) => [
    BrowserOptionItemDef(
      isBookmarked ? CupertinoIcons.star_fill : CupertinoIcons.star,
      isBookmarked ? 'Guardado' : 'Favorito',
      'toggle_bookmark',
      isHighlighted: isBookmarked,
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.search,
      'Buscar',
      'find_in_page',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.share,
      'Compartir',
      'share',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.eye_slash_fill,
      'Privada',
      'new_private_tab',
    ),
    BrowserOptionItemDef(
      isShieldActive
          ? CupertinoIcons.shield_lefthalf_fill
          : CupertinoIcons.shield,
      'Escudos',
      'show_privacy_shield',
      isHighlighted: isShieldActive,
    ),
  ];

  /// Acciones esenciales de 1 sola línea (sin subtítulos redundantes).
  static List<BrowserOptionItemDef> displayItems({
    required BrowserTabModel tab,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
    bool isMusicMode = false,
    bool isDataSaver = false,
  }) => [
    BrowserOptionItemDef(
      CupertinoIcons.desktopcomputer,
      'Modo escritorio',
      'toggle_desktop_mode',
      isHighlighted: isDesktopMode,
    ),
    if (_isYouTube(tab))
      BrowserOptionItemDef(
        CupertinoIcons.music_note_2,
        'Modo música',
        'toggle_music_mode',
        isHighlighted: isMusicMode,
      ),
    BrowserOptionItemDef(
      CupertinoIcons.bolt_fill,
      'Ahorro de datos',
      'toggle_data_saver',
      isHighlighted: isDataSaver,
    ),
    BrowserOptionItemDef(
      CupertinoIcons.textformat_size,
      'Zoom · ${(tab.zoomLevel * 100).round()} %',
      'show_zoom_sheet',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.sparkles,
      'Resumir con Nano IA',
      'ask_owl_context',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.book,
      'Historial',
      'show_history',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.cloud_download,
      'Descargar audio / vídeo',
      'capture_page_media',
    ),
    const BrowserOptionItemDef(
      CupertinoIcons.arrow_down_circle,
      'Descargas',
      'show_downloads',
    ),
  ];

  /// Las pestañas oficiales de YouTube ofrecen la ruta de reproducción del sitio.
  static bool _isYouTube(BrowserTabModel tab) {
    final uri = Uri.tryParse(tab.url);
    return uri != null && BrowserSystemWebSession.isYouTube(uri);
  }

  /// Herramientas avanzadas, privacidad y utilidades (desplegable sin perder funciones).
  static List<BrowserOptionItemDef> dataItems({
    required String externalAppModeLabel,
    bool isYouTube = false,
    bool isDarkModeWeb = false,
  }) => _buildBrowserDataItems(
    externalAppModeLabel: externalAppModeLabel,
    isYouTube: isYouTube,
    isDarkModeWeb: isDarkModeWeb,
  );
}
