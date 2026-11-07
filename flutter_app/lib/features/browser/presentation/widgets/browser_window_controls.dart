import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'browser_floating_panel.dart';

/// Acciones secundarias de ventana compactas sin sobrecargar la barra.
///
/// - QUÉ HACE: Despliega el menú emergente de opciones secundarias con ancho controlado.
/// - CÓMO FUNCIONA: Ancla el menú de cristal a los controles de la tarjeta.
/// - POR QUÉ: Optimiza el espacio disponible para el campo de dirección web (<200 líneas).
class BrowserWindowControls extends StatelessWidget {
  final VoidCallback? onOptions, onMinimize, onMaximize, onClose;
  final VoidCallback? onBack, onForward, onReload;
  final bool canGoBack, canGoForward, minimized, maximized;

  const BrowserWindowControls({
    super.key,
    this.onOptions,
    this.onMinimize,
    this.onMaximize,
    this.onClose,
    this.onBack,
    this.onForward,
    this.onReload,
    this.canGoBack = false,
    this.canGoForward = false,
    this.minimized = false,
    this.maximized = false,
  });

  /// Conserva la disponibilidad de cada acción y despacha tras cerrar el menú.
  @override
  Widget build(BuildContext context) {
    final actions = <String, (String, IconData, VoidCallback?)>{
      if (onOptions != null)
        'options': (
          'Opciones de página',
          CupertinoIcons.slider_horizontal_3,
          onOptions,
        ),
      if (onBack != null)
        'back': (
          'Página anterior',
          CupertinoIcons.arrow_left,
          canGoBack ? onBack : null,
        ),
      if (onForward != null)
        'forward': (
          'Página siguiente',
          CupertinoIcons.arrow_right,
          canGoForward ? onForward : null,
        ),
      if (onReload != null)
        'reload': ('Recargar página', CupertinoIcons.arrow_clockwise, onReload),
      if (onMinimize != null)
        'minimize': (
          minimized ? 'Restaurar ventana' : 'Minimizar ventana',
          CupertinoIcons.minus,
          onMinimize,
        ),
      if (onMaximize != null)
        'maximize': (
          maximized ? 'Restaurar tamaño' : 'Ampliar ventana',
          CupertinoIcons.arrow_up_left_arrow_down_right,
          onMaximize,
        ),
      if (onClose != null)
        'close': ('Cerrar pestaña', CupertinoIcons.xmark, onClose),
    };

    return IconButton(
      tooltip: 'Acciones del navegador',
      icon: const Icon(CupertinoIcons.ellipsis_vertical, size: 17),
      onPressed: actions.isEmpty
          ? null
          : () async {
              final action = await showBrowserActionMenu<String>(
                anchor: context,
                label: 'Acciones del navegador',
                items: [
                  for (final entry in actions.entries)
                    (
                      value: entry.key,
                      title: entry.value.$1,
                      icon: entry.value.$2,
                      enabled: entry.value.$3 != null,
                    ),
                ],
              );
              if (context.mounted && action != null) {
                actions[action]?.$3?.call();
              }
            },
    );
  }
}
