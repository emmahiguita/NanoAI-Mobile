import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

part 'business_library_action_menu_card.part.dart';

/// Opción declarativa: el menú devuelve una clave y nunca ejecuta lógica propia.
class BusinessLibraryOption {
  const BusinessLibraryOption(
    this.value,
    this.label, {
    this.icon,
    this.destructive = false,
  });

  final String value, label;
  final IconData? icon;
  final bool destructive;
}

bool _menuOpen = false;

/// Menú contextual flotante estilo iOS anclado al botón origen.
/// Solo la elección explícita retorna una clave; tocar fuera devuelve null.
Future<String?> showBusinessLibraryMenu(
  BuildContext context, {
  required String title,
  required List<BusinessLibraryOption> options,
  String? selectedValue,
}) async {
  if (_menuOpen) return null;
  _menuOpen = true;
  final anchor = _resolveAnchorRect(context);
  try {
    return await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.14),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) => _IosPopoverMenu(
        title: title,
        options: options,
        selectedValue: selectedValue,
        anchor: anchor,
      ),
      transitionBuilder: (_, animation, _, child) {
        // CurveTween evita instanciar CurvedAnimation sin dispose en cada rebuild.
        final curve = CurveTween(curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: animation.drive(curve),
          child: ScaleTransition(
            scale: animation.drive(
              Tween<double>(begin: 0.92, end: 1.0).chain(curve),
            ),
            alignment: anchor == null ? Alignment.center : Alignment.topRight,
            child: child,
          ),
        );
      },
    );
  } finally {
    _menuOpen = false;
  }
}

Rect? _resolveAnchorRect(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  final size = renderObject.size;
  final screen = MediaQuery.sizeOf(context);
  if (size.width > screen.width * 0.65 || size.height > 120) return null;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  return topLeft & size;
}

class _IosPopoverMenu extends StatelessWidget {
  const _IosPopoverMenu({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.anchor,
  });

  final String title;
  final List<BusinessLibraryOption> options;
  final String? selectedValue;
  final Rect? anchor;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    const menuWidth = 236.0;
    final estimatedHeight = (options.length * 46.0) + 44.0;
    final card = _MenuCard(
      title: anchor == null ? title : null,
      options: options,
      selectedValue: selectedValue,
      width: menuWidth,
    );

    if (anchor == null) {
      return SafeArea(child: Center(child: card));
    }

    final minX = padding.left + 12;
    final maxX = math.max(minX, screen.width - menuWidth - padding.right - 12);
    final left = (anchor!.right - menuWidth).clamp(minX, maxX).toDouble();
    final spaceBelow = screen.height - padding.bottom - anchor!.bottom - 12;
    final showAbove = spaceBelow < estimatedHeight && anchor!.top > estimatedHeight;
    final top = showAbove
        ? math.max(padding.top + 12, anchor!.top - estimatedHeight - 6)
        : math.min(
            screen.height - padding.bottom - estimatedHeight - 12,
            anchor!.bottom + 6,
          );

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top.clamp(padding.top + 12, screen.height - padding.bottom - 60),
          child: card,
        ),
      ],
    );
  }
}
