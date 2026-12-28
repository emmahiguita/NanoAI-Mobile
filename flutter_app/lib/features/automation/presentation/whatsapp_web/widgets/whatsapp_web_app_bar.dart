// whatsapp_web_app_bar.dart
//
// QUÉ HACE:
// Barra de aplicación superior para la vista WhatsApp Web en Nano Mobile.
//
// CÓMO FUNCIONA:
// - Muestra dinámicamente el botón de retroceso adecuado (según si hay conversación activa o no).
// - Provee el indicador de estado de sesión conectada con señal visual verde.
// - Permite alternar conmutativamente entre la vista móvil adaptada y la web original.
// - Provee un botón de recarga rápida para refrescar la sesión si WhatsApp experimenta caídas.
//
// POR QUÉ:
// Aplica SRP aislando el componente visual de la barra fuera del Scaffold principal.
// Mantiene el código desacoplado, legible y estrictamente bajo 200 líneas.

import 'package:flutter/material.dart';

import '../../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../domain/whatsapp_media_payload.dart';
import 'whatsapp_web_status_pill.dart';
import 'whatsapp_web_zoom_menu.dart';

class WhatsAppWebAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isDark;
  final bool isConversationActive;
  final bool isOriginalMode;
  final WhatsAppWebSessionStatus sessionStatus;
  final VoidCallback onBack;
  final VoidCallback onToggleMode;
  final VoidCallback onReload;
  final VoidCallback? onOpenDevTools;
  final int? zoomPercent;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;
  final VoidCallback? onZoomReset;
  final bool isCompactDesktop;

  const WhatsAppWebAppBar({
    super.key,
    required this.isDark,
    required this.isConversationActive,
    required this.isOriginalMode,
    required this.sessionStatus,
    required this.onBack,
    required this.onToggleMode,
    required this.onReload,
    this.onOpenDevTools,
    this.zoomPercent,
    this.onZoomIn,
    this.onZoomOut,
    this.onZoomReset,
    this.isCompactDesktop = false,
  });

  @override
  Size get preferredSize => Size.fromHeight(isCompactDesktop ? 42 : 52);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top,
        left: 4,
        right: 8,
      ),
      color: colors.surface,
      child: NanoDrawerHeader(
        child: Row(
          children: [
          if (!isCompactDesktop || isConversationActive || Navigator.canPop(context))
            IconButton(
              constraints: BoxConstraints.tightFor(
                width: isCompactDesktop ? 36 : 44,
                height: isCompactDesktop ? 36 : 44,
              ),
              padding: EdgeInsets.zero,
              icon: Icon(
                isConversationActive
                    ? Icons.arrow_back
                    : Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: colors.onSurfaceVariant,
              ),
              tooltip: isConversationActive ? 'Volver a chats' : 'Volver a Nano',
              onPressed: onBack,
            ),
          SizedBox(width: isCompactDesktop ? 8 : 2),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isConversationActive ? 'WhatsApp Chat' : 'WhatsApp Web',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                WhatsAppWebStatusPill(
                  status: sessionStatus,
                  textColor: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          if (onOpenDevTools != null)
            IconButton(
              icon: Icon(
                Icons.developer_board_rounded,
                size: 19,
                color: colors.onSurfaceVariant,
              ),
              tooltip: 'WebView2 DevTools nativo',
              onPressed: onOpenDevTools,
            ),
          if (zoomPercent != null && onZoomIn != null && onZoomOut != null)
            WhatsAppWebZoomMenu(
              zoomPercent: zoomPercent!,
              iconColor: colors.onSurfaceVariant,
              onZoomIn: onZoomIn!,
              onZoomOut: onZoomOut!,
              onZoomReset: onZoomReset,
            ),
          IconButton(
            icon: Icon(
              isOriginalMode
                  ? Icons.phone_android_rounded
                  : Icons.desktop_windows_outlined,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
            tooltip: isOriginalMode
                ? 'Cambiar a vista 1 columna'
                : 'Cambiar a escritorio nativo',
            onPressed: onToggleMode,
          ),
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
            tooltip: 'Recargar página',
            onPressed: onReload,
          ),
        ],
        ),
      ),
    );
  }
}
