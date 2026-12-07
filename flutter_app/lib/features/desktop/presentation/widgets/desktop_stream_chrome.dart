// desktop_stream_chrome.dart — Dock flotante inferior Material 3 Expressive VNC.
//
// QUÉ HACE: Renderiza la cápsula flotante inferior [DesktopStreamBottomBar] con
//   controles reales de puntero, teclado, comandos, zoom, apps y menú del
//   escritorio remoto Linux, y re-exporta los modelos de `desktop_stream_models.dart`.
// CÓMO FUNCIONA: Construye una lista declarativa de [DesktopDockAction] y la
//   despliega en una fila desplazable horizontalmente dentro de una cápsula de
//   cristal adaptativa. En modo horizontal (`compact: true`) usa chips compactos
//   en fila para mantener legibilidad sin estirar ni comprimir etiquetas.
// POR QUÉ EXISTE: Reemplaza la versión monolítica de 501 líneas que contenía
//   widgets zombi (`DesktopStreamHeader` sin uso con "60 FPS" simulado),
//   parámetros muertos (`floating`) y `FittedBox` que aplastaba el texto móvil.

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_bottom_pill.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_models.dart';

export 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_models.dart';

/// Dock inferior flotante Material 3 Expressive para controlar la sesión VNC.
class DesktopStreamBottomBar extends StatelessWidget {
  final NanoColors colors;
  final DesktopPointerMode pointerMode;
  final bool keyboardVisible;
  final double zoom;
  final VoidCallback onTouch;
  final VoidCallback? onPan;
  final VoidCallback onTrackpad;
  final VoidCallback onKeyboard;
  final VoidCallback onZoom;
  final VoidCallback? onCommands;
  final VoidCallback onApps;
  final VoidCallback onMore;
  final bool compact;

  const DesktopStreamBottomBar({
    super.key,
    required this.colors,
    required this.pointerMode,
    required this.keyboardVisible,
    required this.zoom,
    required this.onTouch,
    this.onPan,
    required this.onTrackpad,
    required this.onKeyboard,
    required this.onZoom,
    this.onCommands,
    required this.onApps,
    required this.onMore,
    this.compact = false,
  });

  /// Ensambla la lista ordenada de acciones reales conectadas a la sesión VNC.
  List<DesktopDockAction> _buildActions() => [
        DesktopDockAction(
          icon: Icons.touch_app_rounded,
          label: 'Touch',
          selected: pointerMode == DesktopPointerMode.touch,
          onTap: onTouch,
        ),
        if (onPan != null)
          DesktopDockAction(
            icon: Icons.pan_tool_rounded,
            label: 'Mover',
            selected: pointerMode == DesktopPointerMode.pan,
            onTap: onPan!,
          ),
        DesktopDockAction(
          icon: Icons.mouse_rounded,
          label: 'Mouse',
          selected: pointerMode == DesktopPointerMode.trackpad,
          onTap: onTrackpad,
        ),
        DesktopDockAction(
          icon: Icons.keyboard_rounded,
          label: 'Teclado',
          selected: keyboardVisible,
          onTap: onKeyboard,
        ),
        if (onCommands != null)
          DesktopDockAction(
            icon: Icons.bolt_rounded,
            label: 'Comandos',
            selected: false,
            onTap: onCommands!,
          ),
        DesktopDockAction(
          icon: zoom > 1.0
              ? Icons.zoom_out_map_rounded
              : Icons.zoom_in_rounded,
          label: zoom > 1.0 ? '${zoom.toStringAsFixed(1)}x' : 'Zoom',
          selected: zoom > 1.0,
          onTap: onZoom,
        ),
        DesktopDockAction(
          icon: Icons.apps_rounded,
          label: 'Apps',
          selected: false,
          onTap: onApps,
        ),
        DesktopDockAction(
          icon: Icons.more_horiz_rounded,
          label: 'Más',
          selected: false,
          onTap: onMore,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final ext = NanoThemeExtension.of(context);
    final actions = _buildActions();
    final radius = BorderRadius.circular(compact ? 22 : 24);
    final gap = compact ? 5.0 : 6.0;

    // Cápsula flotante con scroll horizontal suave: nunca provoca overflow ni
    // encoge la tipografía aunque el dispositivo sea estrecho o esté rotado.
    final dockBody = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 8,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: colors.chromeSurface,
        borderRadius: radius,
        border: Border.all(color: colors.chromeBorder, width: 0.9),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              DesktopStreamBottomPill(
                action: actions[i],
                accent: colors.chromeActive,
                compact: compact,
              ),
            ],
          ],
        ),
      ),
    );

    // Aplica desenfoque óptico solo si el tema tiene glass activo, evitando
    // cuellos de botella de GPU en dispositivos con efecto desactivado.
    if (!ext.glassEnabled || ext.glassBlur <= 0) {
      return ClipRRect(borderRadius: radius, child: dockBody);
    }
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: ext.glassBlur, sigmaY: ext.glassBlur),
        child: dockBody,
      ),
    );
  }
}
