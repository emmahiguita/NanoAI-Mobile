# Cabecera compacta del Centro de Mensajería

La captura muestra una cabecera con subtítulo redundante, dos tarjetas de
conexión siempre expandidas, búsqueda alta y filtros en una franja recortada.

Cambios de presentación:

- `messaging_center_header.dart`: título de 20, estado breve y botones visuales
  de 28 con la zona táctil existente. Conserva volver, PC, permisos y opciones.
  La configuración remota se describe como configuración, no conexión verificada.
- `messaging_connection_controls.dart`: conexiones recogidas por defecto en un
  desplegable persistente. Mantiene el interruptor Web, datos observados y acceso
  al gestor Meta Cloud. El resumen distingue carga, fallo y visibilidad del feed.
- `meta_inbox_shortcut.dart`: una sola fila abre el mismo gestor de líneas, sin
  tres acciones duplicadas ni títulos largos truncados.
- `messaging_apps_bar.dart`: iconos de 18, texto de 12 y filtros sin contornos;
  conserva selección de Personal/Negocio y contadores reales.
- `messaging_filter_chips.dart`: Todos, No leídos y Grupos en Wrap adaptable;
  Contactos, Personal, Negocio y Archivados están en Más con sus contadores y
  selección canónica. No usa altura fija ni recorta texto ampliado.
- `messaging_search_bar.dart` y `nano_search_field.dart`: modo compacto sin borde
  para esta pantalla. Los valores por defecto conservan los otros buscadores.
- `messaging_control_deck.dart`: usa GlassSurface compartido sin marcos ni
  desenfoque duplicado; respeta las preferencias globales.
- `messaging_options_menu.dart`: botón visual alineado con las otras acciones.

Análisis estático de los nueve componentes modificados y su consumidor
`messaging_center_view.dart`: **No issues found!**, salida 0. Fuentes modificadas
por debajo de 200 líneas. Verificados por lectura los estados de conexión,
callbacks, selección de filtros y persistencia del desplegable.

Sin pruebas, compilación, instalación ni observación en dispositivo. No se
cuantifica la reducción de altura ni se afirma cobertura visual sin medirla.
Se lanzó `graphify update .`; su regeneración final seguía en curso al entregar.
