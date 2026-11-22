import 'package:flutter/material.dart';

/// Cabecera del diálogo de acceso con Google en Nano.
class GoogleSignInHeaderBar extends StatelessWidget {
  const GoogleSignInHeaderBar({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// Barra inferior de confirmación manual cuando el usuario completa el acceso.
class GoogleSignInFooterBar extends StatelessWidget {
  const GoogleSignInFooterBar({super.key, required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Sincronización automática de Google',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('Confirmar'),
            onPressed: onConfirm,
          ),
        ],
      ),
    );
  }
}
