import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import 'nano_anchored_popover.dart';

/// QUÉ HACE:
/// Estilo unificado y limpio para todos los menús contextuales superiores (`MenuAnchor`)
/// de Nano (Chat, Consola Terminal y acciones de mensajes).
///
/// CÓMO FUNCIONA:
/// Define un `MenuStyle` de alto contraste (blanco nítido en modo claro, pizarra
/// profunda en modo oscuro) con bordes sutiles y esquinas redondeadas de 20px.
///
/// POR QUÉ:
/// Reutiliza un único diseño de menú profesional estilo iOS / Material 3 Expressive
/// en toda la app (DRY, Cero Vibecoder) sin duplicar estilos ni abrir sábanas inferiores.
abstract final class NanoTopMenuStyle {
  static MenuStyle build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = NanoThemeExtension.maybeOf(context)?.colors;
    final isDark = theme.brightness == Brightness.dark;
    final menuBg = (colors?.surface ?? scheme.surface).withValues(
      alpha: isDark ? 0.96 : 0.98,
    );
    final media = MediaQuery.of(context);
    // Limita la altura del MenuAnchor al espacio seguro visible para que en
    // modo horizontal haga scroll interno sin generar franjas amarillas.
    final maxMenuHeight = math.max(
      140.0,
      media.size.height - media.padding.vertical - media.viewInsets.bottom - 24,
    );
    return MenuStyle(
      maximumSize: WidgetStatePropertyAll(Size(double.infinity, maxMenuHeight)),
      backgroundColor: WidgetStatePropertyAll(menuBg),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(12),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: isDark ? 0.45 : 0.65,
            ),
            width: 1.0,
          ),
        ),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      ),
    );
  }
}

/// QUÉ HACE:
/// Abre un panel de acciones anclado al botón (por defecto en la parte superior)
/// en lugar de una sábana modal inferior (`BottomSheet`).
///
/// CÓMO FUNCIONA:
/// Delega en `showNanoAnchoredPopover` con encabezado compacto y botón de cierre,
/// adaptando su altura al espacio seguro disponible.
Future<T?> showNanoActionSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  bool preferBelow = true,
  double maxWidth = 340,
  double maxHeight = 420,
}) {
  FocusScope.of(context).unfocus();
  return showNanoAnchoredPopover<T>(
    anchorContext: context,
    label: title,
    preferBelow: preferBelow,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    builder: (popoverContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: NanoSpacing.sm,
            right: NanoSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(popoverContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(popoverContext).pop(),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(child: builder(popoverContext)),
      ],
    ),
  );
}

/// QUÉ HACE:
/// Presenta una fila de acción compacta dentro de un popover anclado.
class NanoSheetAction extends StatelessWidget {
  const NanoSheetAction({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.detail,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      shape: const RoundedRectangleBorder(borderRadius: NanoShapes.small),
      leading: Icon(icon, size: 19),
      iconColor: destructive ? scheme.error : scheme.onSurfaceVariant,
      textColor: destructive ? scheme.error : scheme.onSurface,
      title: Text(
        title,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
      ),
      subtitle: detail == null
          ? null
          : Text(detail!, style: const TextStyle(fontSize: 11.5)),
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}
