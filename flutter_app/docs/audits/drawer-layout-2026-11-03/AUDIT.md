# Drawer y FAB — corrección de fuente, 3 de noviembre de 2026

## Diagnóstico

- El FAB usaba owl_fab_awake.png a 88% de su diámetro; el drawer usaba
  nano_owl.png a 30 dp dentro de otro cristal. No compartían apariencia.
- El botón fijo quedaba sobre la cabecera desplazable. Al hacer scroll, la
  reserva horizontal de 48 dp dejaba de proteger el buscador y las filas.
- La página recibía Padding superior pero MediaQuery mantenía el tamaño completo.
  Las vistas que calculaban alto con MediaQuery trabajaban con espacio inexistente.
- Ancho y alto del panel dependían del tamaño de pantalla en vez de las restricciones.
- El lado físico del control podía diferir de start/end de Material en idiomas RTL.

## Edición

- NanoNavigationOwlFace proporciona el mismo recurso, proporción y cristal sin
  bordes para el FAB y el drawer. Se conservan sus acciones diferenciadas.
- NanoDrawerLayout centraliza botón de 48 dp, franja de 64 dp más área segura,
  márgenes, ancho y altura disponibles, incluidos los insets del teclado.
- El panel empieza debajo de la franja. Su contenido completo hace scroll sin
  pasar bajo el botón. Se elimina el hueco lateral artificial de la cabecera.
- El gesto descendente sigue restaurando la barra; ya no traslada visualmente
  el botón sobre el contenido mientras se arrastra.
- NanoDrawerContentInset reserva la misma franja y ajusta tamaño, padding y
  viewPadding de MediaQuery para las páginas, sin descontar dos veces el área superior.
- La política de rutas de autenticación es compartida por reserva y overlay.
- DrawerController conserva apertura/cierre, foco y gestos; start/end respeta
  el lado físico seleccionado también con dirección RTL.

## Archivos

En lib/core/widgets/navigation:
nano_navigation_owl_face.dart, nano_drawer_layout.dart,
nano_drawer_content_inset.dart, nano_fab_button.dart, nano_drawer_drop_button.dart,
nano_nav_floating_window.dart, nano_nav_floating_window_header.dart,
nano_universal_drawer_overlay.dart, nano_universal_drawer_surface.dart,
nano_material_drawer_host.dart.

## Límite de comprobación

Solo edición y revisión por lectura de fuente. Se comprobó la existencia del
recurso de imagen y que los archivos afectados permanecen bajo 200 líneas.
No se compila, analiza con Dart, instala ni ejecuta pruebas o acciones del teléfono.
No hay evidencia visual del resultado instalado ni garantía de ausencia de bugs.
Pendiente verificar la interacción real con teclado, fuente grande, rotación,
ventanas pequeñas, idiomas RTL y ambos lados del drawer cuando se autorice.

Revisión independiente por lectura: sin defectos confirmados en la geometría y
los contratos revisados. No constituye validación en ejecución.
