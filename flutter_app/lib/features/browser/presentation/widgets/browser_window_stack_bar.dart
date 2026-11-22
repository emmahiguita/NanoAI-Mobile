import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import 'browser_display_mode.dart';
import 'browser_icon_button.dart';
import 'browser_options_button.dart';
import 'browser_view_mode_button.dart';

/// Contenedor Liquid Glass compartido para barras de pila y ventana ampliada.
/// Omite `BackdropFilter(sigma: 24)` en Android ≤ 8 GB para no bloquear el WebView.
Widget _buildGlassStackShell(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final useBlur = NanoDevicePerformanceTier.instance.allowDockBackdropBlur;
  final bg = isDark
      ? theme.colorScheme.surface.withValues(alpha: useBlur ? 0.62 : 0.96)
      : theme.colorScheme.surfaceContainerHigh.withValues(
          alpha: useBlur ? 0.72 : 0.96,
        );
  final body = ColoredBox(
    color: bg,
    child: SafeArea(bottom: false, child: child),
  );
  return ClipRect(
    child: useBlur
        ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: body,
          )
        : body,
  );
}

/// Acciones globales de las ventanas; conserva las tres vistas existentes.
class BrowserWindowStackBar extends StatelessWidget {
  final int tabCount;
  final bool allMinimized;
  final VoidCallback onToggleAllMinimized, onAddTab, onOpenCarousel;
  final VoidCallback onOpenFocused, onOpenSplit;
  final ValueChanged<BuildContext> onOpenOptions;
  final VoidCallback? onExit;
  const BrowserWindowStackBar({
    super.key,
    required this.tabCount,
    required this.allMinimized,
    required this.onToggleAllMinimized,
    required this.onAddTab,
    required this.onOpenCarousel,
    required this.onOpenFocused,
    required this.onOpenSplit,
    required this.onOpenOptions,
    this.onExit,
  });

  /// El título puede truncar, pero los botones nunca se reducen a 22 píxeles.
  @override
  Widget build(BuildContext context) => _buildGlassStackShell(
    context,
    Row(
      children: [
        if (onExit != null)
          BrowserIconButton(
            icon: Icons.arrow_back_rounded,
            label: 'Volver a Automatización',
            onPressed: onExit,
          ),
        BrowserIconButton(
          icon: allMinimized
              ? Icons.unfold_more_rounded
              : Icons.unfold_less_rounded,
          label: allMinimized ? 'Restaurar ventanas' : 'Minimizar ventanas',
          onPressed: onToggleAllMinimized,
        ),
        Expanded(
          child: Text(
            '$tabCount pestañas',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        BrowserIconButton(
          icon: Icons.add_rounded,
          label: 'Nueva pestaña',
          onPressed: onAddTab,
        ),
        BrowserViewModeButton(
          mode: BrowserDisplayMode.verticalStack,
          tabCount: tabCount,
          onSelected: (mode) {
            if (mode == BrowserDisplayMode.focused) onOpenFocused();
            if (mode == BrowserDisplayMode.splitView) onOpenSplit();
            if (mode == BrowserDisplayMode.carousel3D) onOpenCarousel();
          },
        ),
        BrowserOptionsButton(onOpen: onOpenOptions),
      ],
    ),
  );
}

/// Regreso desde una ventana ampliada sin duplicar todos sus controles.
class BrowserWindowMaximizedBar extends StatelessWidget {
  final VoidCallback onBackToStack;
  final ValueChanged<BuildContext> onOpenOptions;
  final VoidCallback? onExit;
  const BrowserWindowMaximizedBar({
    super.key,
    required this.onBackToStack,
    required this.onOpenOptions,
    this.onExit,
  });

  @override
  Widget build(BuildContext context) => _buildGlassStackShell(
    context,
    Row(
      children: [
        if (onExit != null)
          BrowserIconButton(
            icon: Icons.arrow_back_rounded,
            label: 'Volver a Automatización',
            onPressed: onExit,
          ),
        TextButton.icon(
          onPressed: onBackToStack,
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          label: const Text('Pestañas'),
        ),
        const Spacer(),
        BrowserOptionsButton(onOpen: onOpenOptions),
      ],
    ),
  );
}
