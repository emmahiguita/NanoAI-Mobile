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

class WhatsAppWebAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isDark;
  final bool isConversationActive;
  final bool isOriginalMode;
  final WhatsAppWebSessionStatus sessionStatus;
  final VoidCallback onBack;
  final VoidCallback onToggleMode;
  final VoidCallback onReload;
  final VoidCallback? onOpenDevTools;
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
    this.isCompactDesktop = false,
  });

  @override
  Size get preferredSize => Size.fromHeight(isCompactDesktop ? 42 : 52);

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor) = switch (sessionStatus) {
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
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
