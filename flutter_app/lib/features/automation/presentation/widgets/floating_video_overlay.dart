// floating_video_overlay.dart — Controlador del reproductor PiP flotante in-app sin auto-pausa.
//
// QUÉ HACE:
// Administra el ciclo de vida del `OverlayEntry` raíz para reproducir videos de YouTube, streams
// HTTP y clips locales en ventana chiquita flotante mientras el usuario navega por Nano.
//
// CÓMO FUNCIONA:
// - Delega el widget arrastrable en `floating_video_overlay_widget.part.dart` y el HTML/Embed en
//   [ConversationVideoHtmlBuilder], garantizando un viewport virtual >= 204 px para que YouTube no pause.
// - Descarga determinísticamente el audio (`about:blank`) en [hide] antes de retirar el overlay.
//
// POR QUÉ EXISTE:
// Separa la orquestación de `OverlayEntry` del widget visual (SRP) manteniéndose < 199 líneas.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/features/browser/infrastructure/browser_universal_shield_adapter.dart';

import 'conversation_inapp_player.dart';
import 'conversation_video_html_builder.dart';

part 'floating_video_overlay_widget.part.dart';

/// Controlador singleton del reproductor de video en ventana flotante in-app (PiP).
class FloatingVideoController {
  static final FloatingVideoController instance = FloatingVideoController._();
  FloatingVideoController._();

  OverlayEntry? _entry;
  InAppWebViewController? _webController;
  String? _currentUrl;
  String? _currentTitle;
  String? _currentYouTubeId;

  bool get isPlaying => _entry != null;
  String? get currentUrl => _currentUrl;
  String? get currentTitle => _currentTitle;
  String? get currentYouTubeId => _currentYouTubeId;

  /// Abre o actualiza la ventana flotante de video sobre el `Overlay` raíz.
  void show(
    BuildContext context, {
    required String videoUrl,
    String? title,
    String? youTubeId,
  }) {
    _currentUrl = videoUrl;
    _currentTitle = title ?? 'Reproduciendo video';
    _currentYouTubeId = youTubeId;

    if (_entry != null) {
      _entry!.markNeedsBuild();
      return;
    }
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (overlayState == null) return;

    _entry = OverlayEntry(
      builder: (ctx) => _FloatingVideoOverlayWidget(
        videoUrl: _currentUrl!,
        title: _currentTitle!,
        youTubeId: _currentYouTubeId,
        onControllerReady: (c) => _webController = c,
        onExpandModal: () {
          final url = _currentUrl;
          final t = _currentTitle;
          final yt = _currentYouTubeId;
          hide();
          if (url != null && ctx.mounted) {
            ConversationInAppPlayer.showVideoPlayer(
              ctx,
              urlOrPath: url,
              title: t,
              youTubeId: yt,
              floating: false,
            );
          }
        },
        onClose: hide,
      ),
    );
    overlayState.insert(_entry!);
  }

  /// Detiene cualquier pista activa y retira de forma determinista el `OverlayEntry`.
  void hide() {
    final ctrl = _webController;
    _webController = null;
    if (ctrl != null) {
      unawaited(
        ctrl.loadUrl(urlRequest: URLRequest(url: WebUri('about:blank'))).catchError((_) {}),
      );
    }
    _entry?.remove();
    _entry = null;
    _currentUrl = null;
    _currentTitle = null;
    _currentYouTubeId = null;
  }
}
