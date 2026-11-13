import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

/// Encabezado adaptable del perfil. El estado corresponde a la regla guardada,
/// no promete permisos del sistema ni entrega de mensajes comprobada.
class NanoPersonalHeader extends StatelessWidget {
  const NanoPersonalHeader({
    super.key,
    this.isActive = false,
    this.usesWhatsAppWeb = false,
  });
  final bool isActive, usesWhatsAppWeb;

  @override
  /// Informa la vía disponible para WhatsApp según la plataforma.
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nano Personal',
            style: TextStyle(
              color: visual.text,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Tu identidad, agenda y forma de responder.',
            style: TextStyle(color: visual.textMuted, fontSize: 14),
          ),
          const SizedBox(height: 10),
          Text(
            usesWhatsAppWeb
                ? 'WhatsApp Web · disponible en Supervisión'
                : isActive
                ? 'WhatsApp · regla habilitada'
                : 'WhatsApp · regla desactivada',
            style: TextStyle(color: visual.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
