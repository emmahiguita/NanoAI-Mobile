// nano_siata_error_banner.dart — Banner flotante de error y reintento para el mapa SIATA.
//
// QUÉ HACE:
// Muestra un aviso compacto en la parte superior del mapa cuando falla la carga
// de red y ofrece un botón para reintentar.
//
// CÓMO FUNCIONA:
// Recibe el texto de error [error] y el callback [onRetry] para limpiar el estado
// y recargar el controlador WebView.
//
// POR QUÉ EXISTE:
// Separa el componente de error del ciclo de vida del WebView (< 200 líneas, SRP).
library;

import 'package:flutter/material.dart';

class NanoSiataErrorBanner extends StatelessWidget {
  const NanoSiataErrorBanner({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      top: 8,
      left: 12,
      right: 12,
      child: Material(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, size: 16, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Error al cargar capa de mapa: $error',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: scheme.onErrorContainer),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Reintentar')),
            ],
          ),
        ),
      ),
    );
  }
}
