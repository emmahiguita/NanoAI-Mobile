import 'package:flutter/material.dart';
import 'nano_personal_liquid_theme.dart';

/// Encabezado adaptable del perfil con jerarquía tipográfica Liquid Glass.
/// El estado corresponde a la regla guardada sin prometer permisos del sistema.
class NanoPersonalHeader extends StatelessWidget {
  const NanoPersonalHeader({
    super.key,
    this.isActive = false,
    this.usesWhatsAppWeb = false,
  });
  final bool isActive, usesWhatsAppWeb;

  @override
  /// Informa la vía disponible para WhatsApp según la plataforma con espaciado M3.
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final liquid = NanoPersonalLiquidPalette.of(context);
    final statusColor = usesWhatsAppWeb || isActive
        ? liquid.successDot
        : liquid.secondaryText;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nano Personal',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: liquid.primaryText,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.45,
              height: 1.18,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Tu identidad, agenda y forma de responder.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: liquid.secondaryText,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: usesWhatsAppWeb || isActive
                      ? [
                          BoxShadow(
                            color: statusColor.withValues(alpha: 0.45),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  usesWhatsAppWeb
                      ? 'WhatsApp Web · disponible en Supervisión'
                      : isActive
                      ? 'WhatsApp · regla habilitada'
                      : 'WhatsApp · regla desactivada',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: liquid.secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
