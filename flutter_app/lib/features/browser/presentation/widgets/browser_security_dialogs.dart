import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../infrastructure/browser_network_address_guard.dart';
import 'browser_webview_dialog_guard.dart';

part 'browser_security_alert.part.dart';

/// Diálogos de seguridad, autenticación y permisos para el WebView.
/// 
/// - QUÉ HACE: Presenta modales para autenticación HTTP, avisos SSL, permisos web y firewall.
/// - CÓMO FUNCIONA: Muestra alertas con [AlertDialog] personalizados y devuelve las respuestas nativas del plugin.
/// - POR QUÉ: Aplica SRP separando la seguridad del WebView de los diálogos de navegación (<200 líneas).
class BrowserSecurityDialogs {
  const BrowserSecurityDialogs._();

  /// Diálogo de autenticación HTTP Basic / Digest
  static Future<HttpAuthResponse?> showHttpAuthDialog({
    required BuildContext context, required String host, required String realm,
    String? initialUser, String? initialPass,
  }) async {
    final userCtrl = TextEditingController(text: initialUser ?? '');
    final passCtrl = TextEditingController(text: initialPass ?? '');
    bool obscure = true;
    try {
      return await showDialog<HttpAuthResponse>(
        context: context, barrierDismissible: false,
        builder: (ctx) {
          final scheme = Theme.of(ctx).colorScheme;
          return StatefulBuilder(
            builder: (ctx, setDlgState) => _buildBrowserSecurityAlert(
              ctx,
              icon: Icons.security_rounded,
              iconColor: scheme.primary,
              title: 'Autenticación Requerida',
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('El sitio $host solicita credenciales${realm.isNotEmpty ? ' ($realm)' : ''}:', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                const SizedBox(height: 10),
                TextField(controller: userCtrl, style: TextStyle(color: scheme.onSurface, fontSize: 12.5), decoration: InputDecoration(labelText: 'Usuario', filled: true, fillColor: scheme.surfaceContainerHighest)),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl, obscureText: obscure, style: TextStyle(color: scheme.onSurface, fontSize: 12.5),
                  decoration: InputDecoration(
                    labelText: 'Contraseña', filled: true, fillColor: scheme.surfaceContainerHighest,
                    suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 16), onPressed: () => setDlgState(() => obscure = !obscure)),
                  ),
                ),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, HttpAuthResponse(action: HttpAuthResponseAction.CANCEL)), child: const Text('CANCELAR')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
                  onPressed: () => Navigator.pop(ctx, HttpAuthResponse(action: HttpAuthResponseAction.PROCEED, username: userCtrl.text.trim(), password: passCtrl.text)),
                  child: const Text('INICIAR SESIÓN'),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      unawaited(Future<void>.delayed(const Duration(milliseconds: 350), () {
        userCtrl.dispose();
        passCtrl.dispose();
      }));
    }
  }

  /// Diálogo de advertencia por fallo de certificado SSL / TLS
  static Future<ServerTrustAuthResponse?> showSslWarningDialog({required BuildContext context, required String host}) async {
    return showDialog<ServerTrustAuthResponse>(
      context: context, barrierDismissible: false,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return _buildBrowserSecurityAlert(
          ctx,
          icon: Icons.gpp_bad_rounded,
          iconColor: scheme.error,
          title: 'Advertencia SSL',
          content: Text('La conexión con "$host" no es privada ni segura.\n\nEl certificado es inválido o ha caducado. Continuar podría permitir la interceptación de tus datos.', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
              onPressed: () => Navigator.pop(ctx, ServerTrustAuthResponse(action: ServerTrustAuthResponseAction.CANCEL)),
              child: const Text('Cerrar conexión insegura'),
            ),
          ],
        );
      },
    );
  }

  /// Diálogo de confirmación para solicitudes de permisos web
  static Future<PermissionResponseAction> showPermissionPromptDialog({required BuildContext context, required String origin, required List<PermissionResourceType> resources}) async {
    final resLabels = resources.map((r) => r.toString().split('.').last).join(', ');
    final allowed = await showDialog<bool>(
      context: context, barrierDismissible: false,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return _buildBrowserSecurityAlert(
          ctx,
          icon: Icons.perm_device_information_rounded,
          iconColor: scheme.primary,
          title: 'Permisos Web',
          content: Text('El sitio "$origin" solicita acceder a:\n\n• $resLabels\n\n¿Deseas conceder acceso?', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('DENEGAR', style: TextStyle(color: scheme.error))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('PERMITIR'),
            ),
          ],
        );
      },
    );
    return allowed == true ? PermissionResponseAction.GRANT : PermissionResponseAction.DENY;
  }

  /// Diálogo informativo cuando el firewall bloquea una URL; ofrece permiso efímero solo en dev local/LAN elegible.
  static void showFirewallBlockedDialog({
    required BuildContext context,
    required String url,
    required String reason,
    VoidCallback? onAllowSession,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return _buildBrowserSecurityAlert(
          ctx,
          icon: Icons.shield_rounded,
          iconColor: scheme.error,
          title: 'Bloqueado por Firewall',
          content: Text(
            'El acceso a "$url" ha sido bloqueado por seguridad.\n\nMotivo: $reason'
            '${onAllowSession != null ? '\n\nSi es tu propio servidor local de desarrollo, puedes autorizarlo solo durante esta sesión.' : ''}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          actions: [
            if (onAllowSession != null)
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onAllowSession();
                },
                child: Text('PERMITIR EN ESTA SESIÓN', style: TextStyle(color: scheme.primary)),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: scheme.primaryContainer, foregroundColor: scheme.onPrimaryContainer),
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('ENTENDIDO'),
            ),
          ],
        );
      },
    );
  }

  /// Evalúa si el bloqueo admite permiso de sesión local y recarga el WebView al aprobarlo.
  static void showWebTargetBlocked({
    required BrowserWebViewDialogGuard dialogs,
    required InAppWebViewController controller,
    required Uri uri,
    required FirewallEvaluation evaluation,
    required bool allowLocalPrompt,
    required bool Function() isAlive,
  }) {
    final canApprove =
        allowLocalPrompt && BrowserNetworkAddressGuard.canApproveLocalDevTarget(uri);
    dialogs.showBlocked(
      url: uri.toString(),
      reason: evaluation.reason ??
          'Dirección privada, puerto interno o protocolo no seguro bloqueado.',
      onAllowSession: canApprove
          ? () {
              if (BrowserNetworkAddressGuard.approveLocalOriginForSession(uri) &&
                  isAlive()) {
                unawaited(controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(uri))));
              }
            }
          : null,
    );
  }
}
