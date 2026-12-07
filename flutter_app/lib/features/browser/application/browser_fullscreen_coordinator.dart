// browser_fullscreen_coordinator.dart — Coordinador de pantalla completa HTML5 para vídeo web.
//
// QUÉ HACE:
// Gestiona la entrada y salida inmersiva (`SystemUiMode.immersiveSticky` y rotación libre
// horizontal/vertical) cuando un reproductor `<video>` solicita fullscreen nativo en el WebView.
//
// CÓMO FUNCIONA:
// Publica el `tabId` en fullscreen mediante `browserFullscreenVideoTabProvider` para ocultar
// cabeceras sin desmontar el `PlatformView` y restaura siempre el modo `edgeToEdge` al salir.
//
// POR QUÉ EXISTE:
// Permite ver vídeos HTML5 a pantalla completa real sin recortes ni bloqueos de orientación (< 90 líneas).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BrowserFullscreenNotifier extends StateNotifier<String?> {
  BrowserFullscreenNotifier() : super(null);

  /// Activa modo inmersivo y habilita orientación horizontal/vertical para la pestaña [tabId].
  void enter(String tabId) {
    if (state == tabId) return;
    state = tabId;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
        DeviceOrientation.portraitUp,
      ]),
    );
  }

  /// Sale del modo fullscreen si pertenece a [tabId] (o forzadamente si [tabId] es nulo).
  void exit([String? tabId]) {
    if (state == null) return;
    if (tabId != null && state != tabId) return;
    state = null;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(const []));
  }
}

final browserFullscreenVideoTabProvider =
    StateNotifierProvider<BrowserFullscreenNotifier, String?>(
      (ref) => BrowserFullscreenNotifier(),
    );
