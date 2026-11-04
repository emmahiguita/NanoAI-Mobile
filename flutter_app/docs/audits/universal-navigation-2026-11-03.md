# Navegacion universal: correccion visual - 2026-11-03

## Diagnostico confirmado en codigo
- El drawer ignoraba isRight y se anclaba siempre a la izquierda.
- El gesto del shell convertia siempre al lado izquierdo y podia activarse por posicion del puntero sin desplazamiento suficiente.
- Drawer de ancho fijo sin limite inferior ni desplazamiento propio.
- Arrastrar sobre los destinos del drawer podia restaurar la barra accidentalmente.
- El ancho del dock se calculaba con tipografia distinta de la renderizada y minimo de 320.
- Dock autonomo con ancho completo y relleno adicional respecto al shell.
- El modo drawer podia dejar capsulas inferiores vacias o una mini-pildora redundante.
- Cristal y desenfoque duplicados en las superficies de navegacion.

## Cambios
- Geometria compacta compartida: minimo deseado de 280 en vez de 320, sujeto a espacio y escala del texto.
- Carcasa del dock y ventana del drawer reutilizan GlassSurface.
- Seleccion del dock por superficie sin contorno de acento ni halo adicional.
- Drawer anclado al lado elegido, ancho limitado y scroll segun altura disponible.
- Cierre explicito y restauracion inferior; el tirador es la zona que admite el gesto de restauracion.
- Gestos deliberados segun direccion dominante; cancelacion limpia.
- Cierre de teclado al convertir a drawer y limpieza del menu FAB al restaurar barra.
- Dock inferior oculto durante drawer abierto; no se muestra una capsula sin contenido.
- Transiciones de drawer sin rebote y compatibles con movimiento reducido.
- Objetivo tactil minimo de 48 en el activador; etiquetas del dock admiten crecimiento sin elipsis.

## Alcance y limites
Se conservaron destinos, acciones, router, estado de entrada y cambios previos.
No se crearon dependencias, pruebas ni acciones externas.
No se compilo, instalo ni observo el resultado en dispositivo.
No se afirma ausencia total de errores visuales: revisar manualmente texto ampliado,
ventanas estrechas, teclado, ambos lados del drawer y retorno con Back.
La actualizacion de graphify se intento; no produjo resultado antes de interrumpirse.

## Archivos fuente afectados
- lib/core/widgets/navigation/nano_bottom_dock.dart
- lib/core/widgets/navigation/nano_dock_geometry.dart
- lib/core/widgets/navigation/nano_nav_floating_window.dart
- lib/core/widgets/navigation/nano_nav_drawer_content.dart
- lib/core/widgets/navigation/nano_nav_floating_window_header.dart
- lib/core/widgets/navigation/nano_nav_bar_container.dart
- lib/core/widgets/navigation/nano_nav_destinations_dock.dart
- lib/core/widgets/navigation/nano_nav_destination_item.dart
- lib/core/widgets/navigation/nano_drawer_drop_button.dart
- lib/core/widgets/navigation/nano_navigation_panel_gestures.part.dart
- lib/core/widgets/navigation/nano_universal_drawer_overlay.dart
- lib/core/widgets/navigation/nano_standalone_dock_layer.dart
- lib/core/widgets/navigation/nano_nav_mode_provider.dart

## Verificacion final
- Analisis estatico dirigido de componentes y biblioteca propietaria: No issues found.
- Formato aplicado solo a archivos afectados.
- git diff --check dirigido sin errores.
- 13 archivos fuente nuevos o modificados: todos bajo 200 lineas; maximo 164.
- Compilacion, instalacion, pruebas y observacion en dispositivo: no realizadas.
