import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/performance/nano_device_performance_tier.dart';
import 'browser_thumbnail_validator.dart';

part 'browser_webview_registry_power.part.dart';

/// Registro central del estado nativo de cada pestaña con gestión LRU y energía (< 200 líneas).
/// Mantiene vivos keepAlives, controladores y miniaturas válidas sin cortes de audio.
class BrowserWebViewRegistry {
  static const int maxActiveKeepAlives = 8;

  /// Avisa al dueño multimedia antes de liberar una pestaña nativa.
  void Function(String sourceId)? onMediaSourceRemoved;

  /// Consulta si la pestaña tiene audio/video activo en background para evitar congelarla.
  bool Function(String tabId)? isTabMediaActive;

  /// Resuelve la URL actual de la pestaña para distinguir mensajería en tiempo real.
  String? Function(String tabId)? tabUrlFor;

  final Map<String, InAppWebViewKeepAlive> _keepAlives = {};
  final Map<String, InAppWebViewController> _controllers = {};
  final Map<String, Uint8List> _tabScreenshots = {};
  /// Notifica a carruseles y vistas previas cuando termina una captura nueva.
  final ValueNotifier<int> thumbnailRevision = ValueNotifier<int>(0);
  final Set<String> _capturingThumbnails = {};
  final Set<String> _initializedTabs = {};
  final Set<String> _pausedTabs = {};
  final Set<String> _evictedTabs = {};
  final Map<String, List<VoidCallback>> _evictionListeners = {};
  final Map<String, Object> _pauseRequests = {};
  final List<String> _lruOrder = [];
  int _activeKeepAliveLimit = maxActiveKeepAlives;
  bool _disposed = false;

  int get pausedTabCount => _pausedTabs.length;
  bool isEvicted(String tabId) => _evictedTabs.contains(tabId);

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
      final tier = NanoDevicePerformanceTier.instance;
      final bytes = await controller.takeScreenshot(
        screenshotConfiguration: ScreenshotConfiguration(
          compressFormat: CompressFormat.JPEG,
          quality: tier.isLowRam ? 70 : 80,
          snapshotWidth: tier.browserThumbnailWidth,
        ),
      );
      if (bytes != null &&
          identical(_controllers[tabId], controller) &&
          (isCurrent?.call() ?? true) &&
          await BrowserThumbnailValidator.isUsable(bytes) &&
          !_disposed &&
          identical(_controllers[tabId], controller) &&
          (isCurrent?.call() ?? true)) {
        _tabScreenshots.remove(tabId);
        _tabScreenshots[tabId] = bytes;
        while (_tabScreenshots.length > tier.maxCachedTabThumbnails) {
          _tabScreenshots.remove(_tabScreenshots.keys.first);
        }
        thumbnailRevision.value++;
      }
    } catch (_) {
      // La vista puede cerrarse antes de que Android termine la captura.
    } finally {
      _capturingThumbnails.remove(tabId);
    }
  }

  /// Registra el controlador nativo al ser creado el WebView y aplica poda LRU.
  void attachController(
    String tabId,
    InAppWebViewController controller, {
    String? activeTabId,
  }) {
    if (identical(_controllers[tabId], controller)) return;
    _pauseRequests.remove(tabId);
    _pausedTabs.remove(tabId);
    _evictedTabs.remove(tabId);
    _initializedTabs.add(tabId);
    _controllers[tabId] = controller;
    _touchLru(tabId);
    unawaited(_evictLeastRecentlyUsedIfNeeded(
      protectedTabId: activeTabId ?? tabId,
      attachingTabId: tabId,
    ));
  }

  /// Pausa el motor WebView de forma segura protegiendo audio activo y mensajería.
  Future<void> pauseTab(
    String tabId, {
    bool allowPauseLiveMessaging = false,
  }) async {
    await _pauseTabInternal(
      tabId,
      allowPauseLiveMessaging: allowPauseLiveMessaging,
    );
  }

  /// Limpia la marca de pausa y reanuda únicamente la vista restaurada.
  Future<void> resumeTab(String tabId) async {
    _pauseRequests.remove(tabId);
    _pausedTabs.remove(tabId);
    final controller = _controllers[tabId];
    if (controller == null) return;
    _touchLru(tabId);
    try {
      await controller.resume();
    } catch (_) {}
  }

  /// Elimina la pestaña y libera su keep-alive nativo y miniatura.
  Future<void> removeTab(String tabId) async {
    onMediaSourceRemoved?.call(tabId);
    _pauseRequests.remove(tabId);
    _pausedTabs.remove(tabId);
    _controllers.remove(tabId);
    _tabScreenshots.remove(tabId);
    _initializedTabs.remove(tabId);
    _lruOrder.remove(tabId);
    final keepAlive = _keepAlives.remove(tabId);
    if (keepAlive != null) {
      try {
        await InAppWebViewController.disposeKeepAlive(keepAlive);
      } catch (error) {
        debugPrint('Nano Browser: no se pudo liberar el WebView (${error.runtimeType}).');
      }
    }
  }

  /// Limpia pestañas cuyo ID ya no existe en el state (evita leaks de memoria).
  void removeMissing(Set<String> liveTabIds) {
    _evictedTabs.removeWhere((id) => !liveTabIds.contains(id));
    final staleIds = _keepAlives.keys
        .where((id) => !liveTabIds.contains(id))
        .toList(growable: false);
    for (final id in staleIds) {
      unawaited(removeTab(id));
    }
  }

  /// Libera miniaturas en RAM ante presión de memoria del SO (4 GB RAM).
  void trimMemory() {
    if (_tabScreenshots.isEmpty) return;
    _tabScreenshots.clear();
    thumbnailRevision.value++;
  }

  /// Descarta capturas pendientes y libera todos los tokens nativos del proveedor.
  Future<void> dispose() async {
    _disposed = true;
    thumbnailRevision.dispose();
    _capturingThumbnails.clear();
    _evictedTabs.clear();
    _evictionListeners.clear();
    await Future.wait(_keepAlives.keys.toList().map(removeTab));
  }
}

final browserWebViewRegistryProvider = Provider<BrowserWebViewRegistry>((ref) {
  final registry = BrowserWebViewRegistry();
  ref.onDispose(() => unawaited(registry.dispose()));
  return registry;
});
