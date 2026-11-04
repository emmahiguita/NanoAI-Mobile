# Difusion: cierre del buscador y compositor compacto

## Evidencia estatica de la causa
El selector usaba MenuAnchor. La version local del SDK Flutter, raw_menu_anchor.dart:486, cierra menus abiertos si MediaQuery.size cambia. Tambien cierra cuando se desplaza un Scrollable antecesor (_handleScroll, linea 543).
La ventana NanoGlassWindow cambia el MediaQuery del contenido segun el espacio restante al abrirse el teclado. Por tanto, el propio ajuste del teclado puede solicitar el cierre del MenuAnchor del selector.
La secuencia reportada por el usuario coincide con esta ruta de codigo; no se reprodujo en dispositivo durante esta tarea.

## Correccion
- Se reutiliza showNanoAnchoredPopover para destinatarios: ruta independiente y cristal compartido; no hereda el autocierre de RawMenuAnchor.
- El controlador de busqueda y la seleccion siguen perteneciendo a RecipientPickerMenu y no se reemplazan al reajustar la ventana.
- Una apertura activa, liberacion en finally y cierre limitado a la ruta actual evitan duplicar menus o cerrar la ventana inferior.
- Se conservan busqueda real, seleccion multiple, callbacks de adjuntos y despachador de envio.
- Ventana de ancho maximo 420 con una sola superficie GlassSurface, editor embebido compacto y contenido desplazable.
- Un unico menu + agrupa Camara, Fotos, Video, Audio y Archivos; se cierra antes de invocar el proveedor nativo.
- El envio mantiene su accion separada y las condiciones canSend/busy.
- Se retiran el subtitulo de destinatario redundante, los marcos de campo heredados y la fila de iconos comprimida.

## Alcance de comprobacion
Revision de rutas, foco, controladores, cancelacion y referencias en codigo.
Sin pruebas, compilacion, instalacion ni recorrido en dispositivo. El resultado visual y la reproduccion final quedan pendientes.

## Archivos y lineas
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_recipient_bar.dart: 100
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_action_bar.dart: 114
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_composer.dart: 128
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_composer_view.part.dart: 85
- lib/features/automation/presentation/multimedia_composer/nano_multimedia_composer_modal.dart: 113

Graphify pendiente: el comando no produjo resultado y se interrumpio.
