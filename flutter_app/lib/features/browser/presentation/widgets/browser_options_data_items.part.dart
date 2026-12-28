// browser_options_data_items.part.dart — Catálogo de herramientas avanzadas del menú del navegador.
// QUÉ HACE: Expone las utilidades reales secundarias dentro del desplegable `Herramientas`
//   (Modo lectura, Modo oscuro web, PDF, Reabrir pestaña, DevTools, Contraseñas, TLS y caché).
// CÓMO FUNCIONA: Forma parte de `browser_options_items.dart` respetando SRP y `< 199` líneas.
// POR QUÉ EXISTE: Mantiene el menú principal compacto sin ocultar capacidades reales ya construidas.

part of 'browser_options_items.dart';

/// Herramientas secundarias reales dentro del desplegable `Herramientas`.
List<BrowserOptionItemDef> _buildBrowserDataItems({
  required String externalAppModeLabel,
  required bool isYouTube,
  required bool isDarkModeWeb,
}) => [
  const BrowserOptionItemDef(
    CupertinoIcons.doc_text,
    'Modo lectura',
    'reader_mode',
  ),
  BrowserOptionItemDef(
    isDarkModeWeb ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
    'Modo oscuro web',
    'toggle_dark_web',
    isHighlighted: isDarkModeWeb,
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.doc_richtext,
    'Guardar como PDF',
    'print_pdf',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.arrow_uturn_left,
    'Reabrir pestaña cerrada',
    'reopen_closed_tab',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.antenna_radiowaves_left_right,
    'DevTools',
    'inspect_services',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.lock,
    'Contraseñas',
    'show_credentials',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.lock_shield,
    'Seguridad TLS / Certificado',
    'show_ssl',
  ),
  BrowserOptionItemDef(
    CupertinoIcons.arrow_up_right_square,
    'Enlaces a apps · $externalAppModeLabel',
    'cycle_external_app_mode',
  ),
  BrowserOptionItemDef(
    CupertinoIcons.globe,
    isYouTube ? 'Abrir en YouTube' : 'Abrir en navegador',
    isYouTube ? 'open_youtube' : 'open_system_browser',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.trash,
    'Borrar caché',
    'clear_cache',
  ),
];
