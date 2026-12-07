/// Puente oficial de voz para Nano Browser y reproducción YouTube verificada.
///
/// QUÉ HACE: ejecuta `open_nano_browser`, `search_youtube`, `play_video` (por nombre
/// o por índice `#result:<N>`), `pause_video`, `listResults` y `scrollPage` sobre
/// el `InAppWebViewController` activo de Nano Browser.
/// CÓMO FUNCIONA: navega a YouTube oficial, inspecciona/controla el reproductor
/// mediante [NanoYouTubeDomScripts] síncronos compatibles con `evaluateJavascript`.
/// POR QUÉ EXISTE: permite flujo completo estilo Alexa (buscar, leer opciones,
/// hacer scroll y reproducir por número o nombre) dentro de Nano (< 200 líneas, SRP).
library;

import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/router/app_router.dart';
import 'nano_youtube_dom_scripts.dart';

part 'nano_youtube_voice_helpers.part.dart';

/// Puerto inyectado por `browserDomToolHandlerProvider` para desacoplar UI y voz.
typedef BrowserControllerReader = InAppWebViewController? Function();
typedef BrowserOpenTabFn = Future<void> Function(String url);

/// Controlador de navegador y YouTube oficial para el orquestador de voz.
final class NanoYouTubeVoiceBridge {
  NanoYouTubeVoiceBridge._();

  static final NanoYouTubeVoiceBridge instance = NanoYouTubeVoiceBridge._();

  BrowserControllerReader? _controllerReader;
  BrowserOpenTabFn? _openTab;

  /// Registra las fuentes reales del navegador al inicializar los providers.
  void attach({
    required BrowserControllerReader controllerReader,
    required BrowserOpenTabFn openTab,
  }) {
    _controllerReader = controllerReader;
    _openTab = openTab;
  }

  /// Abre Nano Browser en [url] (o en su pantalla principal si es vacía).
  Future<Map<String, dynamic>> openBrowser({String? url}) async {
    final target = (url ?? '').trim();
    try {
      if (target.isNotEmpty && _openTab != null) {
        await _openTab!(target);
      } else {
        AppRouter.router.go(
          target.isEmpty ? '/browser' : '/browser?url=${Uri.encodeComponent(target)}',
        );
      }
      return {
        'ok': true,
        'url': target.isEmpty ? 'nano://browser' : target,
        'message': target.isEmpty ? 'Nano Browser abierto.' : 'Abriendo en Nano Browser.',
      };
    } catch (e) {
      return {'ok': false, 'message': 'No pude abrir Nano Browser: $e'};
    }
  }

  /// Busca [query] en YouTube oficial dentro de Nano Browser sin auto-reproducir.
  Future<Map<String, dynamic>> searchYouTube(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      return {'ok': false, 'message': 'Indica qué deseas buscar en YouTube.'};
    }
    final url = 'https://m.youtube.com/results?search_query=${Uri.encodeComponent(clean)}';
    final opened = await openBrowser(url: url);
    return {
      'ok': opened['ok'] == true,
      'query': clean,
      'url': url,
      'message': opened['ok'] == true
          ? 'Buscando "$clean" en YouTube. Puedes decir "lee los resultados" o "pon la primera".'
          : 'No pude abrir YouTube en Nano Browser.',
    };
  }

  /// Busca [query] o selecciona `#result:<N>` de los resultados visibles y reproduce.
  Future<Map<String, dynamic>> playVideo({String? query}) async {
    final cleanQuery = (query ?? '').trim();
    final resultIndex = _parseResultIndex(cleanQuery);
    if (resultIndex == null && cleanQuery.isNotEmpty) {
      await searchYouTube(cleanQuery);
    }
    final ctrl = await _waitForController();
    if (ctrl == null) {
      return {
        'ok': false,
        'playerState': 'unavailable',
        'message': 'No hay una pestaña activa en Nano Browser.',
      };
    }

    if (resultIndex != null || cleanQuery.isNotEmpty) {
      await _openResultAt(ctrl, resultIndex ?? 1);
    }
    final state = await _waitAndPlayVideo(ctrl);
    final playerState = (state['state'] ?? 'unknown').toString();
    final title = (state['title'] ?? '').toString();
    final msg = switch (playerState) {
      'playing' => title.isNotEmpty
          ? 'Reproduciendo $title en Nano Browser.'
          : 'Reproduciendo en YouTube dentro de Nano Browser.',
      'autoplay_blocked' =>
        'YouTube cargó el video pero bloqueó el autoplay; toca Play en pantalla.',
      _ => 'No encontré un reproductor de video activo en esta pestaña.',
    };
    return {
      'ok': playerState == 'playing',
      'playerState': playerState,
      'title': title,
      'message': msg,
    };
  }

  /// Lista los primeros 5 resultados visibles en YouTube para lectura por voz.
  Future<Map<String, dynamic>> listResults() async {
    final ctrl = await _waitForController();
    if (ctrl == null) {
      return {'ok': false, 'message': 'No hay una pestaña activa en Nano Browser.'};
    }
    final res = await _evalPlayer(ctrl, NanoYouTubeDomScripts.listVisibleResultsScript);
    final rawItems = res['items'];
    final items = rawItems is List ? rawItems.map((e) => e.toString()).toList() : const <String>[];
    if (items.isEmpty) {
      return {
        'ok': false,
        'items': const <String>[],
        'message': 'No veo resultados de YouTube en pantalla todavía.',
      };
    }
    final spoken = [
      for (var i = 0; i < items.length; i++) '${i + 1}. ${items[i]}',
    ].join('. ');
    return {
      'ok': true,
      'items': items,
      'message': 'Resultados en YouTube: $spoken. Dime cuál quieres poner.',
    };
  }

  /// Desplaza verticalmente la página activa en Nano Browser.
  Future<Map<String, dynamic>> scrollPage({required bool down}) async {
    final ctrl = await _waitForController();
    if (ctrl == null) {
      return {'ok': false, 'message': 'No hay una pestaña activa en Nano Browser.'};
    }
    await _evalPlayer(ctrl, NanoYouTubeDomScripts.scrollScript(down: down));
    return {
      'ok': true,
      'message': down ? 'Deslizando hacia abajo en Nano Browser.' : 'Subiendo en Nano Browser.',
    };
  }

  /// Pausa la reproducción activa en Nano Browser y confirma estado `paused`.
  Future<Map<String, dynamic>> pauseVideo() async {
    final ctrl = await _waitForController();
    if (ctrl == null) {
      return {
        'ok': false,
        'playerState': 'unavailable',
        'message': 'No hay una pestaña activa en Nano Browser.',
      };
    }
    const js = r'''
      (() => {
        const video = document.querySelector('#movie_player video, video');
        if (!video) return JSON.stringify({ state: 'no_video' });
        if (window.__nanoMediaBridge?.command) {
          try { window.__nanoMediaBridge.command('pause'); } catch (_) {}
        }
        video.pause();
        return JSON.stringify({ state: video.paused ? 'paused' : 'playing' });
      })();
    ''';
    final state = await _evalPlayer(ctrl, js);
    final playerState = (state['state'] ?? 'unknown').toString();
    return {
      'ok': playerState == 'paused',
      'playerState': playerState,
      'message': playerState == 'paused'
          ? 'Reproducción pausada.'
          : 'No había ningún video reproduciéndose en Nano Browser.',
    };
  }
}
