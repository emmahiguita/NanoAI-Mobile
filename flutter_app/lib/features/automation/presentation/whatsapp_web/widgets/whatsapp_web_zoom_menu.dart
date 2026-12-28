// whatsapp_web_zoom_menu.dart — Control compacto de zoom en la barra de WhatsApp Web.
//
// QUÉ HACE: Muestra un menú rápido para acercar (+10%), alejar (-10%) o restablecer 100%.
// CÓMO FUNCIONA: Delega la mutación y persistencia a los callbacks de `WhatsAppWebScreen`.
// POR QUÉ EXISTE: Aplica SRP manteniendo `whatsapp_web_app_bar.dart` estrictamente bajo 200 líneas.

import 'package:flutter/material.dart';

class WhatsAppWebZoomMenu extends StatelessWidget {
  final int zoomPercent;
  final Color iconColor;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback? onZoomReset;

  const WhatsAppWebZoomMenu({
    super.key,
    required this.zoomPercent,
    required this.iconColor,
    required this.onZoomIn,
    required this.onZoomOut,
    this.onZoomReset,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Zoom ($zoomPercent%)',
      padding: EdgeInsets.zero,
      icon: Icon(Icons.zoom_in_rounded, size: 20, color: iconColor),
      onSelected: (value) {
        if (value == 'in') onZoomIn();
        if (value == 'out') onZoomOut();
        if (value == 'reset') onZoomReset?.call();
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'in', child: Text('Acercar (+10%)')),
        PopupMenuItem(
          value: 'reset',
          child: Text('Restablecer 100% (actual $zoomPercent%)'),
        ),
        const PopupMenuItem(value: 'out', child: Text('Alejar (-10%)')),
      ],
    );
  }
}
