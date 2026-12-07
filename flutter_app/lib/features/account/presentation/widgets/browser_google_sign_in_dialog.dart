import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../../core/platform/browser_web_compatibility_bridge.dart';
import '../../../../core/router/app_router.dart';
import '../../../browser/infrastructure/browser_google_web_session.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';
import '../../../browser_ai/application/browser_oauth_helper.dart';
import '../../domain/account_exceptions.dart';
import '../../domain/google_account_profile.dart';
import 'browser_google_sign_in_bars.dart';

/// Modal de inicio de sesión de Google respaldado por el navegador integrado de Nano.
class BrowserGoogleSignInDialog extends StatefulWidget {
  const BrowserGoogleSignInDialog({super.key, this.forceAccountChooser = false});

  final bool forceAccountChooser;

  /// Inicia, reutiliza o cambia la sesión activa en el navegador integrado.
  ///
  /// Cuando [forceAccountChooser] es `true`, abre directamente el selector oficial
  /// de cuentas de Google para permitir elegir o agregar otro correo real.
  static Future<GoogleAccountProfile> authenticate({
    bool forceAccountChooser = false,
  }) async {
    if (!forceAccountChooser) {
      final existing =
          await BrowserGoogleWebSession.detectAuthenticatedProfile();
      if (existing != null &&
          existing.isConnected &&
          existing.email.isNotEmpty) {
        return existing;
      }
    }
    final navContext =
        AppRouter.rootNavigatorKey.currentState?.overlay?.context ??
        AppRouter.rootNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) {
      throw const GoogleSignInFailedException();
    }
    final result = await showDialog<GoogleAccountProfile>(
      context: navContext,
      barrierDismissible: true,
      builder: (_) =>
          BrowserGoogleSignInDialog(forceAccountChooser: forceAccountChooser),
    );
    if (result == null) throw const GoogleSignInCancelledException();
    return result;
  }

  @override
  State<BrowserGoogleSignInDialog> createState() =>
      _BrowserGoogleSignInDialogState();
}

class _BrowserGoogleSignInDialogState extends State<BrowserGoogleSignInDialog> {
  static const _googleLoginUrl =
      'https://accounts.google.com/v3/signin/identifier?hl=es&continue=https%3A%2F%2Fmyaccount.google.com%2F&flowName=GlifWebSignIn&flowEntry=ServiceLogin';
  static const _googleAccountChooserUrl =
      'https://accounts.google.com/AccountChooser?hl=es&continue=https%3A%2F%2Fmyaccount.google.com%2F';
  // KeepAlive falla en WebView2/escritorio (TypeError/HWND); solo móvil usa keepAlive.
  static bool get _supportsKeepAlive =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  final InAppWebViewKeepAlive? _keepAlive =
      _supportsKeepAlive ? InAppWebViewKeepAlive() : null;
  bool _loading = true;
  bool _completed = false;
  InAppWebViewController? _controller;
  Timer? _sessionPollTimer;

  @override
  void initState() {
    super.initState();
    _sessionPollTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!_completed && mounted && _controller != null) {
        _controller!.getUrl().then((u) {
          if (!_completed && mounted) _checkSession(_controller!, u);
        }).catchError((_) {});
      }
    });
  }

  @override
  void dispose() {
    _sessionPollTimer?.cancel();
    if (_keepAlive != null && _supportsKeepAlive) {
      unawaited(InAppWebViewController.disposeKeepAlive(_keepAlive).catchError((_) {}));
    }
    super.dispose();
  }

  Future<void> _manualConfirm() async {
    if (_controller != null) await _checkSession(_controller!, await _controller!.getUrl());
    if (!_completed && mounted) {
      final p = await BrowserGoogleWebSession.detectAuthenticatedProfile();
      if (p != null && p.isConnected && p.email.isNotEmpty && mounted) {
        _completed = true;
        _sessionPollTimer?.cancel();
        Navigator.of(context).pop(p);
      }
    }
  }

  Future<void> _checkSession(InAppWebViewController ctrl, WebUri? url) async {
    if (_completed || !mounted) return;
    final profile = await BrowserGoogleWebSession.syncFromController(ctrl, url: url);
    if (!mounted || _completed) return;
    if (profile != null && profile.isConnected && profile.email.isNotEmpty) {
      final host = url?.uriValue.host.toLowerCase() ?? '';
      final path = url?.uriValue.path.toLowerCase() ?? '';
      final stillTyping = host == 'accounts.google.com' &&
          (path.contains('/signin') ||
              path.contains('/servicelogin') ||
              path.contains('/v3/signin') ||
              path.contains('/accountchooser') ||
              path.contains('/addsession'));
      if (!stillTyping) {
        _completed = true;
        _sessionPollTimer?.cancel();
        Navigator.of(context).pop(profile);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Column(
          children: [
            GoogleSignInHeaderBar(onClose: () => Navigator.of(context).pop()),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: Container(
                color: Colors.white,
                child: InAppWebView(
                  keepAlive: _keepAlive,
                  initialUrlRequest: URLRequest(
                    url: WebUri(
                      widget.forceAccountChooser
                          ? _googleAccountChooserUrl
                          : _googleLoginUrl,
                    ),
                  ),
                  initialSettings: BrowserSecurityFirewall.createWebViewSettings(
                    userAgent: BrowserOAuthHelper.safeMobileUserAgent,
                    allowThirdPartyCookies: true,
                    enableOAuthPopups: true,
                    enableAdBlock: false,
                  ),
                  onWebViewCreated: (ctrl) {
                    _controller = ctrl;
                    unawaited(const BrowserWebCompatibilityBridge().setDesktopIdentity(ctrl, enabled: false));
                  },
                  onCreateWindow: (ctrl, action) async {
                    final target = action.request.url;
                    if (target != null) {
                      await ctrl.loadUrl(urlRequest: action.request);
                    }
                    return false;
                  },
                  shouldOverrideUrlLoading: (_, __) async =>
                      NavigationActionPolicy.ALLOW,
                  onReceivedError: (_, __, err) =>
                      debugPrint('[GoogleAuthDialog] err: ${err.description}'),
                  onLoadStart: (ctrl, url) {
                    _controller = ctrl;
                    if (mounted && !_loading) setState(() => _loading = true);
                    unawaited(_checkSession(ctrl, url));
                  },
                  onLoadStop: (ctrl, url) {
                    _controller = ctrl;
                    if (mounted && _loading) setState(() => _loading = false);
                    unawaited(_checkSession(ctrl, url));
                  },
                  onUpdateVisitedHistory: (ctrl, url, _) {
                    _controller = ctrl;
                    unawaited(_checkSession(ctrl, url));
                  },
                ),
              ),
            ),
            GoogleSignInFooterBar(onConfirm: _manualConfirm),
          ],
        ),
      ),
    );
  }
}
