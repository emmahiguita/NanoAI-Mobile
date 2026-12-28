import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/widgets/nano_snack_bar.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_connection_dialog.dart';
import 'browser_security_dialogs.dart';
import 'package:url_launcher/url_launcher.dart';

/// Fachada compatible de diálogos: conserva permisos y advertencias de seguridad.
/// Solo presentación; no debilita firewall, validación de TLS ni autenticación.
class BrowserDialogHelper {
  const BrowserDialogHelper._();

  static void showSslDialog(
    BuildContext context,
    BrowserTabModel tab, {
    InAppWebViewController? controller,
  }) {
    BrowserConnectionDialog.show(context, tab, controller: controller);
  }

  /// Muestra un Snackbar Material 3 unificado usando [NanoSnackBar] sin fallar sin Scaffold.
  static void showFeedback(BuildContext context, String message, {bool isError = false}) {
    if (isError) {
      NanoSnackBar.showError(context, message);
    } else {
      NanoSnackBar.show(context, message);
    }
  }

  /// La apertura externa siempre requiere confirmación del usuario.
  /// Cierra el Navigator del diálogo, no la ruta del navegador por accidente.
  static Future<void> promptExternalApp(
    BuildContext context,
    String url,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Abrir aplicación externa'),
        content: Text('Esta página solicita abrir otra aplicación:\n\n$url'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Abrir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // El fallo no se trata como éxito; se comunica a continuación.
    }
    if (!opened && context.mounted) {
      showFeedback(context, 'No se pudo abrir la aplicación externa.');
    }
  }

  /// Delegaciones intactas: siguen usando los controles de seguridad existentes.
  static Future<HttpAuthResponse?> showHttpAuthDialog({
    required BuildContext context,
    required String host,
    required String realm,
    String? initialUser,
    String? initialPass,
  }) => BrowserSecurityDialogs.showHttpAuthDialog(
    context: context,
    host: host,
    realm: realm,
    initialUser: initialUser,
    initialPass: initialPass,
  );

  static Future<ServerTrustAuthResponse?> showSslWarningDialog({
    required BuildContext context,
    required String host,
  }) =>
      BrowserSecurityDialogs.showSslWarningDialog(context: context, host: host);

  static Future<PermissionResponseAction> showPermissionPromptDialog({
    required BuildContext context,
    required String origin,
    required List<PermissionResourceType> resources,
  }) => BrowserSecurityDialogs.showPermissionPromptDialog(
    context: context,
    origin: origin,
    resources: resources,
  );

  static void showFirewallBlockedDialog({
    required BuildContext context,
    required String url,
    required String reason,
    VoidCallback? onAllowSession,
  }) => BrowserSecurityDialogs.showFirewallBlockedDialog(
    context: context,
    url: url,
    reason: reason,
    onAllowSession: onAllowSession,
  );
}
