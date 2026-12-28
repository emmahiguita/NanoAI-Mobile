import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/performance/nano_device_performance_tier.dart';
import '../infrastructure/browser_site_shredder.dart';
import 'browser_thumbnail_validator.dart';

part 'browser_webview_registry_power.part.dart';
part 'browser_webview_registry_thumbnails.part.dart';

/// Registro central del estado nativo de cada pestaña con gestión LRU y energía (< 200 líneas).
/// Mantiene vivos keepAlives, controladores y miniaturas válidas sin cortes de audio.
class BrowserWebViewRegistry {
  static const int maxActiveKeepAlives = 4; // Tope térmico/OOM (~480–800 MB máx).

  /// Avisa al dueño multimedia antes de liberar una pestaña nativa.
  void Function(String sourceId)? onMediaSourceRemoved;

  /// Consulta si la pestaña tiene audio/video activo en background para evitar congelarla.
  bool Function(String tabId)? isTabMediaActive;

  /// Resuelve la URL actual de la pestaña para distinguir mensajería en tiempo real.
  String? Function(String tabId)? tabUrlFor;

  final Map<String, InAppWebViewKeepAlive> _keepAlives = {};
  final Map<String, InAppWebViewController> _controllers = {};
  final Map<String, Uint8List> _tabScreenshots = {};
  final Map<String, ValueNotifier<double>> _tabProgress = {};
  final ValueNotifier<int> thumbnailRevision = ValueNotifier<int>(0);
  final Set<String> _capturingThumbnails = {};
  final Set<String> _initializedTabs = {};
  final Set<String> _pausedTabs = {};
  /// Pestañas suspendidas por la política (no por el usuario); solo estas se
  /// reanudan automáticamente al dejar de necesitar la suspensión.
  final Set<String> _policyPausedTabs = {};
  final Set<String> _evictedTabs = {};
  final Map<String, List<VoidCallback>> _evictionListeners = {};
  final Map<String, Object> _pauseRequests = {};
  final Map<String, String> _tabProfiles = {};
  final List<String> _lruOrder = [];
  int _activeKeepAliveLimit = maxActiveKeepAlives;
  bool _disposed = false;

  int get pausedTabCount => _pausedTabs.length;
  bool isEvicted(String tabId) => _evictedTabs.contains(tabId);

  void _touchLru(String tabId) {
    _lruOrder.remove(tabId);
    _lruOrder.add(tabId);
  }

  /// Token keep-alive (nulo en escritorio; WebView2 falla con WebMessageChannel).
  InAppWebViewKeepAlive? keepAliveFor(String tabId) {
    _touchLru(tabId);
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      return null;
    }
    return _keepAlives.putIfAbsent(tabId, InAppWebViewKeepAlive.new);
  }

  bool isInitialized(String tabId) => _initializedTabs.contains(tabId);

  InAppWebViewController? controllerFor(String tabId) => _controllers[tabId];

  Uint8List? screenshotFor(String tabId) => _tabScreenshots[tabId];

  /// Registra el controlador nativo al ser creado el WebView y aplica poda LRU.
  void attachController(String tabId, InAppWebViewController controller, {String? activeTabId, String? profileId}) {
    if (profileId != null && profileId != 'default') _tabProfiles[tabId] = profileId;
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

  /// Reanuda únicamente si la pestaña estaba pausada, evitando IPC sobre audio activo.
  Future<void> resumeIfPaused(String tabId) =>
      _pausedTabs.contains(tabId) ? resumeTab(tabId) : Future.value();

  /// Limpia la marca de pausa y reanuda únicamente la vista restaurada.
  /// No toca el multimedia de otras pestañas: la música de fondo del usuario
  /// debe sobrevivir al cambio de pestaña (comportamiento de navegador real).
  Future<void> resumeTab(String tabId) async {
    _pauseRequests.remove(tabId);
    _pausedTabs.remove(tabId);
    _policyPausedTabs.remove(tabId);
    final controller = _controllers[tabId];
    if (controller == null) return;
    _touchLru(tabId);
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) return;
    try {
      await controller.resume();
    } catch (_) {}
  }

  Future<void> removeTab(String tabId, {bool? hasIsolatedProfile, String? profileId}) async {
    onMediaSourceRemoved?.call(tabId);
    _pauseRequests.remove(tabId);
    _pausedTabs.remove(tabId);
    _policyPausedTabs.remove(tabId);
    final ctrl = _controllers.remove(tabId);
    _tabScreenshots.remove(tabId);
    _tabProgress.remove(tabId)?.dispose();
    _initializedTabs.remove(tabId);
    _lruOrder.remove(tabId);
    final keepAlive = _keepAlives.remove(tabId);
    final effectiveProfile = profileId ?? _tabProfiles.remove(tabId) ?? 'default';
    final isolated = hasIsolatedProfile ?? (effectiveProfile != 'default');
    await BrowserSiteShredder.shredIfAutoEnabled(ctrl, hasIsolatedProfile: isolated, profileId: effectiveProfile);
    // En escritorio detiene audio/video y limpia el documento antes de soltar WebView2.
    if (ctrl != null && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      try {
        await ctrl.evaluateJavascript(source: "try{document.querySelectorAll('video,audio').forEach(function(m){m.pause();m.muted=true;m.src='';});}catch(_){}");
        await ctrl.loadUrl(urlRequest: URLRequest(url: WebUri('about:blank')));
      } catch (_) {}
    }
    if (keepAlive != null) {
      try {
        await InAppWebViewController.disposeKeepAlive(keepAlive);
      } catch (error) {
        debugPrint('Nano Browser: no se pudo liberar el WebView (${error.runtimeType}).');
      }
    }
  }

  /// Limpia pestañas cuyo ID ya no existe en el state (evita leaks en móvil y escritorio).
  void removeMissing(Set<String> liveTabIds) {
    if (_disposed) return;
    _evictedTabs.removeWhere((id) => !liveTabIds.contains(id));
    final tracked = <String>{
      ..._keepAlives.keys,
      ..._controllers.keys,
      ..._initializedTabs,
      ..._tabProgress.keys,
      ..._tabScreenshots.keys,
    };
    final staleIds = tracked
        .where((id) => !liveTabIds.contains(id))
        .toList(growable: false);
    for (final id in staleIds) {
      unawaited(removeTab(id));
    }
  }

  /// Libera miniaturas y renderers inactivos en RAM ante presión de memoria del SO (sin cortar audio).
  void trimMemory({String? activeTabId}) {
    if (_disposed) return;
    if (_tabScreenshots.isNotEmpty) {
      _tabScreenshots.clear();
      thumbnailRevision.value++;
    }
    unawaited(applyPowerPolicy(activeTabId: activeTabId, maxKeepAlives: 1, pauseInactive: true, allowPauseLiveMessaging: true));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    thumbnailRevision.dispose();
    _capturingThumbnails.clear();
    _evictedTabs.clear();
    _evictionListeners.clear();
    final allTracked = <String>{
      ..._keepAlives.keys,
      ..._controllers.keys,
      ..._initializedTabs,
      ..._tabProgress.keys,
      ..._tabScreenshots.keys,
    };
    await Future.wait(allTracked.map(removeTab));
  }
}

final browserWebViewRegistryProvider = Provider<BrowserWebViewRegistry>((ref) {
  final registry = BrowserWebViewRegistry();
  ref.onDispose(() => unawaited(registry.dispose()));
  return registry;
});
