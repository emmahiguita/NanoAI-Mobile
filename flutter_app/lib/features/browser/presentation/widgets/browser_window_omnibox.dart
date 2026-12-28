// QUÉ: Barra principal Omnibox: conmutación de URL y acción de recarga/parada.
// CÓMO: Envuelve NanoAddressBar con su botón contextual sin barras de progreso que alteren la altura.
// POR QUÉ: Evita saltos verticales del top bar al iniciar o detener cargas (< 90 líneas).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nano_address_bar.dart';

class BrowserWindowOmnibox extends StatelessWidget {
  final String url, title;
  final Color siteColor;
  final bool isLandscape, isLoading;
  final double progress;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onReload;
  final VoidCallback? onStop;
  final ValueChanged<bool>? onEditingChanged;

  const BrowserWindowOmnibox({
    super.key,
    required this.url,
    required this.title,
    required this.siteColor,
    required this.isLandscape,
    required this.onSubmitted,
    required this.onReload,
    this.isLoading = false,
    this.progress = 1,
    this.onStop,
    this.onEditingChanged,
  });

  @override
  Widget build(BuildContext context) {
    return NanoAddressBar(
      url: url,
      title: title,
      onSubmitted: onSubmitted,
      onEditingChanged: onEditingChanged,
      trailing: Semantics(
        button: true,
        label: isLoading ? 'Detener carga' : 'Recargar página',
        child: Tooltip(
          message: isLoading ? 'Detener carga' : 'Recargar página',
          child: SizedBox(
            width: 24,
            height: 30,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  HapticFeedback.lightImpact();
                  if (isLoading) {
                    onStop?.call();
                  } else {
                    onReload();
                  }
                },
                child: Center(
                  child: Icon(
                    isLoading ? Icons.close_rounded : Icons.refresh_rounded,
                    size: 14,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
