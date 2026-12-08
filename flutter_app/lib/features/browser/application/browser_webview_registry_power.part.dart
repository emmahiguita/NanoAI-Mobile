part of 'browser_webview_registry.dart';

/// Dominios de mensajería y llamadas en tiempo real que conservan WebSockets
/// activos en segundo plano salvo presión térmica severa.
const _liveMessagingHosts = {
  'whatsapp.com',
  'telegram.org',
  'discord.com',
  'meet.google.com',
};

/// Script JS seguro para pausar todo `<video>`/`<audio>` activo en WebView2 (escritorio),
/// donde `controller.pause()` es solo Android y lanzaría `UnimplementedError`.
const _desktopPauseMediaJs =
    "try{document.querySelectorAll('video,audio').forEach(function(m){if(!m.paused){m.pause();}});}catch(_){}";

/// Política de energía, expulsión LRU y pausa real de WebViews inactivos.
extension BrowserWebViewRegistryPower on BrowserWebViewRegistry {
  bool get _isDesktopWebView =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// Escucha el progreso de carga [0.0..1.0] de [tabId] sin reconstruir la ventana completa.
  ValueListenable<double> progressListenableFor(String tabId) =>
      _tabProgress.putIfAbsent(tabId, () => ValueNotifier<double>(0.0));

  /// Publica avances de carga finos en memoria O(1) para las barras de progreso hojas.
  void setTabProgress(String tabId, double value) {
    if (_disposed) return;
    _tabProgress
        .putIfAbsent(tabId, () => ValueNotifier<double>(0.0))
        .value = value.clamp(0.0, 1.0);
  }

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

  /// Pausa el motor WebView de [tabId] respetando audio/búfer activo y mensajería.
  ///
  /// [hardPause] congela el WebView nativo (Android) o pausa medios (escritorio).
  /// Solo se usa en térmico crítico o presión real de memoria: en uso normal se
  /// evita porque `controller.pause()` corta timers y WebSockets de mensajería.
  Future<bool> _pauseTabInternal(
    String tabId, {
    required bool allowPauseLiveMessaging,
    bool hardPause = true,
  }) async {
    final ctrl = _controllers[tabId];
    if (ctrl == null) return false;
    if (isTabMediaActive?.call(tabId) ?? false) {
      return false;
    }
    if (!allowPauseLiveMessaging && _isLiveMessagingTab(tabId)) return false;
    if (_pausedTabs.contains(tabId)) return true;
    if (_pauseRequests.containsKey(tabId)) return false;
    final request = Object();
    _pauseRequests[tabId] = request;
    try {
      if (hardPause) {
        // En iOS/escritorio `controller.pause()` es solo Android (lanza UnimplementedError);
        // pausamos `<video>`/`<audio>` vía JS para evitar tormentas MediaSession y sobrecalentamiento.
        if (_isDesktopWebView || Platform.isIOS) {
          await ctrl.evaluateJavascript(source: _desktopPauseMediaJs);
        } else {
          await ctrl.pause();
        }
      }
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
    // En escritorio no hay keepAlive nativo (WebView2): expulsar equivale a
    // recargar la página al volver. Se conservan todas las pestañas vivas.
    if (_isDesktopWebView) return 0;
    var evicted = 0;
    while (_initializedTabs.length > _activeKeepAliveLimit &&
        (_activeKeepAliveLimit == 0 || _lruOrder.length > 1)) {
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
    // En escritorio no se aplica LRU (sin keepAlive sería recarga segura).
    // En móvil el límite protege RAM, pero nunca por debajo de la pestaña activa.
    _activeKeepAliveLimit = _isDesktopWebView
        ? BrowserWebViewRegistry.maxActiveKeepAlives
        : maxKeepAlives.clamp(
            activeTabId == null ? 0 : 1,
            BrowserWebViewRegistry.maxActiveKeepAlives,
          );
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
        final wasPaused = _pausedTabs.contains(id);
        final paused = await _pauseTabInternal(
          id,
          allowPauseLiveMessaging: allowPauseLiveMessaging,
          hardPause: allowPauseLiveMessaging,
        );
        if (paused && !wasPaused) _policyPausedTabs.add(id);
      }
      if (activeTabId != null && _pausedTabs.contains(activeTabId)) {
        await resumeTab(activeTabId);
      }
    } else {
      // Reanuda solo lo que suspendió la política; una pestaña minimizada por
      // el usuario debe seguir suspendida hasta que la restaure explícitamente.
      for (final id in List<String>.from(_policyPausedTabs)) {
        await resumeTab(id);
      }
      _policyPausedTabs.clear();
    }

    return (paused: _pausedTabs.length, evicted: evicted);
  }
}
