// nano_promotions_app_bar_actions.dart — Botones de acción y prueba en el AppBar del Hub.
//
// QUÉ HACE:
// Despliega los disparadores interactivos con los iconos 3D profesionales de Mensajería
// (verde) y Campanita de notificaciones (amarillo/dorado) con física táctil háptica.
//
// CÓMO FUNCIONA:
// - Despliega Nano3dMessageIcon y Nano3dBellIcon en pedestales Liquid Glass táctiles circulares.
// - Conecta con NanoOwnNotificationsClient.notifyPromotionReady (con BigPictureStyle) y notifyDraftReady.
// - Reacciona al toque con escala animada elástica y confirmación mediante SnackBar.
//
// POR QUÉ:
// Satisface fielmente el requerimiento de iconos 3D profesionales manteniendo el archivo
// estrictamente por debajo de 200 líneas (SOLID).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/widgets/icons/nano_3d_bell_icon.dart';
import '../../../../core/widgets/icons/nano_3d_message_icon.dart';
import '../../engine/messaging/pending_reply.dart';
import '../../engine/notifications/nano_own_notifications_client.dart';

class NanoPromotionsAppBarActions extends StatelessWidget {
  const NanoPromotionsAppBarActions({
    super.key,
    required this.accentColor,
  });

  final Color accentColor;

  Future<void> _injectWhatsAppDraft(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final now = DateTime.now();
    final ok = await NanoOwnNotificationsClient.notifyDraftReady(
      PendingReply(
        id: 'draft_${now.millisecondsSinceEpoch}',
        conversationId: 'whatsapp_carlos_test',
        packageName: 'com.whatsapp',
        sender: 'Carlos (Cliente WhatsApp)',
        originalMessage: 'Hola, ¿tienen disponibilidad para automatizar mi WhatsApp hoy?',
        draftText: 'Hola Carlos, sí tenemos disponibilidad hoy. Te comparto el catálogo con IA.',
        notificationKey: 'test_carlos_key',
        notificationPostTime: now.millisecondsSinceEpoch,
        actionIndex: 0,
        remoteInputKey: 'key_text_reply',
        contextFingerprint: 'carlos_fp',
        createdAt: now,
        expiresAt: now.add(const Duration(hours: 24)),
        status: PendingReplyStatus.pending,
      ),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Mensaje inyectado: Desliza la barra para responder desde la notificación'
                : 'No se pudo inyectar el borrador en Android',
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _sendTestPromo(BuildContext context) async {
    HapticFeedback.lightImpact();
    // QUÉ: Enviar publicidad con banner oficial de imagen en alta definición.
    // CÓMO: Invoca notifyPromotionReady con imagePath hacia el banner oficial de Nano.
    // POR QUÉ: Dispara en Android una notificación rica BigPictureStyle con deep-linking.
    final ok = await NanoOwnNotificationsClient.notifyPromotionReady(
      promoId: 'promo_test_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Nano Negocio • IA',
      benefit: 'Nuevo paquete disponible: Automatización + WhatsApp',
      details: 'Automatiza respuestas inteligentes 24/7 con tu catálogo.',
      imagePath: 'assets/promo/banner_hero_cosmic.webp',
      actionLabel: 'Ver oferta',
      route: '/promotions',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Publicidad con imagen (BigPictureStyle) enviada a Android'
                : 'Verifica los permisos de notificación de Nano',
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Tactile3dActionButton(
          tooltip: 'Inyectar mensaje con respuesta rápida',
          onTap: () => _injectWhatsAppDraft(context),
          child: const Nano3dMessageIcon(size: 24),
        ),
        const SizedBox(width: 4),
        _Tactile3dActionButton(
          tooltip: 'Probar publicidad con imagen en notificación',
          onTap: () => _sendTestPromo(context),
          child: const Nano3dBellIcon(size: 24),
        ),
        const SizedBox(width: 6),
      ],
    );
  }
}

/// Botón circular estilo iOS Liquid Glass con micro-escala táctil para iconos 3D.
class _Tactile3dActionButton extends StatefulWidget {
  const _Tactile3dActionButton({
    required this.child,
    required this.tooltip,
    required this.onTap,
  });

  final Widget child;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_Tactile3dActionButton> createState() => _Tactile3dActionButtonState();
}

class _Tactile3dActionButtonState extends State<_Tactile3dActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: AnimatedScale(
              scale: _pressed ? 0.88 : 1.0,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.04),
                  border: Border.all(
                    color: dark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
