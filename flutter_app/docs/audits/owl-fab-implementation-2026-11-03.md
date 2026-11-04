# FAB del buho - 2026-11-03

- Componente universal: NanoFabButton conserva toggleFabMenu y los consumidores existentes.
- Recurso: assets/nano/owl_fab_awake.png, derivado del diseno aprobado de ojos abiertos.
- GlassSurface compartido: sin filtros duplicados ni temporizadores ambientales.
- Pulsacion: escala .95 durante 160 ms, respuesta haptica ligera, realce de cristal.
- Menu abierto: desplazamiento interior sutil, sin crecimiento externo sobre otros destinos.
- Movimiento reducido: escala y desplazamiento desactivados, duracion cero.
- Accesibilidad: area minima 48, foco y activacion por teclado, etiqueta y estado expandido.
- Imagen decodificada al tamano fisico del control para limitar memoria de renderizado.
- Sin parpadeo simulado sobre el bitmap: requiere recursos faciales separados para conservar identidad.

## Compatibilidad encontrada al compilar

El drawer exigia destino no nulo aunque rutas secundarias devuelven null.
Se conserva null en su contenido para no inventar una seleccion.
El compositor pasaba borderColor a GlassSurface, que ya no admite ese parametro.
Se conserva borderWidth cero y se elimina solo el argumento obsoleto.

## Verificacion

Analisis estatico de FAB, drawer y biblioteca de chat: sin incidencias.
Diff revisado sin errores de espacios. No se ejecutaron pruebas ni recorridos de dispositivo.
Graphify no produjo salida; se interrumpio y su actualizacion queda pendiente.

Compilacion fullSideload debug arm64: correcta (155.4 s).
Instalacion con adb install -r -t en OPPO CPH2557: Success, datos conservados.
SHA256 APK: 2E26E22140C5B67C3F93234C48DE08F0BE7C24B39B9C654A37469A262A21C4F4.
Observacion visual en dispositivo: pendiente, sin recorrido autorizado.
