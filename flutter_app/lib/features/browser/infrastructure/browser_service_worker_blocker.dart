import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_request_blocker.dart';

/// Cubre solicitudes de workers cuyo origen se puede vincular a una pestaña Nano.
class BrowserServiceWorkerBlocker {
  BrowserServiceWorkerBlocker({required this.source, required this.onBlocked});
  final String? Function(WebResourceRequest) source;
  final void Function(String) onBlocked;
  ServiceWorkerClient? _client;
  ServiceWorkerClient? _previous;
  bool _disposed = false;

  /// Comprueba soporte antes de instalar; conserva otros consumidores del plugin.
  Future<void> install() async {
    if (!Platform.isAndroid || _client != null || _disposed) return;
    if (!await WebViewFeature.isFeatureSupported(
      WebViewFeature.SERVICE_WORKER_SHOULD_INTERCEPT_REQUEST,
    )) {
      return;
    }
    if (_disposed) return;
    final controller = ServiceWorkerController.instance();
    _previous = controller.serviceWorkerClient;
    final candidate = ServiceWorkerClient(
      shouldInterceptRequest: (request) async {
        final page = _disposed ? null : source(request);
        if (page != null) {
          final response = BrowserRequestBlocker.intercept(
            request,
            pageUrl: page,
            enabled: true,
            onBlocked: () => onBlocked(page),
          );
          if (response != null) return response;
        }
        return _previous?.shouldInterceptRequest?.call(request);
      },
    );
    await controller.setServiceWorkerClient(candidate);
    _client = candidate;
    if (_disposed && identical(controller.serviceWorkerClient, candidate)) {
      await controller.setServiceWorkerClient(_previous);
    }
  }

  /// Restaura el cliente anterior solo si esta instancia sigue siendo propietaria.
  Future<void> dispose() async {
    _disposed = true;
    if (_client == null) return;
    final controller = ServiceWorkerController.instance();
    if (identical(controller.serviceWorkerClient, _client)) {
      await controller.setServiceWorkerClient(_previous);
    }
  }
}
