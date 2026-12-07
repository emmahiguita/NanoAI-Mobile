# Corrección del audio publicitario en YouTube

Fecha: 10 de noviembre de 2026. Dispositivo: OPPO CPH2557, Android.

## Fallo observado

Los tres scripts estaban instalados. Durante el cambio de vídeo aparecieron
anuncios consecutivos de 15 y 147 segundos antes del contenido de 260 segundos.
El controlador v4 activó muted al principio, pero YouTube lo puso de nuevo en
false mientras __nanoAdMuted seguía siendo true. Por esa marca, Nano ya no
reaplicaba el silencio; también permanecía playbackRate=16 durante la tanda.

El reproductor conservaba playerAds, adSlots y adBreakHeartbeatParams aunque las
variables globales iniciales ya se habían limpiado. Faltaban rutas de entrada
por JSON.parse y Response.json.

## Cambios

- browser_youtube_ad_audio_guard.dart mantiene muted y volumen cero durante el
  anuncio, incluso ante escrituras posteriores del reproductor. Restaura los
  ajustes previos y libera nodos publicitarios retirados del documento.
- browser_adblock_yt_skipper.dart v5 elimina la aceleración forzada. Intenta
  botones/API de salto y adelanta únicamente el medio identificado como anuncio,
  con metadatos suficientes y duración distinta del contenido principal.
- browser_adblock_network_interceptor.dart limpia las dos rutas JSON adicionales
  y los objetos anidados, con límites de recorrido y protección frente a ciclos.
- Los recursos se suspenden al salir de la página y se recrean al restaurarla.

## Evidencia de entrega

- Análisis Dart: sin incidencias en los cuatro archivos afectados.
- Sintaxis JavaScript: correcta, tanto con ahorro de datos como sin él.
- Revisión independiente: corregidos cuatro hallazgos de restauración, señales
  de anuncio, seguridad del salto y liberación de medios retirados.
- Compilación Android fullSideload arm64: correcta.
- Instalación sobre la app existente: Success; actualización confirmada.
- Observación posterior: v5 y ambos hooks JSON activos; nueve estados capturados
  durante cambios de vídeo, sin estados de anuncio audibles.
- Estado final: contenido reproduciéndose, readyState=4, muted=false, volumen
  0.6353, velocidad 1 y ningún campo publicitario de los cuatro inspeccionados.
- En esta ejecución no entraron tandas después de la limpieza JSON. No se afirma
  haber observado el salto de respaldo sobre un anuncio nuevo tras actualizar.

Registros locales: build/adblock-verification/youtube-observation-before.json,
youtube-v5-device-evidence.json y youtube-v5-installed-build.log. Se retiraron
los observadores diagnósticos y las conexiones de depuración temporales.

No se crearon pruebas automatizadas ni benchmarks. Esta observación acotada no
garantiza bloquear todos los anuncios ante cambios futuros de YouTube. iOS no
se ejecutó en esta intervención.
