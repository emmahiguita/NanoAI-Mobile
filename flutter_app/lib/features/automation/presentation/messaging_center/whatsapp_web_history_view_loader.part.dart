// whatsapp_web_history_view_loader.part.dart — Preparación y apertura verificada del historial Web.
//
// QUÉ HACE: Sondea la disponibilidad temprana del DOM, inyecta CSS responsive y abre el chat real.
// CÓMO FUNCIONA: Usa `WhatsAppWebReadiness` y `WhatsAppWebChatRequest.open` antes de iniciar `_sync`.
// POR QUÉ EXISTE: Separa la orquestación de carga del árbol de widgets (< 200 líneas).

part of 'whatsapp_web_history_view.dart';

extension WhatsAppWebHistoryViewLoader on _WhatsAppWebHistoryViewState {
  /// Sondeo ligero al avanzar la página: no espera a onLoadStop para abrir.
  Future<void> _tryEarlyPreparation(InAppWebViewController controller) async {
    if (!mounted || _probing || _preparing || _ready) return;
    _probing = true;
    try {
      if (await WhatsAppWebReadiness.check(controller) && mounted) {
        await _prepare(controller, WhatsAppWebAdapter.entryUrl);
      }
    } catch (_) {
      /* onLoadStop conserva la ruta de error/reintento visible. */
    } finally {
      _probing = false;
    }
  }

  Future<void> _prepare(InAppWebViewController controller, String? url) async {
    if (!mounted ||
        _preparing ||
        _ready ||
        url == null ||
        !WhatsAppWebAdapter.isAllowedUrl(url)) {
      return;
    }
    _preparing = true;
    try {
      final useTabletLayout = MediaQuery.sizeOf(context).shortestSide >= 600;
      await _adapter.applyResponsiveCss(useTabletLayout: useTabletLayout);
      if (!mounted) return;
      await _adapter.setupDomObserver(onNavChanged: (_) {});
      await _openChat();
      // La apertura tiene prioridad sobre el escaneo del feed completo.
      if (mounted && _ready) {
        unawaited(
          whatsAppWebBridgeController
              .onPageFinished(url)
              .catchError((Object _) {}),
        );
      }
    } catch (_) {
      if (mounted) {
        // ignore: invalid_use_of_protected_member
        setState(
          () => _error = 'No se pudo preparar la sesión Web. Reintenta.',
        );
      }
    } finally {
      _preparing = false;
    }
  }

  Future<void> _openChat() async {
    final controller = _controller;
    if (!mounted || controller == null || _opening || _ready) return;
    _opening = true;
    final openingWatch = Stopwatch()..start();
    // ignore: invalid_use_of_protected_member
    if (mounted) setState(() => _error = null);
    try {
      await WhatsAppWebChatRequest.open(
        controller,
        widget.title,
        widget.alias,
        () => !mounted,
      );
      if (!mounted) return;
      await _adapter.syncNavigationState(WhatsAppNavState.conversation);
      // ignore: invalid_use_of_protected_member
      if (mounted) setState(() => _ready = true);
      _sync.start();
      debugPrint(
        '[wa-web-open] verified=true elapsedMs=${openingWatch.elapsedMilliseconds}',
      );
    } catch (error) {
      if (mounted) {
        // ignore: invalid_use_of_protected_member
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'No se pudo abrir el historial real de WhatsApp',
        );
      }
    } finally {
      _opening = false;
    }
  }
}
