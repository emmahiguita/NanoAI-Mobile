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
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Vistas · $tabCount pestañas',
    onPressed: () => _open(context),
    icon: Text(
      '$tabCount',
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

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
