# Menú lateral de referencia

Implementación sobre `NanoNavFloatingWindow`, conservando los callbacks del shell
y las rutas de Nano. Una única superficie GlassSurface sin borde sustituye el
desenfoque y el marco duplicados del panel anterior. Respeta tema, área segura,
teclado, movimiento reducido y desplazamiento del contenido completo.

- `nano_nav_drawer_content.dart`: listado plano y búsqueda de todos los destinos;
  Tienda y Biblioteca abren las secciones existentes de la biblioteca comercial.
- `nano_nav_floating_window_header.dart`: búho real y marca Nano, con cierre y
  restauración del dock conservados.
- `nano_drawer_menu_tile.dart`: iconos de línea, tipografía uniforme, selección
  tonal y chevrons sin tarjetas ni marcos por fila.
- `nano_drawer_search_field.dart`: filtro local sin ejecución de herramientas.
- `nano_drawer_profile.dart`: nombre y correo de la sesión canónica; acceso real
  a cuenta. No se copian nombre, correo, Pro, contadores ni estado conectado de
  la imagen. El destino existente es Escritorio Linux, no una conexión PC probada.

Análisis estático final de los seis componentes: **No issues found!**, salida 0.
Todos tienen menos de 200 líneas. No se crearon ni ejecutaron pruebas, no se
compiló, no se instaló y no se observó el resultado en dispositivo.

La revisión independiente adicional no pudo ejecutarse por límite de uso del
servicio. Se revisaron localmente rutas, callbacks, fuentes de identidad,
desplazamiento y propiedad del estado de búsqueda; esto no sustituye validación
visual ni mediciones en dispositivo.

`graphify update .` completó la extracción AST de 198 archivos, pero no confirmó
la escritura final del grafo antes de interrumpirse. Esa actualización queda
pendiente; no se afirma que el índice refleje todos los cambios finales.
