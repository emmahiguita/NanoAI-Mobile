# Colision entre drawer, encabezado y barra inferior

## Causa confirmada en codigo
Cerrar el menu del drawer solo cambiaba isDrawerOpen: el modo seguia siendo drawer.
Por eso la barra inferior ocultaba los destinos mientras podia conservar el editor,
y el activador superior del drawer se dibujaba encima del encabezado de Negocios.
Los arrastres de la barra tambien podian cambiar ese modo sin una accion de menu.

## Correccion
- Drawer cerrado equivale a navegacion inferior, incluso ante un estado antiguo inconsistente.
- Cerrar o seleccionar un destino del drawer restaura la barra inferior completa.
- El activador superior se retira: no hay un segundo control sobre el titulo.
- El drawer se abre explicitamente desde Navegacion en el menu FAB.
- Arrastrar ya no transforma, minimiza ni desplaza la barra sobre el contenido.
- Las solicitudes antiguas de minimizacion conservan la barra completa.
- Se conservan router, destinos, FAB, editor, callbacks y geometria flotante compartida.
- El drawer abierto mantiene su scrim y cierre propio; no se superponen dos navegaciones activas.

## Limites
Los menus modales y el teclado conservan sus politicas de interaccion existentes.
No se compilo, instalo ni observo el cambio en dispositivo. No se ejecutaron pruebas.
Las capturas no prueban que la version instalada coincida con estos archivos.

## Archivos y lineas
- lib/core/widgets/navigation/nano_nav_mode_provider.dart: 140
- lib/core/widgets/navigation/nano_navigation_panel_gestures.part.dart: 17
- lib/core/widgets/navigation/nano_standalone_dock_layer.dart: 151
- lib/core/widgets/navigation/nano_universal_drawer_overlay.dart: 151
- lib/core/widgets/navigation/nano_nav_floating_window.dart: 123
- lib/core/widgets/navigation/nano_fab_menu_items_list.dart: 167
- lib/core/widgets/navigation/nano_bottom_dock.dart: 152

## Verificacion
Analisis estatico dirigido: No issues found.
git diff --check: sin errores.
Siete archivos fuente afectados, todos menores de 200 lineas.
Graphify pendiente: no produjo resultado y se interrumpio.
