part of 'browser_webview_registry.dart';

/// Dominios de mensajería y llamadas en tiempo real que conservan WebSockets
/// activos en segundo plano salvo presión térmica severa.
const _liveMessagingHosts = {
  'whatsapp.com',
  'telegram.org',
  'discord.com',
  'meet.google.com',
};

/// Dominios multimedia que en iOS no deben pausarse vía WKWebView.pause() al salir
/// del navegador para no interrumpir la reproducción en segundo plano.
const _iosMediaHosts = {
  'youtube.com',
  'youtu.be',
  'spotify.com',
  'soundcloud.com',
};

/// Política de energía, expulsión LRU y pausa real de WebViews inactivos.
extension BrowserWebViewRegistryPower on BrowserWebViewRegistry {
  /// Expone una copia inmutable de los controladores vivos para sincronizar
  /// escudos, Ahorro de Datos y eco térmico en todas las pestañas abiertas.
  Map<String, InAppWebViewController> get activeControllers =>
      Map.unmodifiable(_controllers);

  /// Registra un callback para que la vista Flutter desmonte su PlatformView antes del dispose.
  void registerEvictionListener(String tabId, VoidCallback listener) {
    _evictionListeners.putIfAbsent(tabId, () => []).add(listener);
  }

  /// Retira un listener de expulsión al desmontar la instancia de pestaña.
  void unregisterEvictionListener(String tabId, VoidCallback listener) {
    final list = _evictionListeners[tabId];
    if (list == null) return;
    list.remove(listener);
    if (list.isEmpty) _evictionListeners.remove(tabId);
  }

  /// Marca la pestaña como expulsada y avisa a su widget montado antes de destruir keepAlive.
  void _notifyEvicted(String tabId) {
    _evictedTabs.add(tabId);
    final listeners = List<VoidCallback>.from(
      _evictionListeners[tabId] ?? const [],
    );
    for (final cb in listeners) {
      cb();
    }
  }

  bool _isLiveMessagingTab(String tabId) {
    final rawUrl = tabUrlFor?.call(tabId);
    if (rawUrl == null || rawUrl.isEmpty) return false;
    final host = Uri.tryParse(rawUrl)?.host.toLowerCase() ?? '';
    if (host.isEmpty) return false;
    for (final domain in _liveMessagingHosts) {
      if (host == domain || host.endsWith('.$domain')) return true;
    }
    return false;
  }

  bool _isIosProtectedMediaTab(String tabId) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    final rawUrl = tabUrlFor?.call(tabId);
    if (rawUrl == null || rawUrl.isEmpty) return false;
    final host = Uri.tryParse(rawUrl)?.host.toLowerCase() ?? '';
    return _iosMediaHosts.any((d) => host == d || host.endsWith('.$d'));
  }

  /// Pausa el motor WebView de [tabId] respetando música activa y mensajería en vivo.
  Future<bool> _pauseTabInternal(
    String tabId, {
    required bool allowPauseLiveMessaging,
  }) async {
    final ctrl = _controllers[tabId];
    if (ctrl == null) return false;
    if ((isTabMediaActive?.call(tabId) ?? false) ||
        _isIosProtectedMediaTab(tabId)) {
      return false;
    }
    if (!allowPauseLiveMessaging && _isLiveMessagingTab(tabId)) return false;
    if (_pausedTabs.contains(tabId)) return true;
    if (_pauseRequests.containsKey(tabId)) return false;
    final request = Object();
    _pauseRequests[tabId] = request;
    try {
      await ctrl.pause();
      if (!identical(_pauseRequests[tabId], request) ||
          !identical(_controllers[tabId], ctrl)) {
        return false;
      }
      _pausedTabs.add(tabId);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (identical(_pauseRequests[tabId], request)) _pauseRequests.remove(tabId);
    }
  }

  /// Expulsa pestañas inactivas que superen [_activeKeepAliveLimit], pero NUNCA
  /// expulsa una pestaña que esté reproduciendo audio o música en segundo plano.
  Future<int> _evictLeastRecentlyUsedIfNeeded({
    required String protectedTabId,
    String? attachingTabId,
  }) async {
    var evicted = 0;
    while (_initializedTabs.length > _activeKeepAliveLimit &&
        _lruOrder.length > 1) {
      final candidate = _lruOrder.firstWhere(
        (id) =>
            id != protectedTabId &&
            id != attachingTabId &&
            _initializedTabs.contains(id) &&
            !(isTabMediaActive?.call(id) ?? false),
        orElse: () => '',
      );
      if (candidate.isEmpty) break;
      _lruOrder.remove(candidate);
      _notifyEvicted(candidate);
      await removeTab(candidate);
      evicted++;
    }
    return evicted;
  }

  /// Aplica límite dinámico de keep-alives LRU y pausa pestañas sin audio en segundo plano.
  Future<({int paused, int evicted})> applyPowerPolicy({
    required String? activeTabId,
    required int maxKeepAlives,
    required bool pauseInactive,
    required bool allowPauseLiveMessaging,
  }) async {
    // Permite reducir a 1 keep-alive real en equipos de ≤ 4 GB o bajo presión térmica
    // para liberar superficies gralloc duplicadas de 1080x2400.
    _activeKeepAliveLimit =
        maxKeepAlives.clamp(1, BrowserWebViewRegistry.maxActiveKeepAlives);
    final evicted = await _evictLeastRecentlyUsedIfNeeded(
      protectedTabId: activeTabId ?? '',
    );

    if (!allowPauseLiveMessaging) {
      for (final id in List<String>.from(_pausedTabs)) {
        if (id != activeTabId && _isLiveMessagingTab(id)) {
          await resumeTab(id);
        }
      }
    }

    if (pauseInactive) {
      for (final id in List<String>.from(_initializedTabs)) {
        if (id == activeTabId) continue;
        await _pauseTabInternal(
          id,
          allowPauseLiveMessaging: allowPauseLiveMessaging,
        );
      }
      if (activeTabId != null && _pausedTabs.contains(activeTabId)) {
        await resumeTab(activeTabId);
      }
    } else {
      for (final id in List<String>.from(_pausedTabs)) {
        await resumeTab(id);
      }
    }

    return (paused: _pausedTabs.length, evicted: evicted);
  }
}
