# AUDITORÍA GOD MODE 2026–2027 — PiP (Ventana Chiquita), Diseño de Reproducción y Motor de Audio

**Fecha:** 2026-11-25  
**Módulo:** `nanoMOBILE/flutter_app` (`features/browser`, `features/automation`, `features/desktop`, `core/router`, Android Kotlin `dev.nanoai.mobile`)  
**Metodología:** SLOOP + Clean Architecture + SOLID + Límite estricto `< 200` líneas por archivo.

---

## 1. Resumen Ejecutivo de Causas Raíz Confirmadas y Resueltas

1. **Pausa en ventana chiquita PiP del navegador (P0):**
   - `MainActivityPipCoordinator.kt` emitía `pipModeChanged` y `onUserLeaveHint` sobre `com.nanoai/browser_pip` sin ningún consumidor en Dart.
   - `_togglePip()` ejecutaba `v.requestPictureInPicture()` en Android WebView (API no soportada sin delegado Web PiP), omitía armar `markBackground()`, y al reducirse la ventana a `< 250 dp`, las barras superiores de `m.youtube.com` tapaban el `<video>`, su `IntersectionObserver` disparaba `pause` y `BrowserMediaScript` marcaba `userPaused = true` bloqueando la reanudación.
   - Simultáneamente, `Activity.onPause()` en modo PiP activaba la suspensión de `BrowserThermalGuardNotifier` y el bucle diferido `FLAG_FULLSCREEN` de `MainActivityWindowController`.
   - **Solución:** Se implementó `BrowserSystemPipCoordinator` (Dart), `RemoteAction` y `updatePipState` dinámico en `MainActivityPipCoordinator.kt`, exclusión de modo inmersivo en PiP en `MainActivityWindowController.kt`, guardia PiP en `BrowserThermalGuardNotifier`/`BrowserAudioHandler`, y modo CSS full-bleed `setPipMode`/`preparePip` en `BrowserMediaScript`.

2. **Pausa y bloqueo en ventana chiquita PiP flotante in-app (P0):**
   - `floating_video_overlay.dart` (231 líneas) reducía el iframe de YouTube a `220×106 dp` (por debajo del mínimo oficial `200×200 px` de YouTube IFrame API, provocando auto-pausa), carecía de `baseUrl`/`referrerpolicy` (Error 153), mostraba un placeholder sin lógica para videos locales y no descargaba `about:blank` al cerrar.
   - **Solución:** Se extrajo `ConversationVideoHtmlBuilder` (DRY con `VideoPlayerSheet`) con lienzo virtual escalado `>= 360×204 px`, origen válido `youtube-nocookie.com`, soporte HTML5 real para archivos locales y limpieza determinista de audio.

3. **Errores de diseño de reproducción y colisión con el dock (P0/P1):**
   - `BrowserMediaMiniPlayer` envolvía `SafeArea(top: false)` dentro de un `Material` opaco `#121826`, pintando un bloque sólido de ~175 dp detrás del dock translúcido, sin barra de progreso real, con áreas táctiles de `34×34 dp` e invisible al salir de `/browser`.
   - **Solución:** Rediseño como cápsula flotante Material 3 Expressive con progreso real (`position / duration`), botón directo a PiP, áreas táctiles `40×40 dp`, margen exterior transparente sobre `MediaQuery.paddingOf(context).bottom` y montaje global en `ScaffoldShell`.

4. **Desincronización de velocidad, ausencia de pausa/seek y falta de AudioFocus en notas de voz (P0):**
   - `voice_note_player_card.dart` (301 líneas) simulaba `1.5x`/`2.0x` acelerando únicamente un `Timer` en Dart mientras `MediaPlayer` seguía a `1.0x`, reiniciaba desde `0:00` al pausar y carecía de `AudioFocus` en Android.
   - **Solución:** Se creó `NanoVoiceNotePlayer.kt` (`AudioFocusRequest` transitorio, `PlaybackParams().setSpeed()`, `pause()`, `seekTo()`, `getStatus()`), el puente Clean Architecture `data/media/voice_note_audio_bridge.dart` con exclusión mutua entre tarjetas y la interfaz modular M3 `voice_note_player_card.dart` + `voice_note_player_controls.part.dart`.

---

## 2. Verificación de Calidad (< 200 Líneas y Análisis Estático)

- **Límite `< 200` líneas (`check_200_lines.py`):** 0 violaciones en todos los archivos creados, refactorizados y auditados (`single_browser_instance_lifecycle.part.dart`, `floating_video_overlay.dart`, `conversation_video_sheet.dart`, `voice_note_player_card.dart`, `desktop_pip_view.dart`, `browser_audio_handler.dart`, `browser_media_mini_player.dart` y sus partes).
- **`dart analyze`:** `No issues found!` sobre las 17 librerías y partes afectadas.
- **Skill reutilizable registrada:** `.agents/skills/nano-pip-audio-playback-guard/SKILL.md`.
