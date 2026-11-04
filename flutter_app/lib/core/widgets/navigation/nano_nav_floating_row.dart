// nano_nav_floating_row.dart — Fila de destino estilo iOS Liquid Glass.
// QUÉ HACE: Renderiza cada opción de navegación con icono, tipografía e indicador activo circular.
// CÓMO FUNCIONA: Usa cápsula tintada activa, acento del color primario del tema y dot indicador.
// POR QUÉ: Consistencia visual universal y fidelidad iOS manteniendo SRP (< 115 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nano_destination.dart';
import 'nano_destination_icon.dart';

class NanoNavFloatingRow extends StatelessWidget {
  const NanoNavFloatingRow({
    super.key,
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  final NanoDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final primary = scheme.primary;

    final label = destination == NanoDestination.automation
        ? 'Inicio'
        : destination.label;

    final activeBg = isDark
        ? primary.withValues(alpha: 0.22)
        : primary.withValues(alpha: 0.12);

    final iconColor = isSelected
        ? primary
        : (isDark
            ? Colors.white.withValues(alpha: 0.75)
            : const Color(0xFF475569));

    final textColor = isSelected
        ? (isDark ? Colors.white : primary)
        : (isDark
            ? Colors.white.withValues(alpha: 0.90)
            : const Color(0xFF1E293B));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected ? activeBg : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? primary.withValues(alpha: isDark ? 0.40 : 0.28)
                    : Colors.transparent,
                width: 0.8,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8.5),
            child: Row(
              children: [
                NanoDestinationIcon(
                  destination: destination,
                  size: 20,
                  color: iconColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primary,
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.6),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
