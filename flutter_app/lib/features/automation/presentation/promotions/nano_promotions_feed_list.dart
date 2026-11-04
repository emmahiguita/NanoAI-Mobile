// nano_promotions_feed_list.dart — Lista limpia estilo Herramientas de avisos y notificaciones.
//
// QUÉ HACE:
// Despliega el feed de notificaciones con la estética limpia, monocromática y profesional
// idéntica a 'Herramientas': micro-squircle 36×36, iconos de línea neutrales y divisores finos.
//
// CÓMO FUNCIONA:
// - Reutiliza AutomationRowItem con CupertinoIcons sin colores innecesarios ni badges estridentes.
// - Abre la vista rápida Liquid Glass (NanoPromoSheet) con feedback táctil.
//
// POR QUÉ:
// Elimina saturación visual y respeta fielmente la referencia de diseño del usuario (< 140 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/icons/nano_3d_bell_icon.dart';
import '../../../../core/widgets/icons/nano_3d_message_icon.dart';
import '../../../../core/widgets/nano_promo_sheet.dart';
import '../automation_visual_theme.dart';
import '../dashboard/automation_row_item.dart';

class NanoPromotionsFeedList extends StatelessWidget {
  const NanoPromotionsFeedList({super.key});

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    final dividerColor = visual.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    Widget buildDivider() => Divider(
      height: dividerThickness,
      thickness: dividerThickness,
      indent: 52,
      endIndent: 4,
      color: dividerColor,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AutomationRowItem(
          icon: CupertinoIcons.chat_bubble_2,
          customIcon: const Nano3dMessageIcon(size: 20),
          title: 'Alertas de WhatsApp',
          subtitle: 'Respuestas automáticas y clientes atendidos',
          onTap: () => NanoPromoSheet.show(
            context,
            badgeText: 'CANAL ACTIVO',
            title: 'Alertas de WhatsApp',
            benefit: 'Supervisión en tiempo real de chats y respuestas de IA',
            details: 'Configura disparadores y reglas desde el panel de automatización.',
            targetRoute: '/automation/messages',
          ),
        ),
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.doc_text,
          title: 'Catálogos y Cotizaciones',
          subtitle: 'Generación y envío de documentos PDF',
          onTap: () => NanoPromoSheet.show(
            context,
            badgeText: 'CATÁLOGO',
            title: 'Catálogos y Cotizaciones',
            benefit: 'Envío instantáneo de propuestas comerciales y PDFs',
            details: 'Administra tus archivos y productos desde la Biblioteca de Negocio.',
            targetRoute: '/business',
          ),
        ),
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.sparkles,
          title: 'Novedades de Modelos IA',
          subtitle: 'Actualizaciones de inferencia local y paquetes',
          onTap: () => NanoPromoSheet.show(
            context,
            badgeText: 'MODELOS',
            title: 'Novedades de Modelos IA',
            benefit: 'Inferencia local rápida y eficiente sin conexión',
            details: 'Descarga y conmuta pesos de modelos en el Estudio de Modelos.',
            targetRoute: '/business',
          ),
        ),
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.bell,
          customIcon: const Nano3dBellIcon(size: 20),
          title: 'Resúmenes del Asistente',
          subtitle: 'Reportes periódicos y estado del servicio',
          onTap: () => NanoPromoSheet.show(
            context,
            badgeText: 'SISTEMA',
            title: 'Resúmenes del Asistente',
            benefit: 'Métricas de respuestas enviadas, tiempo de respuesta y ahorro',
            details: 'Consulta tus métricas operativas en el Dashboard principal.',
            targetRoute: '/dashboard',
          ),
        ),
      ],
    );
  }
}
