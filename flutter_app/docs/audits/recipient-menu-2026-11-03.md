# Menu de destinatarios y navegacion flotante

## Causa
MenuAnchor era desplazado manualmente a la parte superior mediante coordenadas globales y un ancho asumido de 335. El selector imponia 335 x 360 y el campo recibia un segundo borde del tema. Los destinatarios seleccionados generaban chips adicionales encima del editor.

## Correccion
- MenuAnchor resuelve su posicion junto al activador sin coordenadas globales.
- Ancho maximo 280 y alto maximo 320, limitado por espacio seguro y teclado.
- Resumen de destinatarios en un unico boton, conservando seleccion multiple y callbacks existentes.
- Busqueda mediante NanoSearchField y una sola superficie de menu.
- Cierre mediante Listo, pulsacion exterior o comportamiento Back de MenuAnchor.
- Pulsacion exterior consumida para evitar activar accidentalmente el contenido inferior.
- Seleccionar/desmarcar todos refleja la seleccion del filtro actual, no el total seleccionado de otros filtros.
- Dock del shell y dock autonomo comparten separacion flotante: 12 en vertical y 8 en horizontal sobre el area segura.
- Preparar destinatarios no envia mensajes ni abre aplicaciones.

## Verificacion
Analisis estatico dirigido: No issues found.
git diff --check: sin errores.
Seis archivos fuente modificados, todos menores de 200 lineas; maximo 186.
No se compilo, instalo, ejecutaron pruebas ni observo el resultado en dispositivo.
La version instalada no se ha actualizado con estos cambios.

## Archivos
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_recipient_bar.dart
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_contact_picker_sheet.dart
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_contact_picker_header.part.dart
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_contact_picker_search.part.dart
- lib/core/widgets/navigation/nano_bottom_dock_layer.dart
- lib/core/widgets/navigation/nano_standalone_dock_layer.dart

Actualizacion de graphify pendiente: el comando no produjo resultado y se interrumpio.
