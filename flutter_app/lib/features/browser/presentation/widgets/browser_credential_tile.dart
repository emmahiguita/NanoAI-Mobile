import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/browser/domain/browser_credential_model.dart';
import 'browser_tab_bar_widget.dart';

/// Tarjeta individual para mostrar una credencial en la bÃ³veda (Liquid Glass).
///
/// Principio SOLID: Responsabilidad Ãšnica (SRP) - Renderizado y gestiÃ³n de interacciones
/// visuales de una sola credencial (copiado, revelado de contraseÃ±a y eliminaciÃ³n).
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCurrentSite ? const Color(0xFF0F2338) : const Color(0xFF131D2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrentSite
              ? const Color(0xFF0284C7).withValues(alpha: 0.7)
              : const Color(0xFF1E293B),
          width: isCurrentSite ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila superior: Favicon, Dominio, BotÃ³n Rellenar y Eliminar
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF1E293B),
                ),
                alignment: Alignment.center,
                child: Icon(
                  BrowserTabBarWidget.getBrandIcon(credential.domain),
                  size: 13,
                  color: const Color(0xFF38BDF8),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  credential.domain,
                  style: const TextStyle(
                    color: Colors.white,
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
                      color: const Color(0xFF0284C7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, color: Colors.white, size: 13),
                        SizedBox(width: 3),
                        Text(
                          'Rellenar',
                          style: TextStyle(
                            color: Colors.white,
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

          // Fila de Usuario con botÃ³n de copiado rÃ¡pido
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

          // Fila de ContraseÃ±a con botÃ³n de revelado y copiado
          Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isRevealed ? credential.password : 'â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢',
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
                    onPressed: () => _copyToClipboard(
                      context,
                      credential.password,
                      'ContraseÃ±a copiada al portapapeles',
                    ),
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
