import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'browser_display_mode.dart';
import 'browser_floating_panel.dart';

/// Alterna entre la página, las ventanas y el carrusel desde la misma barra.
class BrowserViewModeButton extends StatelessWidget {
  const BrowserViewModeButton({
    super.key,
    required this.mode,
    required this.tabCount,
    required this.onSelected,
  });

  final BrowserDisplayMode mode;
  final int tabCount;
  final ValueChanged<BrowserDisplayMode> onSelected;

  /// Mantiene el indicador compacto y ancla el selector al propio botón.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: 'Vistas · $tabCount pestañas',
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      onPressed: () => _open(context),
      icon: Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        // Superficie neutra sin borde de color acento para mantener estética limpia.
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
        child: Text(
          '$tabCount',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  /// Cambia de vista únicamente cuando se elige un modo distinto.
  Future<void> _open(BuildContext context) async {
    final choice = await showBrowserActionMenu<BrowserDisplayMode>(
      anchor: context,
      label: 'Vistas del navegador',
      selected: mode,
      items: const [
        (
          value: BrowserDisplayMode.focused,
          title: 'Página activa',
          icon: CupertinoIcons.device_phone_portrait,
          enabled: true,
        ),
        (
          value: BrowserDisplayMode.splitView,
          title: 'Vista dividida (2 pestañas)',
          // Icono estándar Material para evitar getter inexistente en cupertino_icons 1.0.8.
          icon: Icons.splitscreen_rounded,
          enabled: true,
        ),
        (
          value: BrowserDisplayMode.verticalStack,
          title: 'Ventanas y paneles',
          icon: CupertinoIcons.square_stack_3d_down_right,
          enabled: true,
        ),
        (
          value: BrowserDisplayMode.carousel3D,
          title: 'Carrusel de pestañas',
          icon: CupertinoIcons.square_stack_3d_up_fill,
          enabled: true,
        ),
      ],
    );
    if (context.mounted && choice != null && choice != mode) onSelected(choice);
  }
}
