import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/browser/domain/browser_credential_model.dart';
import 'browser_dialog_helper.dart';
import 'browser_site_theme.dart';

/// Tarjeta individual para mostrar una credencial en la bóveda (Liquid Glass).
///
/// Principio SOLID: Responsabilidad Única (SRP) - Renderizado y gestión de interacciones
/// visuales de una sola credencial (copiado, revelado de contraseña y eliminación).
class BrowserCredentialTile extends StatelessWidget {
  final BrowserCredential credential;
  final bool isRevealed;
  final bool isCurrentSite;
  final VoidCallback onToggleReveal;
  final void Function(String username, String password)? onAutofill;
  final VoidCallback onDelete;

  const BrowserCredentialTile({
    super.key,
    required this.credential,
    required this.isRevealed,
    required this.isCurrentSite,
    required this.onToggleReveal,
    this.onAutofill,
    required this.onDelete,
  });

  void _copyToClipboard(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    BrowserDialogHelper.showFeedback(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCurrentSite
            ? scheme.primaryContainer.withValues(alpha: 0.35)
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrentSite
              ? scheme.primary.withValues(alpha: 0.6)
              : scheme.outlineVariant.withValues(alpha: 0.45),
          width: isCurrentSite ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila superior: Favicon, Dominio, Botón Rellenar y Eliminar
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary.withValues(alpha: 0.14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  BrowserSiteTheme.getBrandIcon(credential.domain),
                  size: 13,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  credential.domain,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isCurrentSite && onAutofill != null)
                InkWell(
                  onTap: () => onAutofill!(credential.username, credential.password),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, color: scheme.onPrimary, size: 13),
                        const SizedBox(width: 3),
                        Text(
                          'Rellenar',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 18,
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Fila de Usuario con botón de copiado rápido
          Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return Row(
                children: [
                  Icon(Icons.person_outline_rounded, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      credential.username,
                      style: TextStyle(color: scheme.onSurface, fontSize: 13),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_rounded, size: 15, color: scheme.onSurfaceVariant),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    onPressed: () => _copyToClipboard(
                      context,
                      credential.username,
                      'Usuario copiado al portapapeles',
                    ),
                  ),
                ],
              );
            },
          ),

          // Fila de Contraseña con botón de revelado y copiado
          Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isRevealed ? credential.password : '••••••••••••',
                      style: TextStyle(
                        color: isRevealed ? scheme.primary : scheme.onSurfaceVariant,
                        fontSize: 13,
                        fontFamily: isRevealed ? 'monospace' : null,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isRevealed ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    onPressed: onToggleReveal,
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_rounded, size: 15, color: scheme.onSurfaceVariant),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    onPressed: () => _copyToClipboard(context, credential.password, 'Contraseña copiada al portapapeles'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
