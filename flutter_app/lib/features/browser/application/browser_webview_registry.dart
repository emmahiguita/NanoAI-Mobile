import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Registro central del estado nativo de cada pestaña del navegador con gestión LRU.
///
/// - QUÉ HACE: Mantiene vivos los [InAppWebViewKeepAlive] y [InAppWebViewController]
///   para que el WebView no se destruya al cambiar de ruta o pestaña, aplicando una
///   cota máxima de pestañas nativas en RAM (`maxActiveKeepAlives = 8`).
/// - CÓMO FUNCIONA: Mantiene una lista LRU y una caché de capturas de pantalla para
///   mostrar la imagen real de la página en carruseles y paneles sin recargas.
///   Protege contra expulsión y pausa a las pestañas con música o vídeos activos.
/// - POR QUÉ: Da la misma experiencia que una laptop, sin cortes de audio ni OOM (< 175 líneas).
class BrowserWebViewRegistry {
  static const int maxActiveKeepAlives = 8;

  /// Avisa al dueño multimedia antes de liberar una pestaña nativa.
  void Function(String sourceId)? onMediaSourceRemoved;

  /// Consulta si la pestaña tiene audio/video activo en background para evitar congelarla.
  bool Function(String tabId)? isTabMediaActive;

  final Map<String, InAppWebViewKeepAlive> _keepAlives = {};
  final Map<String, InAppWebViewController> _controllers = {};
  final Map<String, Uint8List> _tabScreenshots = {};
  final Set<String> _capturingThumbnails = {};
  final Set<String> _initializedTabs = {};
  final Map<String, Object> _pauseRequests = {};
  final List<String> _lruOrder = [];

  void _touchLru(String tabId) {
    _lruOrder.remove(tabId);
    _lruOrder.add(tabId);
  }

  /// Devuelve o crea el token keep-alive para una pestaña y actualiza su orden LRU.
  InAppWebViewKeepAlive keepAliveFor(String tabId) {
    _touchLru(tabId);
    return _keepAlives.putIfAbsent(tabId, InAppWebViewKeepAlive.new);
  }

  bool isInitialized(String tabId) => _initializedTabs.contains(tabId);

  InAppWebViewController? controllerFor(String tabId) => _controllers[tabId];

  Uint8List? screenshotFor(String tabId) => _tabScreenshots[tabId];

  /// Comparte la captura entre navegación y carrusel, con una sola por pestaña.
  /// Descarta resultados de documentos invalidados o controladores retirados.
  Future<void> captureThumbnail(
    String tabId,
    InAppWebViewController controller, {
    bool Function()? isCurrent,
  }) async {
    if (!identical(_controllers[tabId], controller) ||
        !_capturingThumbnails.add(tabId)) {
      return;
    }
    try {
      final bytes = await controller.takeScreenshot(
        screenshotConfiguration: ScreenshotConfiguration(
          compressFormat: CompressFormat.JPEG,
          quality: 70,
          snapshotWidth: 320,
        ),
      );
      if (bytes != null &&
          identical(_controllers[tabId], controller) &&
          (isCurrent?.call() ?? true)) {
        _tabScreenshots[tabId] = bytes;
      }
    } catch (_) {
      // La vista puede cerrarse antes de que Android termine la captura.
    } finally {
      _capturingThumbnails.remove(tabId);
    }
  }

  /// Registra el controlador nativo al ser creado el WebView y aplica poda LRU.
  void attachController(String tabId, InAppWebViewController controller) {
    _pauseRequests.remove(tabId);
    _initializedTabs.add(tabId);
    _controllers[tabId] = controller;
    _touchLru(tabId);
    unawaited(_evictLeastRecentlyUsedIfNeeded(protectedTabId: tabId));
  }

  /// Expulsa pestañas inactivas que superen la cota máxima, pero NUNCA expulsa
  /// una pestaña que esté reproduciendo audio o música en segundo plano.
  Future<void> _evictLeastRecentlyUsedIfNeeded({
    required String protectedTabId,
  }) async {
    while (_initializedTabs.length > maxActiveKeepAlives &&
        _lruOrder.length > 1) {
      final candidate = _lruOrder.firstWhere(
        (id) =>
            id != protectedTabId &&
            _initializedTabs.contains(id) &&
            !(isTabMediaActive?.call(id) ?? false),
        orElse: () => '',
      );
      if (candidate.isEmpty) break;
      _lruOrder.remove(candidate);
      await removeTab(candidate);
    }
  }

  /// Pausa esta vista, nunca pauseTimers(): en Android detiene TODAS las vistas.
  /// Si la pestaña está reproduciendo sonido o es YouTube/Spotify, NUNCA se pausa.
  Future<void> pauseTab(String tabId) async {
    if (tabId.contains('youtube') || isTabMediaActive?.call(tabId) == true) {
      return;
    }
    final ctrl = _controllers[tabId];
    if (ctrl == null) return;
    final request = Object();
    _pauseRequests[tabId] = request;
    try {
      final url = (await ctrl.getUrl())?.toString().toLowerCase() ?? '';
      if (_pauseRequests[tabId] != request ||
          !identical(_controllers[tabId], ctrl) ||
          url.contains('youtube.com') ||
          url.contains('youtu.be') ||
          url.contains('music.youtube') ||
          url.contains('spotify.com') ||
          url.contains('soundcloud.com')) {
        return;
      }
      final isPlaying = await ctrl.evaluateJavascript(
        source: '''(function(){
          var media = Array.from(document.querySelectorAll('video,audio'));
          return media.some(function(m){ return !m.paused && !m.ended; });
        })();''',
      );
      if (isPlaying == true ||
          isPlaying == null ||
          isTabMediaActive?.call(tabId) == true ||
          _pauseRequests[tabId] != request ||
          !identical(_controllers[tabId], ctrl)) {
        return;
      }
      await ctrl.pause();
    } catch (_) {
      return;
    } finally {
      if (_pauseRequests[tabId] == request) _pauseRequests.remove(tabId);
    }
  }

  /// Invalida una pausa en curso y reanuda únicamente la vista restaurada.
  Future<void> resumeTab(String tabId) async {
    _pauseRequests.remove(tabId);
    _touchLru(tabId);
    try {
      await _controllers[tabId]?.resume();
    } catch (_) {}
  }

  /// Elimina la pestaña y libera su keep-alive nativo y miniatura.
  Future<void> removeTab(String tabId) async {
    onMediaSourceRemoved?.call(tabId);
    _pauseRequests.remove(tabId);
    _controllers.remove(tabId);
    _tabScreenshots.remove(tabId);
    _initializedTabs.remove(tabId);
    _lruOrder.remove(tabId);
    final keepAlive = _keepAlives.remove(tabId);
    if (keepAlive != null) {
      await InAppWebViewController.disposeKeepAlive(keepAlive);
    }
  }

  /// Limpia pestañas cuyo ID ya no existe en el state (evita leaks de memoria).
  void removeMissing(Set<String> liveTabIds) {
    final staleIds = _keepAlives.keys
        .where((id) => !liveTabIds.contains(id))
        .toList(growable: false);
    for (final id in staleIds) {
      unawaited(removeTab(id));
    }
  }

  Future<void> dispose() async {
    _tabScreenshots.clear();
    for (final id in _keepAlives.keys.toList(growable: false)) {
      await removeTab(id);
    }
  }
}

final browserWebViewRegistryProvider = Provider<BrowserWebViewRegistry>((ref) {
  final registry = BrowserWebViewRegistry();
  ref.onDispose(() => unawaited(registry.dispose()));
  return registry;
});
