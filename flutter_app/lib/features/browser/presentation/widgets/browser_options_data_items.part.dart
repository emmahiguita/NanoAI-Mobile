// browser_options_data_items.part.dart — Catálogo de opciones de datos, seguridad y DevTools.
// QUÉ HACE: Define la sección de datos, escudos, conexión TLS, DevTools y caché del menú.
// CÓMO FUNCIONA: Forma parte de `browser_options_items.dart` para cumplir SRP y `< 199` líneas.
// POR QUÉ EXISTE: Mantiene el catálogo de opciones modular y legible sin saturar un solo archivo.

part of 'browser_options_items.dart';

/// Construye las opciones de datos, seguridad TLS, DevTools, historial y caché.
List<BrowserOptionItemDef> _buildBrowserDataItems({
  required String externalAppModeLabel,
  required bool isDataSaver,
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
    CupertinoIcons.lock_shield,
    'Seguridad de la conexión',
    'show_ssl',
    subtitle: 'Certificado HTTPS y estado del sitio',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.antenna_radiowaves_left_right,
    'Inspeccionar servicios y red (DevTools)',
    'inspect_services',
    subtitle: 'Red en vivo, DOM/CSS, Consola, Seguridad/Kali y PC7',
    isHighlighted: true,
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.square_grid_2x2,
    'Centro de plugins (PC7 y DevTools)',
    'open_plugin_center',
    subtitle: 'Activa o revoca Context7 PC7, Inspector y Web',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.globe,
    'Abrir en el navegador del teléfono',
    'open_system_browser',
    subtitle: 'Usa la sesión web de ese navegador',
  ),
  const BrowserOptionItemDef(
    CupertinoIcons.arrow_down_circle,
    'Descargas',
    'show_downloads',
    subtitle: 'Archivos verificados y guardados en Nano',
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
    'Borrar caché del navegador',
    'clear_cache',
    subtitle: 'Libera caché HTTP temporal sin cerrar sesiones',
  ),
];
