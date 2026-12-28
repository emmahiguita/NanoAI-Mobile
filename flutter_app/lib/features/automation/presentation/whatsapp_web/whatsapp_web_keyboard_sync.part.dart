// whatsapp_web_keyboard_sync.part.dart — Coordinación IME y apertura segura del menú `+`.
//
// QUÉ HACE: Sincroniza el estado del teclado virtual con JS y dispara el botón `+` sin colisión.
// CÓMO FUNCIONA: Escucha `WhatsAppHideKeyboardAndAttach` y abre el menú tras bajar el IME
// o de forma diferida directa si el teclado virtual ya estaba cerrado.
// POR QUÉ EXISTE: Aplica SRP manteniendo `whatsapp_web_screen_layout.dart` bajo 200 líneas.

part of 'whatsapp_web_screen.dart';

extension WhatsAppWebKeyboardSync on _WhatsAppWebScreenState {
  /// Registra el puente nativo para ocultar el teclado antes de abrir el menú `+`.
  void _registerAttachKeyboardHandler(InAppWebViewController controller) {
    controller.removeJavaScriptHandler(
      handlerName: 'WhatsAppHideKeyboardAndAttach',
    );
    controller.addJavaScriptHandler(
      handlerName: 'WhatsAppHideKeyboardAndAttach',
      callback: (_) {
        _pendingAttachMenuOpen = true;
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
        // En Android, el IME de un PlatformView WebView requiere ocultación nativa del DecorView.
        unawaited(
          const BrowserWebCompatibilityBridge().hideSoftKeyboard().catchError(
            (_) => false,
          ),
        );
        if (!_lastKeyboardOpen) _scheduleOpenAttachMenu();
        return null;
      },
    );
  }

  /// Dispara la apertura del menú `+` tras estabilizar el IME o si el teclado ya estaba cerrado.
  void _scheduleOpenAttachMenu() {
    _pendingAttachMenuOpen = false;
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (!mounted || _webViewController == null) return;
      unawaited(
        _webViewController!.evaluateJavascript(
          source: 'window.__nanoOpenAttachMenu && window.__nanoOpenAttachMenu();',
        ),
      );
    });
  }

  /// Sincroniza el estado del teclado con JS y dispara `+` solo cuando ya bajó.
  void _syncKeyboardInset(bool kbOpen) {
    if (_lastKeyboardOpen == kbOpen) return;
    _lastKeyboardOpen = kbOpen;
    final ctrl = _webViewController;
    if (ctrl == null) return;
    unawaited(ctrl.evaluateJavascript(source: 'window.__nanoKbOpen = $kbOpen;'));
    if (!kbOpen && _pendingAttachMenuOpen) _scheduleOpenAttachMenu();
  }

  /// Carga la escala de zoom guardada en móvil/tablet y la aplica si el WebView ya existe.
  Future<void> _loadSavedMobileZoom() async {
    if (_isDesktopHost) return;
    final saved = await WhatsAppWebZoomPrefs.load();
    if (!mounted) return;
    // ignore: invalid_use_of_protected_member
    setState(() => _mobileZoom = saved);
    if (_webViewController != null) await _applyActiveZoom();
  }

  /// Aplica la escala de zoom activa tanto en escritorio (2-col o 1-col) como en móvil/tablet.
  Future<void> _applyActiveZoom() async {
    final ctrl = _webViewController;
    if (ctrl == null) return;
    final scale = _isDesktopHost
        ? (ref.read(nanoDesktopZoomProvider) / 0.90).clamp(
            WhatsAppWebZoomPrefs.minScale,
            WhatsAppWebZoomPrefs.maxScale,
          )
        : _mobileZoom;
    if (_isDesktopHost) _lastAppliedDesktopZoom = scale;
    await ctrl.evaluateJavascript(
      source: WhatsAppWebNavigationScripts.buildDesktopZoomScript(scale),
    );
  }

  /// Actualiza y persiste la escala de zoom elegida desde la barra superior en móvil/tablet.
  Future<void> _setMobileZoom(double next) async {
    final clamped = next.clamp(
      WhatsAppWebZoomPrefs.minScale,
      WhatsAppWebZoomPrefs.maxScale,
    );
    HapticFeedback.selectionClick();
    // ignore: invalid_use_of_protected_member
    setState(() => _mobileZoom = clamped);
    unawaited(WhatsAppWebZoomPrefs.save(clamped));
    await _applyActiveZoom();
  }

  /// Alterna entre vista 1-columna/tablet y vista Web/Escritorio conservando zoom y navegación.
  Future<void> _toggleDisplayMode({required bool useTabletLayout}) async {
    HapticFeedback.selectionClick();
    _manualModeOverride = true;
    if (_isOriginalMode) {
      await _adapter.applyResponsiveCss(useTabletLayout: useTabletLayout);
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _isOriginalMode = false);
      await _adapter.setupDomObserver(
        onNavChanged: (_) {
          // ignore: invalid_use_of_protected_member
          if (mounted) setState(() {});
        },
      );
    } else {
      await _adapter.restoreOriginalMode(
        isNativeDesktop: _isDesktopHost,
        onNavChanged: (_) {
          // ignore: invalid_use_of_protected_member
          if (mounted) setState(() {});
        },
      );
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _isOriginalMode = true);
    }
    await _applyActiveZoom();
  }
}
