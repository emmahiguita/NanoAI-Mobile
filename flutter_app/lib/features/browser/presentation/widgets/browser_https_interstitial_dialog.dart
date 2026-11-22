import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Intersticial HTTPS-First mostrado cuando un sitio HTTP no soporta cifrado TLS.
///
/// QUÉ HACE:
/// - Informa al usuario por qué falló el upgrade automático a HTTPS (certificado, puerto o timeout).
/// - Ofrece volver atrás como acción principal segura y continuar por HTTP solo bajo consentimiento explícito.
///
/// CÓMO SE CONECTA:
/// - Invocado por `_BrowserNavigationGuardShield` cuando `BrowserHttpsFirstGuard` devuelve `showInterstitial`.
///
/// POR QUÉ:
/// - Evita degradaciones silenciosas a HTTP sin cifrar y respeta la arquitectura HTTPS-First de Nano Shields.
class BrowserHttpsInterstitialDialog {
  const BrowserHttpsInterstitialDialog._();

  /// Retorna `true` solo si el usuario autoriza continuar sin cifrado en este dominio.
  static Future<bool> show({
    required BuildContext context,
    required Uri uri,
    String? reason,
  }) async {
    if (!context.mounted) return false;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final host = uri.host.isNotEmpty ? uri.host : uri.toString();

    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              CupertinoIcons.lock_slash_fill,
              color: scheme.error,
              size: 24,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Este sitio no soporta HTTPS',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                host,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Nano Shields intentó actualizar tu conexión a HTTPS, pero el servidor no respondió con cifrado válido.',
              style: theme.textTheme.bodySmall,
            ),
            if (reason != null && reason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Detalle: $reason',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Si continúas por HTTP, la información enviada podría ser visible en tu red.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Continuar por HTTP',
              style: TextStyle(color: scheme.error),
            ),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            icon: const Icon(CupertinoIcons.shield_fill, size: 16),
            label: const Text('Volver seguro'),
          ),
        ],
      ),
    );
    return proceed == true;
  }
}
