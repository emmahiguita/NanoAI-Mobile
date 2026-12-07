part of 'whatsapp_web_screen.dart';

/// Presentación visible: conserva controles y delega la propiedad de la sesión.
extension WhatsAppWebScreenLayout on _WhatsAppWebScreenState {
  /// Adapta automáticamente WhatsApp Web al ancho real del panel en escritorio sin recargar.
  void _scheduleDesktopWidthSync(double panelWidth) {
    if (!_isDesktopHost || _manualModeOverride) return;
    final wantNativeTwoCol = panelWidth >= 760;
    if (wantNativeTwoCol == _isOriginalMode) return;
    _resizeDebounce?.cancel();
    _resizeDebounce = Timer(const Duration(milliseconds: 140), () {
      if (!mounted || _manualModeOverride) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _isOriginalMode = wantNativeTwoCol);
      if (_webViewController != null) {
        unawaited(_synchronizeAttachedView(useTabletLayout: false));
      }
    });
  }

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
          const MethodChannel('com.nanoai/browser_compatibility')
              .invokeMethod<bool>('hideSoftKeyboard')
              .catchError((_) => false),
        );
        return null;
      },
    );
  }

  /// Sincroniza el estado del teclado con JS y dispara `+` solo cuando ya bajó.
  void _syncKeyboardInset(bool kbOpen) {
    if (_lastKeyboardOpen == kbOpen) return;
    _lastKeyboardOpen = kbOpen;
    final ctrl = _webViewController;
    if (ctrl == null) return;
    unawaited(ctrl.evaluateJavascript(source: 'window.__nanoKbOpen = $kbOpen;'));
    if (!kbOpen && _pendingAttachMenuOpen) {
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
  }

  /// Reserva el espacio del teclado y actualiza la barra sin reconstruir el WebView.
  Widget _buildLayout(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final useTabletLayout = _usesTablet(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    _syncKeyboardInset(keyboardInset > 0);
    final reusingPersistentWebView =
        WhatsAppWebSessionOwnership.effectiveCreated;

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleDesktopWidthSync(constraints.maxWidth);
        if (_isDesktopHost) {
          final dz = (ref.watch(nanoDesktopZoomProvider) / 0.90).clamp(0.65, 1.50);
          final ctrl = _webViewController;
          if (ctrl != null && (dz - _lastAppliedDesktopZoom).abs() > 0.005) {
            _lastAppliedDesktopZoom = dz;
            unawaited(ctrl.evaluateJavascript(
              source: WhatsAppWebNavigationScripts.buildDesktopZoomScript(dz),
            ));
          }
        }
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _handlePop();
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: Theme.of(context).colorScheme.surface,
            appBar: WhatsAppWebAppBar(
              isDark: isDark,
              isConversationActive: _adapter.isConversationActive,
              isOriginalMode: _isOriginalMode,
              isCompactDesktop: _isDesktopHost,
              sessionStatus: _session.status,
              onBack: _handlePop,
              onOpenDevTools: _isDesktopHost
                  ? () => unawaited(_webViewController?.openDevTools())
                  : null,
              onToggleMode: () =>
                  _toggleDisplayMode(useTabletLayout: useTabletLayout),
              onReload: () {
                setState(() {
                  _requestedChatReady = false;
                  _requestedChatError = null;
                });
                _webViewController?.reload();
              },
            ),
        body: SafeArea(
          top: false,
          bottom: keyboardInset == 0,
          child: Padding(
            padding: EdgeInsets.only(bottom: keyboardInset),
            child: Column(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, progress, child) {
                  if (progress >= 1) return const SizedBox.shrink();
                  return LinearProgressIndicator(
                    value: progress,
                    minHeight: 2.5,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDark ? const Color(0xFF10B981) : const Color(0xFF059669),
                    ),
                  );
                },
              ),
              Expanded(
                child: _requestedChatSurface(
                  WhatsAppWebViewContainer(
                    keepAlive: WhatsAppWebSessionOwnership.effectiveKeepAlive,
                    hasCreatedPersistentWebView:
                        WhatsAppWebSessionOwnership.effectiveCreated,
                    onWebViewCreated: (controller) {
                      if (WhatsAppWebSessionOwnership.supportsKeepAlive) {
                        WhatsAppWebSessionOwnership.created = true;
                      }
                      _webViewController = controller;
                      _registerAttachKeyboardHandler(controller);
                      _adapter.attachController(controller);
                      whatsAppWebBridgeController.attachController(controller);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          if (reusingPersistentWebView) {
                            unawaited(
                              _restorePersistentView(
                                useTabletLayout: useTabletLayout,
                              ),
                            );
                          } else {
                            unawaited(
                              _synchronizeAttachedView(
                                useTabletLayout: useTabletLayout,
                              ),
                            );
                          }
                        }
                      });
                    },
                    onLoadStop: (controller, url) async {
                      final urlStr = url?.toString() ?? '';
                      if (WhatsAppWebAdapter.isAllowedUrl(urlStr)) {
                        await whatsAppWebBridgeController.onPageFinished(
                          urlStr,
                        );
                        await _synchronizeAttachedView(
                          useTabletLayout: useTabletLayout,
                        );
                      }
                    },
                    onProgressChanged: (progress) {
                      if (mounted) _progress.value = progress / 100;
                    },
                    onRendererLost: () {
                      // Recupera la sesión si Android/iOS libera el renderer por presión de RAM.
                      WhatsAppWebSessionOwnership.resetAfterRendererCrash();
                      _webViewController = null;
                      if (mounted) setState(() => _progress.value = 0);
                    },
                  ),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
      },
    );
  }
}
