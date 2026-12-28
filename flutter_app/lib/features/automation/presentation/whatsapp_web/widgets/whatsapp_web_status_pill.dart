// whatsapp_web_status_pill.dart — Indicador visual compacto del estado de sesión WhatsApp Web.
//
// QUÉ HACE: Renderiza el punto de estado y la etiqueta legible sin overflow en la barra superior.
// CÓMO FUNCIONA: Mapea `WhatsAppWebSessionStatus` a color/texto y usa `Flexible` con ellipsis.
// POR QUÉ EXISTE: Aplica SRP manteniendo `whatsapp_web_app_bar.dart` bajo 200 líneas.

import 'package:flutter/material.dart';

import '../../../domain/whatsapp_media_payload.dart';

class WhatsAppWebStatusPill extends StatelessWidget {
  final WhatsAppWebSessionStatus status;
  final Color textColor;

  const WhatsAppWebStatusPill({
    super.key,
    required this.status,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      WhatsAppWebSessionStatus.connected => (
        'Sesión conectada',
        const Color(0xFF22C55E),
      ),
      WhatsAppWebSessionStatus.syncing => (
        'Sincronizando mensajes',
        const Color(0xFFF59E0B),
      ),
      WhatsAppWebSessionStatus.waitingForQr => (
        'Esperando vinculación',
        const Color(0xFF3B82F6),
      ),
      WhatsAppWebSessionStatus.error => (
        'Error de conexión',
        const Color(0xFFEF4444),
      ),
      WhatsAppWebSessionStatus.disconnected => (
        'Sesión desconectada',
        const Color(0xFF94A3B8),
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6.5,
          height: 6.5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }
}
