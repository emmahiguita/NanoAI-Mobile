import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../../core/router/app_router.dart';
import '../../../browser/infrastructure/browser_google_web_session.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';
import '../../domain/account_exceptions.dart';
import '../../domain/google_account_profile.dart';

/// Modal de inicio de sesión de Google respaldado por el navegador integrado de Nano.
///
/// Comparte el mismo `CookieManager` que Nano Browser: si el usuario ya inició
/// sesión una vez en el navegador, se resuelve automáticamente sin pedir credenciales;
/// si inicia sesión aquí, la sesión queda activa también en todas las pestañas del navegador.
class BrowserGoogleSignInDialog extends StatefulWidget {
  const BrowserGoogleSignInDialog({super.key});

  /// Detecta primero si ya existe una sesión activa en el navegador; solo muestra
  /// la ventana interactiva cuando aún no se ha iniciado sesión en Google.
  static Future<GoogleAccountProfile> authenticate() async {
    final existing = await BrowserGoogleWebSession.detectAuthenticatedProfile();
    if (existing != null && existing.isConnected && existing.email.isNotEmpty) {
      return existing;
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
      builder: (_) => const BrowserGoogleSignInDialog(),
    );
    if (result == null) {
      throw const GoogleSignInCancelledException();
    }
    return result;
  }

  @override
  State<BrowserGoogleSignInDialog> createState() =>
      _BrowserGoogleSignInDialogState();
}

class _BrowserGoogleSignInDialogState extends State<BrowserGoogleSignInDialog> {
  bool _loading = true;
  bool _completed = false;

  Future<void> _checkSession(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    if (_completed || !mounted) return;
    final profile = await BrowserGoogleWebSession.syncFromController(
      controller,
      url: url,
    );
    if (!mounted || _completed) return;
    if (profile != null && profile.isConnected && profile.email.isNotEmpty) {
      final host = url?.uriValue.host.toLowerCase() ?? '';
      final path = url?.uriValue.path.toLowerCase() ?? '';
      final stillTypingCredentials =
          host == 'accounts.google.com' &&
          (path.contains('/signin') ||
              path.contains('/servicelogin') ||
              path.contains('/v3/signin'));
      if (!stillTypingCredentials) {
        _completed = true;
        Navigator.of(context).pop(profile);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Column(
          children: [
            Container(
              color: scheme.surface,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Acceder con Google',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: InAppWebView(
                initialUrlRequest: URLRequest(
                  url: WebUri(
                    'https://accounts.google.com/ServiceLogin?hl=es&continue=https%3A%2F%2Fmyaccount.google.com%2F',
                  ),
                ),
                initialSettings: BrowserSecurityFirewall.createWebViewSettings(),
                onLoadStart: (ctrl, url) {
                  if (mounted && !_loading) setState(() => _loading = true);
                  unawaited(_checkSession(ctrl, url));
                },
                onLoadStop: (ctrl, url) {
                  if (mounted && _loading) setState(() => _loading = false);
                  unawaited(_checkSession(ctrl, url));
                },
                onUpdateVisitedHistory: (ctrl, url, _) {
                  unawaited(_checkSession(ctrl, url));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
