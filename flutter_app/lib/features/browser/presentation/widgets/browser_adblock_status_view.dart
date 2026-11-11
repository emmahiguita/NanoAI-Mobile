import 'package:flutter/material.dart';

/// Mantiene cerrada la navegación hasta disponer del bloqueador inicializado.
class BrowserAdblockStatusView extends StatelessWidget {
  const BrowserAdblockStatusView({
    super.key,
    this.error,
    required this.onRetry,
  });
  final Object? error;
  final VoidCallback onRetry;

  /// Explica un fallo de inicio sin mostrar contenido web sin protección.
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: error == null
          ? const CircularProgressIndicator(
              semanticsLabel: 'Preparando bloqueo de anuncios',
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'No se pudo iniciar el bloqueo de anuncios.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
    ),
  );
}
