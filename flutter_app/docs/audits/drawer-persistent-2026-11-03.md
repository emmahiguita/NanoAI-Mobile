# Drawer persistente con control Material

## Contrato final

El modo de navegación y la visibilidad del panel son estados independientes.

| Acción | Resultado |
| --- | --- |
| Gesto horizontal sobre barra | Entra al modo drawer |
| Tocar el búho oficial | Alterna apertura y cierre del panel |
| Tocar fondo, gesto lateral o Atrás | Cierra el panel y conserva modo drawer |
| Elegir destino o cambiar de ruta | Cierra paneles transitorios y conserva modo |
| Arrastrar el búho oficial hacia abajo | Restaura la barra inferior |

La acción accesible del mismo botón ofrece restauración equivalente al gesto.
La permanencia descrita es entre pantallas durante la sesión; no se añadió
persistencia nueva de preferencias al reiniciar el proceso.

## Implementación

- `nano_nav_mode_provider.dart`: separa modo drawer de panel abierto; un FAB
  programático no cambia el modo elegido. Cerrar no convierte a barra.
- `nano_universal_drawer_lifecycle.dart` y `nano_navigation_back_handler.dart`:
  conservan modo al navegar y consumen Atrás solo mientras el panel está abierto.
- `nano_material_drawer_host.dart`: usa DrawerController de Flutter para
  animación lateral, cierre, scrim y gestos. Sincroniza una sola petición
  post-frame y evita reiniciar el arrastre por un eco de estado.
- El host gestiona foco explícito porque el overlay está fuera de ModalRoute:
  recorrido cerrado, foco al abrir, liberación al cerrar y dispose del nodo.
- `nano_universal_drawer_surface.dart`: un único botón estable sobre el panel.
  No se desmonta el controlador al empezar el cierre.
- `nano_drawer_drop_button.dart`: asset real `assets/nano/nano_owl.png`, objetivo
  de 48 dp y gesto vertical de restauración. No cambia de posición al abrir.
- Panel/cabecera: cristal compartido sin marco, ancho acotado, tipografía que
  puede envolver, scroll ante teclado y sin tirador que cambie de modo.
- La reserva superior se pinta con el color del tema: evita el fondo negro
  descubierto durante la primera comprobación. No se reserva en autenticación.

Referencias consultadas: [Material 3](https://m3.material.io/components/navigation-drawer/overview)
y [Drawer de Flutter](https://api.flutter.dev/flutter/material/Drawer-class.html).
La página M3 requiere JavaScript; los contratos concretos del controlador se
contrastaron además con la documentación y el SDK Flutter local.

## Comprobaciones

- Análisis estático de `lib/core/widgets/navigation`: sin incidencias, salida 0.
- Revisión independiente: corrigió el foco del host; lectura posterior sin
  nuevos hallazgos. No equivale a prueba de teclado o dispositivo.
- Archivos fuente afectados: entre 42 y 174 líneas, sin comprimir código.
- APK fullSideload debug compilado e instalado mediante actualización `-r`, sin
  borrar datos. SHA-256 final:
  `0AD05435EE306A1A075023F3C57EB115D280BF7079958FAD48BB89B068C0FEAE`.
- Dispositivo: OPPO CPH2557, Android 15, serial `VGL7MVFMDYQG8T55`.

ARTEMIS pudo observar capturas y jerarquía con su auxiliar de accesibilidad.
Su ejecución Pro recibió 503; Flash agotó una llamada de modelo de 180 segundos
sin registrar acciones verificables. Las acciones puntuales de comprobación se
realizaron por ADB con posiciones observadas, sin enviar mensajes ni tocar
interruptores de conexión.

La última pasada instalada coincidió con interacción del usuario, confirmada
por él. Esas capturas no demuestran el resultado aislado de cada toque.
Verificación final en vivo pendiente de disponer del teléfono sin interacción
simultánea; no se declara ausencia total de errores.

La regeneración del grafo auxiliar continúa en curso; no se afirma que su índice
refleje todas las últimas modificaciones.
